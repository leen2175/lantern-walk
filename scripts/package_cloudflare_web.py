#!/usr/bin/env python3
"""Package a Godot Web export for Cloudflare Pages / Workers Static Assets.

Cloudflare free tier rejects any single file >= 25 MiB and does not honor a
custom Content-Encoding override on precompressed static assets. This script:

  1. Copies the Godot Web export into an output directory.
  2. Gzip-compresses large .wasm / .pck files (default threshold: 20 MiB).
  3. Splits any still-oversized .gz into numbered .partN chunks.
  4. Injects a small fetch interceptor into index.html that transparently
     fetches .gz (+ reassembles chunks), decompresses with
     DecompressionStream('gzip'), and returns a Response with the correct
     Content-Type so Godot's loader (including instantiateStreaming) works
     unmodified.

No third-party dependencies. Requires Python 3.9+.
"""

from __future__ import annotations

import argparse
import gzip
import json
import shutil
import sys
from pathlib import Path

# Stay under Cloudflare's hard 25 MiB limit with headroom.
SAFE_MAX_BYTES = 20 * 1024 * 1024
CF_HARD_LIMIT_BYTES = 25 * 1024 * 1024

CONTENT_TYPES = {
    ".wasm": "application/wasm",
    ".pck": "application/octet-stream",
}

SHIM_MARKER = "<!-- lantern-walk cloudflare gzip shim -->"


def human_mib(n: int) -> str:
    return f"{n / (1024 * 1024):.3f} MiB"


def gzip_bytes(data: bytes) -> bytes:
    return gzip.compress(data, compresslevel=9, mtime=0)


def split_chunks(data: bytes, max_bytes: int) -> list[bytes]:
    if len(data) <= max_bytes:
        return [data]
    return [data[i : i + max_bytes] for i in range(0, len(data), max_bytes)]


def build_shim(manifest: dict) -> str:
    """Inline fetch interceptor. Must run before Godot's index.js."""
    manifest_json = json.dumps(manifest, separators=(",", ":"), sort_keys=True)
    return f"""{SHIM_MARKER}
<script>
(function () {{
  const CF_PACK = {manifest_json};
  const origFetch = window.fetch.bind(window);

  function assetKey(input) {{
    try {{
      const href = typeof input === "string" ? input
        : (input && typeof input.url === "string" ? input.url : String(input));
      const u = new URL(href, window.location.href);
      const name = u.pathname.split("/").pop() || "";
      return Object.prototype.hasOwnProperty.call(CF_PACK, name) ? name : null;
    }} catch (_) {{
      return null;
    }}
  }}

  function partUrl(baseUrl, partIndex) {{
    const u = new URL(baseUrl, window.location.href);
    u.pathname = u.pathname + ".gz.part" + partIndex;
    return u.href;
  }}

  function gzUrl(baseUrl) {{
    const u = new URL(baseUrl, window.location.href);
    u.pathname = u.pathname + ".gz";
    return u.href;
  }}

  async function fetchPacked(baseUrl, meta) {{
    let compressedBody;
    if (meta.parts && meta.parts > 1) {{
      const parts = [];
      for (let i = 0; i < meta.parts; i++) {{
        const res = await origFetch(partUrl(baseUrl, i));
        if (!res.ok) {{
          throw new Error("Failed loading packed part " + i + " for " + baseUrl);
        }}
        parts.push(new Uint8Array(await res.arrayBuffer()));
      }}
      let total = 0;
      for (const p of parts) total += p.byteLength;
      const merged = new Uint8Array(total);
      let offset = 0;
      for (const p of parts) {{
        merged.set(p, offset);
        offset += p.byteLength;
      }}
      compressedBody = merged;
    }} else {{
      const res = await origFetch(gzUrl(baseUrl));
      if (!res.ok) {{
        throw new Error("Failed loading gzip asset for " + baseUrl);
      }}
      compressedBody = res.body;
    }}

    const stream = compressedBody instanceof Uint8Array
      ? new Blob([compressedBody]).stream()
      : compressedBody;
    const decompressed = stream.pipeThrough(new DecompressionStream("gzip"));
    return new Response(decompressed, {{
      status: 200,
      statusText: "OK",
      headers: {{
        "Content-Type": meta.contentType || "application/octet-stream",
      }},
    }});
  }}

  window.fetch = function (input, init) {{
    const key = assetKey(input);
    if (!key) {{
      return origFetch(input, init);
    }}
    const href = typeof input === "string" ? input
      : (input && typeof input.url === "string" ? input.url : String(input));
    return fetchPacked(href, CF_PACK[key]);
  }};
}})();
</script>
"""


