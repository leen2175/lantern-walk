#!/usr/bin/env bash
# Build the slim single-threaded Web export template used by the "LAN Web" preset.
# See docs/web-template.md. Usage: scripts/build_web_template.sh [work-dir]
set -euo pipefail

GODOT_VERSION=4.8-stable
GODOT_SHA256=c2686fa37cee39830d25424722d9d17a2c942e062efab5792cc0faeae43303d4
EMSDK_VERSION=6.0.12
SCONS_VERSION=4.11.1
ZSTANDARD_VERSION=0.26.0

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=${1:-$ROOT/build/template}
OUT=$ROOT/web/template/web_nothreads_release.zip

mkdir -p "$WORK"
touch "$WORK/.gdignore" # keep the Godot editor from importing the engine source
WORK=$(cd "$WORK" && pwd)
cd "$WORK"

SRC=$WORK/godot-$GODOT_VERSION
if [ ! -d "$SRC" ]; then
	curl -fsSLO "https://github.com/godotengine/godot/releases/download/$GODOT_VERSION/godot-$GODOT_VERSION.tar.xz"
	echo "$GODOT_SHA256  godot-$GODOT_VERSION.tar.xz" | sha256sum -c -
	tar xf "godot-$GODOT_VERSION.tar.xz"
fi

if [ ! -d emsdk ]; then
	git clone -q --depth 1 --branch "$EMSDK_VERSION" https://github.com/emscripten-core/emsdk
fi
./emsdk/emsdk install "$EMSDK_VERSION"
./emsdk/emsdk activate "$EMSDK_VERSION"
# shellcheck disable=SC1091
source ./emsdk/emsdk_env.sh

python3 -m pip install -q --upgrade --target "$WORK/python" "scons==$SCONS_VERSION" "zstandard==$ZSTANDARD_VERSION"
export PYTHONPATH="$WORK/python${PYTHONPATH:+:$PYTHONPATH}"

# Only these modules are built; everything else starts disabled.
# webp decodes Godot's lossless texture imports, including the PNG art.
MODULES=(
	modules_enabled_by_default=no
	module_freetype_enabled=yes
	module_gdscript_enabled=yes
	module_godot_physics_2d_enabled=yes
	module_text_server_fb_enabled=yes
	module_webp_enabled=yes
)

cd "$SRC"
python3 -m SCons -j"${JOBS:-$(nproc)}" \
	platform=web target=template_release production=yes threads=no \
	build_profile="$ROOT/web/template/slim.gdbuild" \
	"${MODULES[@]}" \
	accesskit=no brotli=no deprecated=no javascript_eval=no minizip=no \
	lto=full warnings=no progress=no

cp bin/godot.web.template_release.wasm32.nothreads.zip "$OUT"
ls -l "$OUT"
sha256sum "$OUT"
