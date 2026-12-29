#!/usr/bin/env bash
# Builds the audio extension with Zig's bundled Clang, which can target macOS from any system.
# Usage: native/extension/build.sh [linux] [macos]
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"; work="${AUDIOLAB_BUILD_DIR:-$here/../.build}"; bin="$here/../bin"
mkdir -p "$work" "$bin"
if [ ! -d "$work/godot-cpp" ]; then git clone -q --depth 1 -b godot-4.5-stable https://github.com/godotengine/godot-cpp "$work/godot-cpp"; fi
gen="$work/bindings"
if [ ! -d "$gen/gen" ]; then
    mkdir -p "$gen"
    (cd "$work/godot-cpp" && python3 - "$here/build_profile.json" "$gen" <<'PY'
import sys
from binding_generator import _generate_bindings
from build_profile import generate_trimmed_api
_generate_bindings(generate_trimmed_api("gdextension/extension_api.json", sys.argv[1]), "gdextension/extension_api.json", True, "64", "single", sys.argv[2])
PY
    )
fi
compile() { # name, output, zig target, extra link flags
    local objects="$work/obj-$1" flags=(-std=c++20 -O3 -ffast-math -fno-finite-math-only -fPIC -fvisibility=hidden -DNDEBUG -DTHREADS_ENABLED "-I$work/godot-cpp/gdextension" "-I$work/godot-cpp/include" "-I$gen/gen/include" -w)
    local target="$3"; shift 3
    mkdir -p "$objects"
    export objects target; export FLAGS="${flags[*]}"
    { find "$work/godot-cpp/src" "$gen/gen/src" -name '*.cpp'; ls "$here"/src/*.cpp; } | xargs -P "$(getconf _NPROCESSORS_ONLN)" -I{} bash -c '
        source="{}"; object="$objects/$(echo "$source" | md5sum | cut -c1-16).o"
        if [ ! -f "$object" ] || [ "$source" -nt "$object" ] || [[ "$source" == */extension/src/* ]]; then python3 -m ziglang c++ -target $target $FLAGS -c "$source" -o "$object"; fi'
}
for platform in "${@:-linux}"; do
    if [ "$platform" = linux ]; then
        compile linux _ x86_64-linux-gnu.2.28
        python3 -m ziglang c++ -target x86_64-linux-gnu.2.28 -shared -s "$work"/obj-linux/*.o -o "$bin/libaudiolab.linux.x86_64.so"
    else
        for arch in aarch64 x86_64; do
            compile "macos-$arch" _ "$arch-macos.11.0"
            python3 -m ziglang c++ -target "$arch-macos.11.0" -shared -Wl,-install_name,@rpath/libaudiolab.dylib "$work/obj-macos-$arch"/*.o -o "$work/libaudiolab.$arch.dylib"
        done
        # One file for both processors, like "lipo -create".
        python3 - "$bin/libaudiolab.macos.universal.dylib" "$work/libaudiolab.aarch64.dylib" "$work/libaudiolab.x86_64.dylib" <<'PY'
import struct, sys
from pathlib import Path
slices = [Path(name).read_bytes() for name in sys.argv[2:]]
header, body, offset = struct.pack(">II", 0xCAFEBABE, len(slices)), b"", 1 << 14
for data in slices:
    cpu, subtype = struct.unpack("<ii", data[4:12])
    header += struct.pack(">iiIII", cpu, subtype, offset, len(data), 14)
    padding = -len(data) % (1 << 14)
    body += data + bytes(padding)
    offset += len(data) + padding
Path(sys.argv[1]).write_bytes(header.ljust(1 << 14, b"\0") + body)
PY
    fi
done
ls -la "$bin"