def inject_shim(html: str, shim: str) -> str:
    if SHIM_MARKER in html:
        # Replace previous injection (idempotent re-runs).
        start = html.index(SHIM_MARKER)
        end_tag = "</script>"
        end = html.index(end_tag, start) + len(end_tag)
        # Consume following newline if present.
        if end < len(html) and html[end] == "\n":
            end += 1
        html = html[:start] + html[end:]

    needle = '<script src="index.js"></script>'
    if needle not in html:
        raise SystemExit(
            "index.html does not contain the expected <script src=\"index.js\"> tag"
        )
    return html.replace(needle, shim + needle, 1)


def package(src: Path, dst: Path, threshold: int) -> dict:
    if not src.is_dir():
        raise SystemExit(f"Source directory not found: {src}")
    index_html = src / "index.html"
    if not index_html.is_file():
        raise SystemExit(f"Missing Godot export index.html in {src}")

    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True)

    # Copy everything first; replace large assets afterward.
    for path in sorted(src.rglob("*")):
        rel = path.relative_to(src)
        target = dst / rel
        if path.is_dir():
            target.mkdir(parents=True, exist_ok=True)
        elif path.is_file():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, target)

    manifest: dict[str, dict] = {}
    report_rows: list[tuple[str, int, str]] = []

    for path in sorted(dst.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(dst)
        suffix = path.suffix.lower()
        size = path.stat().st_size

        if suffix in CONTENT_TYPES and size > threshold:
            raw = path.read_bytes()
            compressed = gzip_bytes(raw)
            content_type = CONTENT_TYPES[suffix]
            path.unlink()

            chunks = split_chunks(compressed, threshold)
            if len(chunks) == 1:
                gz_path = dst / f"{rel}.gz"
                gz_path.write_bytes(chunks[0])
                manifest[rel.name] = {
                    "gzip": True,
                    "parts": 1,
                    "contentType": content_type,
                    "originalBytes": size,
                }
                report_rows.append((f"{rel}.gz", len(chunks[0]), "gzip"))
            else:
                for i, chunk in enumerate(chunks):
                    part_name = f"{rel}.gz.part{i}"
                    (dst / part_name).write_bytes(chunk)
                    report_rows.append((part_name, len(chunk), f"gzip-part{i}"))
                manifest[rel.name] = {
                    "gzip": True,
                    "parts": len(chunks),
                    "contentType": content_type,
                    "originalBytes": size,
                }
            report_rows.append((str(rel), size, "REMOVED (served via gzip shim)"))
        else:
            report_rows.append((str(rel), size, "copy"))

    html_path = dst / "index.html"
    html = html_path.read_text(encoding="utf-8")
    html_path.write_text(inject_shim(html, build_shim(manifest)), encoding="utf-8")

    # Refresh index.html size after injection.
    report_rows = [
        (name, size, note)
        for (name, size, note) in report_rows
        if name != "index.html"
    ]
    report_rows.append(("index.html", html_path.stat().st_size, "shim-injected"))

    return {
        "manifest": manifest,
        "rows": sorted(report_rows, key=lambda r: r[0]),
        "dst": dst,
    }


def print_summary(result: dict, threshold: int) -> int:
    rows = result["rows"]
    print()
    print("Cloudflare packaging summary")
    print("=" * 72)
    max_size = 0
    over = []
    for name, size, note in rows:
        present = "REMOVED" not in note
        if present:
            max_size = max(max_size, size)
        flag = ""
        if present and size >= CF_HARD_LIMIT_BYTES:
            flag = "  !! OVER 25 MiB"
            over.append(name)
        elif present and size > threshold:
            flag = "  !! over safe threshold"
            over.append(name)
        print(f"{size:12d} bytes  {human_mib(size):>10}  {name:40}  {note}{flag}")

    print("-" * 72)
    print(f"Output directory : {result['dst']}")
    print(f"Packed assets    : {json.dumps(result['manifest'], indent=2, sort_keys=True)}")
    print(f"Max output file  : {max_size} bytes ({human_mib(max_size)})")
    print(f"Safe threshold   : {threshold} bytes ({human_mib(threshold)})")
    print(f"CF hard limit    : {CF_HARD_LIMIT_BYTES} bytes ({human_mib(CF_HARD_LIMIT_BYTES)})")
    ok = max_size < CF_HARD_LIMIT_BYTES and not over
    print(f"PASS (< 25 MiB)  : {ok}")
    print()
    return 0 if ok else 1


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--src",
        type=Path,
        default=Path("build/web"),
        help="Godot Web export directory (default: build/web)",
    )
    parser.add_argument(
        "--dst",
        type=Path,
        default=Path("build/web-cf"),
        help="Cloudflare-ready output directory (default: build/web-cf)",
    )
    parser.add_argument(
        "--threshold",
        type=int,
        default=SAFE_MAX_BYTES,
        help=f"Gzip files larger than this many bytes (default: {SAFE_MAX_BYTES})",
    )
    args = parser.parse_args(argv)
    result = package(args.src.resolve(), args.dst.resolve(), args.threshold)
    return print_summary(result, args.threshold)


if __name__ == "__main__":
    sys.exit(main())
