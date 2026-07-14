#!/bin/bash -eux

# Optional. Used only when emcc is not already available in PATH.
EMSCRIPTEN_SDK_DIR="$HOME/repos/emsdk"

OUT_DIR="build/web"
OBJECT_FILE="$OUT_DIR/game.wasm.obj"

mkdir -p "$OUT_DIR"

export EMSDK_QUIET=1

if [[ -f "$EMSCRIPTEN_SDK_DIR/emsdk_env.sh" ]]; then
    source "$EMSCRIPTEN_SDK_DIR/emsdk_env.sh"
fi

# Compile Odin into a WebAssembly object file.
#
# Your Odin installation uses versioned raylib bindings:
#   import rl "vendor:raylib/v55"
#
# Odin produces a .obj file for this target.
odin build source/main_web \
    -target:js_wasm32 \
    -build-mode:obj \
    -define:RAYLIB_WASM_LIB=env.o \
    -define:RAYGUI_WASM_LIB=env.o \
    -vet \
    -strict-style \
    -out:"$OBJECT_FILE"

ODIN_PATH="$(odin root)"

RAYLIB_WASM_DIR="$ODIN_PATH/vendor/raylib/v55/wasm"
RAYLIB_LIB="$RAYLIB_WASM_DIR/libraylib.a"
RAYGUI_LIB="$RAYLIB_WASM_DIR/libraygui.a"

# Fail early with a useful error if the expected files are missing.
if [[ ! -f "$OBJECT_FILE" ]]; then
    echo "Error: Odin did not create $OBJECT_FILE"
    exit 1
fi

if [[ ! -f "$RAYLIB_LIB" ]]; then
    echo "Error: raylib WASM library not found:"
    echo "$RAYLIB_LIB"
    exit 1
fi

if [[ ! -f "$RAYGUI_LIB" ]]; then
    echo "Error: raygui WASM library not found:"
    echo "$RAYGUI_LIB"
    exit 1
fi

cp "$ODIN_PATH/core/sys/wasm/js/odin.js" "$OUT_DIR/odin.js"

# index_template.html contains the JavaScript that calls the exported
# procedures from source/main_web/main_web.odin.
emcc \
    -o "$OUT_DIR/index.html" \
    "$OBJECT_FILE" \
    "$RAYLIB_LIB" \
    "$RAYGUI_LIB" \
    "-sEXPORTED_RUNTIME_METHODS=['HEAPF32']" \
    -sUSE_GLFW=3 \
    -sWASM_BIGINT \
    -sWARN_ON_UNDEFINED_SYMBOLS=0 \
    -sASSERTIONS \
    --shell-file source/main_web/index_template.html \
    --preload-file assets

rm "$OBJECT_FILE"

echo "Web build created in $OUT_DIR"
