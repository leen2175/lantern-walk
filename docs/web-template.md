# Slim Web export template

The `LAN Web` preset exports with a custom Godot 4.8-stable template instead of the
official one. It is the same engine source, single-threaded, without 3D and the other
parts this game does not use, so the first download is less than half the size.

| `index.wasm` | Raw bytes | gzip -9 | brotli 11 |
|---|---:|---:|---:|
| Official `web_nothreads_release` | 32012415 | 9519862 | 6674631 |
| Slim template | 14005438 | 4026068 | 2862660 |

## Where it lives

`web/template/web_nothreads_release.zip`, stored with **Git LFS**. Git history only
holds a small pointer, and each commit still names the exact template it was tested with.

```bash
git lfs install   # once per machine
git lfs pull
```

Some machines skip LFS downloads on clone, so run the pull even in a fresh checkout. If the
file was not pulled, the export stops with
`Could not open template for export` and exits with an error.

Only release exports use it. Debug exports still need the official templates.

## What is left out

- **Build options** (`web/template/slim.gdbuild`): 3D, 3D physics, navigation servers, XR,
  advanced GUI nodes.
- **Modules** (`scripts/build_web_template.sh`): all are off except `gdscript`,
  `freetype`, `godot_physics_2d`, `text_server_fb` and `webp`. `webp` stays because Godot
  stores losslessly imported PNGs as WebP.
- **Classes** (`disabled_classes` in `slim.gdbuild`): nodes and resources the game does not
  use, such as buttons, animation players, particles and tile maps. Disabling a class also
  disables everything that inherits from it.

`text_server_fb` replaces the HarfBuzz/ICU text server. The game's Chinese and Latin text
renders the same with both. It does not shape right-to-left or complex scripts.

The editor still offers everything. A scene that uses a left-out class works in the editor
and fails only in the Web build, so run this check after adding nodes or resources:

```bash
godot --headless --path . --script res://tests/web_template_classes.gd
```

If it fails, remove the class (or the parent it names) from `slim.gdbuild` and rebuild. The
check covers classes, not modules: importing an MP3 or OGG file, for example, needs
`module_mp3_enabled=yes` or `module_vorbis_enabled=yes` in the build script.

## Rebuild

Needs Linux with Python 3.9+ and pip, git and curl.
The script downloads the pinned Godot source (checksum verified), Emscripten 6.0.12 and
SCons into `build/template/`, then overwrites the zip above.

```bash
scripts/build_web_template.sh
```

Rebuild when the Godot version changes (update the version and checksum in the script) or
when `slim.gdbuild` or the module list changes. Then run the class check, export, and play
the packaged build in a browser before committing the new zip.
