# Deploy to Cloudflare (free tier)

Godot’s Web export produces an `index.wasm` that is often larger than Cloudflare
Pages / Workers Static Assets’ **25 MiB per-file** limit. Cloudflare also does
not let you set `Content-Encoding: gzip` on precompressed static files and have
the browser decode them automatically.

This repo’s packaging step gzip-compresses oversized assets and injects a small
`fetch` shim so the browser decompresses them with `DecompressionStream`. Upload
only the packaged directory (`build/web-cf/`), never the raw Godot export.

## Requirements

- **Godot 4.8 stable** with Web export templates installed
- Python 3.9+ (stdlib only; no pip packages)
- Export preset **`LAN Web`** (`variant/thread_support=false` in `export_presets.cfg`)

## 1. Export the Web build

From the project root:

```bash
godot --headless --path . --export-release "LAN Web" build/web/index.html
```

Or use the Godot editor: **Project → Export → LAN Web → Export Project**.

Output goes to `build/web/` (gitignored). Typical sizes for this project
(Godot 4.8.stable, nothreads):

| File | Bytes | MiB |
|------|------:|----:|
| `index.wasm` | 32012415 | 30.529 |
| `index.js` | 282807 | 0.270 |
| `index.pck` | 193376 | 0.184 |
| `index.html` | ~5–6 KiB | — |
| other icons / worklets | small | — |

`index.wasm` alone exceeds the 25 MiB Cloudflare limit.

## 2. Package for Cloudflare

```bash
python3 scripts/package_cloudflare_web.py \
  --src build/web \
  --dst build/web-cf
```

The script:

- Copies the export into `build/web-cf/`
- Gzip-compresses any `.wasm` / `.pck` over **20 MiB** (safe threshold under 25 MiB)
- Splits a `.gz` into `.gz.part0`, `.gz.part1`, … if it is still over 20 MiB
- Removes the oversized uncompressed originals from the output tree
- Injects a fetch interceptor into `index.html` (before `index.js`) that loads
  `.gz` / parts, decompresses with `DecompressionStream('gzip')`, and returns a
  `Response` with `Content-Type: application/wasm` (or `application/octet-stream`
  for `.pck`) so Godot’s `WebAssembly.instantiateStreaming` path keeps working
- Prints every output file size and confirms max size &lt; 25 MiB

After packaging (this project):

| File | Bytes | MiB |
|------|------:|----:|
| `index.wasm.gz` | 9519862 (~9.079 MiB) | under limit |
| `index.wasm` | removed | served via shim |
| other files | unchanged / shim-injected HTML | under limit |

## 3. Local smoke test (matches Cloudflare behavior)

Serve the packaged tree with a plain static server — **no** COOP/COEP headers and
**no** `Content-Encoding: gzip` on `.gz` files:

```bash
python3 -m http.server 8080 --directory build/web-cf
```

Open `http://127.0.0.1:8080/` in a browser with WebGL. The night lantern courtyard
scene should load; the console should show no WASM / fetch failures.

## 4. Deploy

### Cloudflare Pages

1. Build artifacts locally (steps 1–2), or run the same commands in CI.
2. Deploy **only** `build/web-cf/` as the static asset directory.
   - Dashboard: create a Pages project → upload `build/web-cf`, **or**
   - Wrangler: `npx wrangler pages deploy build/web-cf --project-name=lantern-walk`
3. Do not point Pages at `build/web/` (raw export); `index.wasm` will be rejected.

### Workers Static Assets

Point the Worker’s static assets / `assets` directory at `build/web-cf/` the same
way. The free-tier 25 MiB per-file limit still applies.

## Notes

- Preset **`LAN Web`** uses single-threaded Web (`thread_support=false`), so the
  game does **not** need `Cross-Origin-Opener-Policy` /
  `Cross-Origin-Embedder-Policy` headers.
- Keep `/build/` in `.gitignore`. Do not commit export or packaged artifacts.
- Re-run export + packaging after game content or Godot version changes; check
  the script’s size summary before deploying.
