# Deploy to Cloudflare (free tier)

Godot’s official Web template produces an `index.wasm` that is larger than Cloudflare
Pages / Workers Static Assets’ **25 MiB per-file** limit. Our upload path also
rejects a single upload over about **4 MB**. Cloudflare does not let you set
`Content-Encoding: br` on precompressed static files and have the browser
decode them automatically.

This repo’s packaging step Brotli-compresses the engine wasm, splits it into
parts of at most **1,600,000 bytes**, hashes every runtime asset, and writes a
Cloudflare Pages `_headers` file. Upload only the packaged directory
(`build/web-cf/`), never the raw Godot export.

## Requirements

- **Godot 4.8 stable** with Web export templates installed
- Python 3.9+ and the `brotli` package: `python3 -m pip install -r scripts/requirements.txt`
- Export preset **`LAN Web`** (`variant/thread_support=false` in `export_presets.cfg`)
- The slim release template, fetched with `git lfs pull`
  (see [web-template.md](web-template.md))

## 1. Export the Web build

From the project root:

```bash
git lfs pull
godot --headless --path . --export-release "LAN Web" build/web/index.html
```

Or use the Godot editor: **Project → Export → LAN Web → Export Project**.

The preset uses `web/shell.html` as the custom HTML shell. That page shows the
night-garden loading screen immediately, then starts the engine.

Output goes to `build/web/` (gitignored). Typical sizes for this project
(Godot 4.8.stable, nothreads):

| File | Bytes | MiB |
|------|------:|----:|
| `index.wasm` | 14005438 | 13.357 |
| `index.js` | 239422 | 0.228 |
| `index.pck` | ~294 KiB | — |
| `index.html` | ~10 KiB | — |
| other icons / worklets | small | — |

`index.wasm` alone exceeds the ~4 MB upload limit.

## 2. Package for Cloudflare

```bash
python3 scripts/package_cloudflare_web.py \
  --src build/web \
  --dst build/web-cf
```

The script:

- Copies the export into `build/web-cf/`
- Brotli-compresses `index.wasm` at maximum quality (this takes a minute or two)
  and splits the `.br` into `a/index.wasm.<hash>.br.part0`, `part1`, … of at most
  **1,600,000 bytes**
- Brotli-compresses `index.pck` into `a/index.<hash>.pck.br`, because Cloudflare
  sends `application/octet-stream` files uncompressed
- Copies the Brotli decoder from `web/vendor/tiny-brotli-dec/` to
  `a/brotli-decoder.<hash>.wasm`
- Renames every other runtime file to `a/<stem>.<hash><suffix>`
- Names each wasm part by its own content. The encoder is deterministic, so a
  release that only changes game content keeps the same wasm URLs. Upgrading the
  `brotli` package can change them once
- Rewrites `index.html` to the hashed names and injects `window.LANTERN_PACK`
- Writes `_headers` so hashed files are `Cache-Control: public, max-age=31536000, immutable`
  while `/` and `/index.html` stay `max-age=0, must-revalidate`
- Prints every output file size and confirms max size is under the upload cap

The loading page fetches the wasm parts in parallel as soon as the manifest is
parsed, decompresses them while they arrive, and reports progress from the actual
downloaded bytes. It uses `DecompressionStream('brotli')` where the browser has it
(Firefox 147+, Safari 18.4+). Other browsers, including Chrome and Edge, download
the small bundled decoder and stream through that instead.

### Why not let Cloudflare compress the parts?

Pages does compress `application/wasm` at the edge, but at a fast Brotli level
(about quality 3–4). For this engine that is about 8.9 MB instead of 6.7 MB. Those
responses also have no `Content-Length`, and the page would only see decompressed
byte counts.

## 3. Local smoke test (matches Cloudflare behavior)

Serve the packaged tree with a plain static server — **no** COOP/COEP headers and
**no** `Content-Encoding` on the `.br` files:

```bash
python3 -m http.server 8080 --directory build/web-cf
```

Open `http://127.0.0.1:8080/` in a browser with WebGL. The night lantern loading
page should appear first, then the courtyard; the console should show no WASM /
fetch failures.

## 4. Deploy

### Cloudflare Pages

1. Build artifacts locally (steps 1–2), or run the same commands in CI.
2. Deploy **only** `build/web-cf/` as the static asset directory.
   - Dashboard: create a Pages project → upload `build/web-cf`, **or**
   - Wrangler: `npx wrangler pages deploy build/web-cf --project-name=lantern-walk`
3. Do not point Pages at `build/web/` (raw export); `index.wasm` will be rejected.
4. `_headers` must be published with that same directory. If the deploy tooling
   uploads `_headers` separately from the hashed assets, upload `_headers` in
   the same release, after the new hashed files are in place and before or
   together with the new `index.html`. A new `index.html` must never go live
   against missing hashed files, and `_headers` must not be left behind from a
   previous release.

### Workers Static Assets

Point the Worker’s static assets / `assets` directory at `build/web-cf/` the same
way. The free-tier 25 MiB per-file limit still applies. Workers Static Assets
also reads `_headers`.

## Notes

- Preset **`LAN Web`** uses single-threaded Web (`thread_support=false`), so the
  game does **not** need `Cross-Origin-Opener-Policy` /
  `Cross-Origin-Embedder-Policy` headers.
- Keep `/build/` in `.gitignore`. Do not commit export or packaged artifacts.
- Re-run export + packaging after game content or Godot version changes; check
  the script’s size summary before deploying.
- Hashed files live under `a/`. Do not rename them by hand.
