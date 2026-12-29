# Runtime and correctness review

These are static reviews against the upstream development baseline. The tests below are proposed validation, except where execution is explicitly noted. A disposition is a recommendation for integration.

## [#1723](https://github.com/ThePhD/sol2/pull/1723) · Lua 5.5 support

Author halx99, revision `16a9fabb7ae525d644d3343f15b1de39c8865ecd`.

**Accept with corrections.** Extends compatibility guards and selects the appropriate `lua_newstate` signature. The new helper defaults its seed to zero, which differs from Lua 5.5's `luaL_newstate` seed generation. Review the intended seed policy and keep the helper out of the global namespace. The change also touches CI and CMake, which should be reviewed independently.

Native macOS Lua 5.5.1 embedding and module smoke tests passed, and Windows x64 and ARM64 examples cross-compiled. Windows execution remains unverified. Add custom allocator tests with explicit and default seeds, then run the suite across Lua versions and LuaJIT.

## [#1716](https://github.com/ThePhD/sol2/pull/1716) · Registry reference leak

Author Assumeru, revision `ab874eb0e8ef8aea4c10074a89efa25f62a29d9a`.

**Accept pending tests.** Exposes inherited hash and equality overloads and adds mixed stack/registry comparisons. The fallback for libraries without generic unordered lookup constructs a reference, so verify its lifetime and allocation cost. The PR includes a regression test.

Run the included test on C++17 and C++20 with both standard library implementations available. Repeat lookup and collection under a leak checker and check stack balance.

## [#1758](https://github.com/ThePhD/sol2/pull/1758) · Unique usertype destruction

Author s13n, revision `1b842baa6fc4fd90486efe38916cc016c3fefe0b`.

**Accept pending tests.** Installs the stored unique-pointer destructor even when the pointee has a non-public destructor. This addresses a leak when the pointer has a valid custom deleter. Verify ownership and deletion exactly once for custom deleters, ordinary unique pointers and shared ownership.

Run the included non-destructible pointee regression and add a collection counter test for each ownership mode.

## [#1722](https://github.com/ThePhD/sol2/pull/1722) · Clang exception specification workaround

Author glebm, revision `74a3aa053e1e23f412f71658362e9c9b781f859c`.

**Narrowed for Linux Clang 18.** The Ubuntu 24.04 XMake matrix reproduced the function-pointer conversion error in the existing read-only binding regression on both Lua runtimes. The workaround omits the dependent `noexcept` on the two member-variable callback entry points for upstream Clang 18. The underlying calls keep their exception specifications. Apple Clang and other compiler versions keep the original entry-point signatures.

[Reproducing CI run](https://github.com/WinLua/Sol-N/actions/runs/52448973466).

## [#1630](https://github.com/ThePhD/sol2/pull/1630) · Variadic result assignment

Author VaderDev, revision `c1835dd0ab16bfefb488774cc994a081b744fd47`.

**Superseded.** The proposal removes two constructors to restore implicit assignment. The baseline explicitly defaults both assignment operators. A C++17 compile check of copy and move assignability for `sol::variadic_results` passed with LuaJIT. The PR conflicts in `variadic_results.hpp`.

Compile copy and move assignment examples and exercise result destruction and Lua stack balance under sanitizers.

## [#1677](https://github.com/ThePhD/sol2/pull/1677) · Lua compatibility and overhead

Author Perl99, revision `d35afb24a7222da9e030336c84bcfeb69b8a8bc0`.

**Split for review.** This branch includes the commits from #1716, #1758, #1729 and #1674 alongside changes to trampolines, traits, containers and compatibility code. Its broad diff makes regressions and performance effects hard to isolate. Review the remaining commits individually after resolving the dependencies.

Run the table traversal and raw-set regression tests, the reference leak and destructor tests, and the full runtime suite. Benchmark any claimed speedup against the same compiler and Lua build.
