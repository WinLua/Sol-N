#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 2 || $# -gt 3 || ( $1 != lua55 && $1 != luajit ) ]]; then
    echo "Usage: bash maintenance/ci/linux.sh {lua55|luajit} WORK_DIRECTORY [20|23]" >&2
    exit 2
fi
if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
    echo "Expected native Linux x86_64" >&2
    exit 1
fi
runtime=$1
standard=${3:-20}
case "$standard" in
    20) expected_standard=202002 ;;
    23) expected_standard=202302 ;;
    *) printf 'Unsupported C++ standard %s\n' "$standard" >&2; exit 2 ;;
esac
script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
repo_root=$(cd -- "$script_dir/../.." && pwd)
mkdir -p -- "$2"
work=$(cd -- "$2" && pwd)

fetch_verified() {
    local url=$1 destination=$2 sha256=$3
    curl --fail --location --silent --show-error --retry 3 --output "$destination" "$url"
    printf '%s  %s\n' "$sha256" "$destination" | sha256sum --check
}

assert_x64() {
    if ! LC_ALL=C readelf -h "$1" | grep -E 'Machine:[[:space:]]+Advanced Micro Devices X86-64' >/dev/null; then
        printf 'Wrong machine type in %s\n' "$1" >&2
        exit 1
    fi
}

cc=$(command -v clang-18)
cxx=$(command -v clang++-18)
"$cxx" --version
xmake="$work/xmake"
# The standard Linux bundle requires a newer glibc than Ubuntu 24.04.
fetch_verified https://github.com/xmake-io/xmake/releases/download/v3.1.3/xmake-bundle-v3.1.3.cosmocc \
    "$xmake" 802b1565d5478adfca1108b40f3b14e05db8dec93dcaeb2c1426fa12032f66de
chmod +x "$xmake"
export XMAKE_STATS=false XMAKE_GLOBALDIR="$work/xmake-global" XMAKE_CONFIGDIR="$work/xmake-config"
"$xmake" --version

lua_source="$work/lua-src"
lua_prefix="$work/lua"
mkdir -p "$lua_source" "$lua_prefix/include" "$lua_prefix/lib"
if [[ $runtime == lua55 ]]; then
    lua_link=lua
    fetch_verified https://www.lua.org/ftp/lua-5.5.1.tar.gz \
        "$work/lua.tar.gz" 1c4b4068d67061f2a2231ad2b5422e77acea1487ea9890f6320af614f4373dce
else
    lua_link=luajit
    revision=b82d612fe6d4d9901e63cb9fb9d7ddd201b03180
    fetch_verified "https://codeload.github.com/LuaJIT/LuaJIT/tar.gz/$revision" \
        "$work/lua.tar.gz" f3d3ac2702e8fac5e7db30d8ac8092e5180113f769d6f5ae0ac88d1f79c2ae9e
fi
tar -xf "$work/lua.tar.gz" -C "$lua_source" --strip-components=1
src="$lua_source/src"
consumer_defines=()
if [[ $runtime == lua55 ]]; then
    make -C "$src" -j4 linux "CC=$cc -std=gnu99"
else
    make -C "$lua_source" -j4 BUILDMODE=static "CC=$cc"
    cp "$src/luajit.h" "$lua_prefix/include/"
    consumer_defines=(-DSOL_N_EXPECT_JIT=1 -DSOL_LUAJIT=1)
fi
cp "$src"/{lua.h,lua.hpp,luaconf.h,lualib.h,lauxlib.h} "$lua_prefix/include/"
cp "$src/lib$lua_link.a" "$lua_prefix/lib/"

catch_source="$work/catch2-src"
catch_prefix="$work/catch2"
mkdir -p "$catch_source"
fetch_verified https://github.com/catchorg/Catch2/archive/refs/tags/v3.16.1.zip \
    "$work/catch2.zip" 7509086e230246c393e82a4065b0c2b3b934c3f9e0572b7ab4927a74cf50efc0
unzip -q "$work/catch2.zip" -d "$catch_source"
catch_source="$catch_source/Catch2-3.16.1"
cmake -S "$catch_source" -B "$work/catch2-build" -G Ninja \
    "-DCMAKE_CXX_COMPILER=$cxx" -DCMAKE_BUILD_TYPE=Release "-DCMAKE_INSTALL_PREFIX=$catch_prefix" \
    -DCMAKE_INSTALL_LIBDIR=lib -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTING=OFF \
    -DCATCH_INSTALL_DOCS=OFF -DCATCH_BUILD_TESTING=OFF -DCATCH_BUILD_EXAMPLES=OFF
cmake --build "$work/catch2-build" --parallel 4
cmake --install "$work/catch2-build"

cd "$repo_root"
build="$work/regression"
installed="$work/installed"
"$xmake" f -c -y -p linux -a x86_64 -m release -o "$build" --toolchain=clang \
    "--cc=$cc" "--cxx=$cxx" "--ld=$cxx" "--lua_runtime=$runtime" "--lua_prefix=$lua_prefix" \
    "--catch_prefix=$catch_prefix" --regression=y "--cppstd=cxx$standard" --pch=y
"$xmake" build -j 4
mapfile -d '' -t executables < <(find "$build" -type f -executable \
    \( -name sol-smoke -o -name 'sol2.tests.*' \) -print0)
if [[ ${#executables[@]} != 26 ]]; then
    printf 'Expected 26 XMake checks, found %s executables\n' "${#executables[@]}" >&2
    exit 1
fi
for executable in "${executables[@]}"; do
    assert_x64 "$executable"
done
"$xmake" test -j 2
smoke_output=$("$xmake" run sol-smoke)
printf '%s\n' "$smoke_output"
if [[ $smoke_output != *"cplusplus=$expected_standard)"* ]]; then
    printf 'Smoke test did not report C++%s\n' "$standard" >&2
    exit 1
fi

# Run the installed-header consumer once per runtime.
if [[ $standard != 20 ]]; then exit 0; fi
"$xmake" install -o "$installed" sol-n

"$cxx" -std=c++17 -O2 "${consumer_defines[@]}" -I "$installed/include" -I "$lua_prefix/include" \
    "$script_dir/consumer.cpp" "$lua_prefix/lib/lib$lua_link.a" -ldl -lm -pthread -o "$work/consumer"
assert_x64 "$work/consumer"
"$work/consumer"
printf 'Installed C++17 consumer passed on Linux x64 / %s\n' "$runtime"
