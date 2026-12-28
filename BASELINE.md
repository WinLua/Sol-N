# Sol-N baseline

The library and original tests match [c1f95a77](https://github.com/ThePhD/sol2/commit/c1f95a773c6f8f4fde8ca3efe872e7286afe4444). No WinLua header overlay was used. Tests ran on Apple Silicon with Apple Clang 21.0.0, CMake 4.5.1 and Ninja. Windows builds used LLVM-MinGW Clang 23.1.8.

## Original suite

**23 of 23 CTest targets passed** in Release with C++17 and Lua 5.4.4, including safety-enabled variants. CTest reported 5.85 seconds excluding compilation. These are test targets, not individual assertions. Upstream tracks Catch2 devel, so pin its tested revision when reproducing.

From the source root, use a new build directory outside the checkout.

```sh
out="$(mktemp -d)"
git clone https://github.com/catchorg/Catch2.git "$out/Catch2"
git -C "$out/Catch2" checkout --detach 12dc2822284d23dae8cada9783a5aada50ceb1b8
cmake -S . -B "$out/suite" -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CXX_STANDARD=17 -DSOL2_TESTS=ON -DSOL2_LUA_VERSION=5.4.4 \
  -DFETCHCONTENT_SOURCE_DIR_CATCH2="$out/Catch2"
cmake --build "$out/suite" -j 6
ctest --test-dir "$out/suite" --output-on-failure
```

## Binding smoke test

[smoke.cpp](maintenance/smoke.cpp) exercises construction, method calls, callbacks, result conversion and collection. It does not test a custom allocator or replace the full suite.

| Headers and runtime | macOS arm64, C++17/20/23/26 | Windows x64, C++17 | Windows ARM64, C++17 |
| --- | --- | --- | --- |
| Upstream + LuaJIT 2.1, b82d612f | All four ran successfully | Linked PE x64 | Linked PE ARM64 |
| Upstream + Lua 5.5.1 | All four failed to compile | Compile failed | Compile failed |
| [PR 1723](https://github.com/ThePhD/sol2/pull/1723) at 16a9fabb + Lua 5.5.1, isolated headers | All four ran successfully | Linked PE x64 | Linked PE ARM64 |

LuaJIT reports the Lua 5.1 API. The Lua 5.5.1 failures include the version guard, missing LUA_ERRGCMM and a changed lua_newstate signature. C++26 refers only to the compiler mode used. Native Windows, Linux, MSVC, full LuaJIT and full Lua 5.5 suites remain unverified.

Set SOL_INCLUDE to the checkout's include directory, LUA_INCLUDE to the runtime headers, LUA_LIB to its static archive and STD to 17, 20, 23 or 26. Use matching headers and library for each run.

```sh
/usr/bin/time -l c++ -std=c++"$STD" -O2 -I"$SOL_INCLUDE" -I"$LUA_INCLUDE" \
  maintenance/smoke.cpp "$LUA_LIB" -o "$out/smoke"
"$out/smoke"
wc -c "$out/smoke"
```

For the isolated comparison, fetch the head into a local review ref, verify its SHA against [the review](REVIEW-RUNTIME.md), then extract only its include tree into a separate directory. For Windows, substitute the corresponding LLVM-MinGW clang++ driver, target headers and target LuaJIT archive or Lua 5.5 import library. Inspect each .exe with `file` before testing on the target.

### LuaJIT native build observations

Each row is one compile and link, including the static LuaJIT library. Wall time and peak resident bytes come from macOS time. Do not infer relative performance from single observations.

| Mode | Seconds | Peak resident bytes | Executable bytes |
| --- | ---: | ---: | ---: |
| C++17 | 0.96 | 202178560 | 796512 |
| C++20 | 1.04 | 226689024 | 778656 |
| C++23 | 1.07 | 235536384 | 778656 |
| C++26 | 1.09 | 237027328 | 778656 |
