# Phase 3 runtime qualification

The tested implementation is [270eaace](https://github.com/WinLua/Sol-N/commit/270eaace5b76cbc927e21b998094598aec4e2f4d). This is an integration candidate for a C++20 binding pilot. The library still supports C++17. Use the full include tree and one matching Lua runtime per build. The generated single header and a packaged Xrepo release have not been qualified.

## Branches for upstream review

Each topic starts from ThePhD/sol2 develop at c1f95a77. The integration branch preserves individual commits. Review existing PRs with their authors before opening another submission.

| Branch | Origin | Change |
| --- | --- | --- |
| [fix/lua55](https://github.com/WinLua/Sol-N/tree/fix/lua55) | [#1723](https://github.com/ThePhD/sol2/pull/1723), halx99 | Use the 5.5 API and generate the allocator seed with luaL_makeseed. Preserve older signatures. Add 5.5.1 to the bundled CMake path separately. |
| [fix/registry](https://github.com/WinLua/Sol-N/tree/fix/registry) | [#1716](https://github.com/ThePhD/sol2/pull/1716) | Fix temporary registry ownership on indexing. The isolated C++17 LuaJIT probe grew from 12 to 212 entries before the fix and stayed at 12 after it. Auxiliary-key replacement in the larger #1677 remains a separate review item. |
| [fix/destructor](https://github.com/WinLua/Sol-N/tree/fix/destructor) | [#1758](https://github.com/ThePhD/sol2/pull/1758) | Invoke the stored pointer destructor even for non-public pointee destructors. Test shared ownership and exactly-once custom and ordinary deletion. |
| [fix/lambda](https://github.com/WinLua/Sol-N/tree/fix/lambda) | [#1743](https://github.com/ThePhD/sol2/issues/1743) | Use per-type registry keys for automatic GC tables. Preserve explicit named keys. A forced display-name collision failed the identity test before the fix. This simulates the reported compiler behavior. |
| [fix/sentinel](https://github.com/WinLua/Sol-N/tree/fix/sentinel) | [#1690](https://github.com/ThePhD/sol2/pull/1690) | Correct sentinel access and initialize the end iterator. The accessor-only patch still returned zero map entries. Exercise ordered, unordered and empty maps. |
| [fix/luajit-boundary](https://github.com/WinLua/Sol-N/tree/fix/luajit-boundary) | LuaJIT suite | Preserve callback diagnostics by making exception propagation opt-in. Honor checked argument conversion independently of unwinding policy. |
| [fix/table-sections](https://github.com/WinLua/Sol-N/tree/fix/table-sections) | Catch section traversal | Keep #1266 checks with their table setup. No assertions removed. |

## Results

Apple Silicon, Apple Clang 21, Release C++17, CMake 4.5.1, Ninja and Catch2 at 12dc2822284d23dae8cada9783a5aada50ceb1b8. These are the default upstream CTest targets plus the new registry targets. Upstream's optional SOL2_BROKEN_TESTS group remains disabled.

| Runtime | CTest | Binding smoke on macOS | Windows C++20 |
| --- | --- | --- | --- |
| Lua 5.5.1 | 25/25 | C++17, 20, 23, 26 | x64 and ARM64 embed executable and module linked |
| LuaJIT 2.1 b82d612fe6d4d9901e63cb9fb9d7ddd201b03180 | 25/25 | C++17, 20, 23, 26 | x64 and ARM64 smoke executables linked |
| Lua 5.4.4 | 25/25 | CTest only | Untested |

Both primary runtimes loaded the C++20 module and exercised a function and stateful counter. Lua 5.5.1 also ran the WinLua custom-allocator embedding example. Windows results are LLVM-MinGW cross-links only. Native Windows, Linux, MSVC, and full C++23/26 suites remain unverified.

The first LuaJIT run failed six targets across three test groups. Exception text was lost, a numeric argument reached a checked boolean callback and a Catch section could run without its table fixture. After correction, the simple regression executable passed 100 randomized orders per primary runtime (seeds 1 through 100). A focused C++20 AddressSanitizer and UndefinedBehaviorSanitizer build of the new binding regressions passed 32 assertions in 10 cases per primary runtime. Lua libraries were prebuilt. This is not exhaustive leak detection.

## Reproduce

Use clean output directories, the Lua 5.5.1 source root containing src/lua.h, the built LuaJIT src directory containing libluajit.a, and the pinned Catch2 checkout. The helper uses the existing upstream CMake suite and an explicit test-only LuaJIT package adapter. It does not install anything globally.

```sh
JOBS=4 ./maintenance/test-runtimes.sh "$PWD/../sol-test" \
  "$LUA55_ROOT" "$LUAJIT_SRC" "$CATCH2_ROOT"
```

For the 5.4.4 compatibility run, follow [the baseline](BASELINE.md) with the current headers and tests. Use the same compiler flags and a clean build for each ABI.

## Using the bindings

Keep `#include <sol/sol.hpp>` and the `sol::` namespace. Use `sol::state_view` for a borrowed state and keep referenced objects inside the VM lifetime. Use protected calls for errors crossing Lua and C++. With LuaJIT, native exception propagation now requires an explicit `SOL_EXCEPTIONS_SAFE_PROPAGATION=1` opt-in. Keep settings identical across translation units. The default is the configuration qualified here. Enable `SOL_ALL_SAFETIES_ON=1` for checked bindings as in the regression suite.

Begin migration with a standalone provider or tensor wrapper alongside the existing implementation. Check aliasing, disposal, exception paths and numerical parity before switching consumers. No Torch-N code or model formats are changed by this revision.
