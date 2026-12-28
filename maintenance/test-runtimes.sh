#!/bin/sh
# Usage: test-runtimes.sh OUTPUT_DIR LUA_SOURCE_ROOT LUAJIT_SRC CATCH2_ROOT
set -eu
if [ "$#" -ne 4 ]; then
    echo "usage: $0 OUTPUT_DIR LUA_SOURCE_ROOT LUAJIT_SRC CATCH2_ROOT" >&2
    exit 2
fi
root=$(cd "$(dirname "$0")/.." && pwd)
out=$1
lua=$(cd "$2" && pwd)
jit=$(cd "$3" && pwd)
catch=$(cd "$4" && pwd)
test -f "$lua/src/lua.h" && test -f "$catch/CMakeLists.txt" || exit 2

suite() {
    build="$out/$1"
    shift
    cmake -S "$root" -B "$build" -G Ninja -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_CXX_STANDARD=17 -DSOL2_TESTS=ON \
        "-DFETCHCONTENT_SOURCE_DIR_CATCH2=$catch" "$@"
    cmake --build "$build" --parallel "${JOBS:-4}"
    ctest --test-dir "$build" --output-on-failure
}

suite build-55 -DSOL2_LUA_VERSION=5.5.1 "-DFETCHCONTENT_SOURCE_DIR_LUA-VANILLA=$lua"
suite build-jit -DSOL2_LUA_VERSION=luajit -DCMAKE_FIND_PACKAGE_PREFER_CONFIG=ON \
    "-DLuaBuild_DIR=$root/maintenance/luajit" "-DSOL_N_JIT=$jit"
