# Sol-N with XMake

Sol-N remains a C++17 header-only library. Continue using `<sol/sol.hpp>` and
`sol::`. For an application, see the [local Xrepo recipe and example](xrepo/README.md).
The package and WinLua4 source builds pin the same Sol-N headers at `db3ca4f1`.
The packaging changes do not require a new header revision.

## Build from a checkout

Use XMake 3.1.3 or newer. Run these commands from the repository root.
The default build uses Lua 5.5.1 and runs a small binding check with `xmake test`.
The full configuration adds Catch2 3.16.1 and the benchmark.

```sh
xmake f -c -y -m release -o build/lua55 --regression=y --benchmarks=y
xmake build
xmake test
xmake run sol-smoke
xmake run sol-bench 500000
xmake install -o "$PWD/build/stage" sol-n

xmake f -c -y -m release -o build/luajit --lua_runtime=luajit --regression=y --benchmarks=y
xmake build
xmake test
xmake run sol-smoke
xmake run sol-bench 500000 off
xmake run sol-bench 500000 on
```

Use a separate output directory per ABI. Reconfigure before switching runtimes.
Xrepo selects LuaJIT commit `707c12bf` through the local `sol-n-luajit` recipe
on native Apple Silicon and `luajit 2.1.0-beta4.20260109` elsewhere. To supply prebuilt dependencies,
append `--lua_prefix=/path/to/lua --catch_prefix=/path/to/catch2` to the
configuration command. Each prefix needs an include directory and a lib
directory. The default library names are `lua` or `luajit`, and `Catch2`.
Use matching architectures and runtime libraries. The smoke target checks
the chosen ABI's headers. Use `--cppstd=cxx20` to change the language mode.

## Windows cross-build

With LLVM-MinGW on macOS and the corresponding WinLua4 SDK, set LLVM and SDK
to their absolute paths. For Windows ARM64 use `arch=arm64` and
`triplet=aarch64-w64-mingw32` and switch SDKs.

```sh
arch=x86_64
triplet=x86_64-w64-mingw32
xmake f -c -y -p mingw -a "$arch" -o "build/windows-$arch" \
    --mingw="$LLVM" --cc="$LLVM/bin/$triplet-clang" \
    --cxx="$LLVM/bin/$triplet-clang++" --ld="$LLVM/bin/$triplet-clang++" \
    --lua_prefix="$SDK" --lua_link=lua55
xmake build sol-smoke
```

The checkout's Sol-N headers precede the SDK include directory so an older
bundled copy cannot shadow them. Both Lua 5.5.1 builds linked against
`liblua55.dll.a`. The resulting PE files were checked for x86-64 and ARM64.
Windows execution and native Linux testing remain open.

## macOS ARM64 validation

Apple Clang 21, C++17 release, XMake 3.1.3. The [CMake harness](maintenance/test-runtimes.sh)
ran clean builds with source inputs. The XMake suite mirrors the 25 default
CTest names and adds the binding smoke test. Optional broken tests are excluded.

| Runtime | XMake with local libraries | CMake / CTest |
| --- | ---: | ---: |
| Lua 5.5.1 | 26/26 | 25/25 |
| LuaJIT 2.1.1795877850 | 26/26 | 25/25 |

With dependencies built through Xrepo, Lua 5.5.1 and LuaJIT 2.1.1767980792
also passed 26/26 each. On Apple Silicon the stock Xrepo LuaJIT port at
xmake-repo `91168dbc` failed 11 of 26 checks. Its standalone executable
also crashed on `local a=1; assert(a<2); print(a)`. Rebuilding the same LuaJIT
commit with its own Makefile fixed the failures. The local recipe applies
that workaround only to native macOS ARM64 and runs a comparison during
installation. The underlying port defect has not been isolated further.

A separate C++20 application used the installed CMake export via
`find_package(sol2 CONFIG REQUIRED)` and `sol2::sol2` with Lua 5.5.1.
The XMake install placed the headers under `include/sol` and the MIT license
under `licenses/sol-n`. The Xrepo example ran with each of the three runtime
settings, including application-supplied Lua.

## Lua calling C++ on the Mac

Median nanoseconds per call, lower is faster. Each cell is the median of five
process medians using the local libraries above. Each process ran two warmups
and nine timed samples of 500,000 calls per path, alternating order and
checking every sum. The timed loop includes Lua dispatch and one protected
call per sample. It excludes initialization and script compilation.

| Runtime | Double via C API | Double via Sol-N | Counter step via C API | Counter step via Sol-N |
| --- | ---: | ---: | ---: | ---: |
| Lua 5.5.1 | 9.38 | 14.24 | 22.11 | 17.48 |
| LuaJIT off | 7.98 | 9.82 | 18.67 | 14.53 |
| LuaJIT on | 8.04 | 9.90 | 18.97 | 15.01 |

The simple function cost an extra 4.86 ns with Sol-N on Lua 5.5.1.
The method benchmark favored Sol-N by 4.63 ns against a C wrapper using
`luaL_checkudata` on every call. The wrappers perform different checks and
dispatch. These results describe these two implementations only. They do
not predict tensor throughput, training time or a speedup over upstream Sol.
