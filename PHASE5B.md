# Phase 5B — Precompiled headers and include costs

Keep PCH opt-in. On the primary Lua 5.5.1 / C++20 configuration, reuse
lowered median compile time by 27% and peak compiler RSS by 25%. Creating
the PCH and compiling one object took an estimated 1.516 seconds versus
1.076 seconds without it. The estimate favors reuse starting at three
similar compilations. For LuaJIT / C++20 the estimate is two. Measure
the actual application before treating these thresholds as build policy.

Removing three includes alone produced mixed results. Under C++20 the
time differences were below 2% on both runtimes. Three samples do not
establish a consistent improvement. These are build costs only.

## Validation

- Apple Clang 21, macOS ARM64, XMake 3.1.3 and Catch2 3.16.1. All 26
  checks passed without a PCH in each of eight runtime and standard
  combinations. All eight PCH smoke builds also executed successfully.
- GCC 16.2 syntax-checked each edited header independently in all eight
  configurations. All 24 checks passed.
- LLVM-MinGW compiled and linked the C++20 Lua 5.5.1 smoke target using
  PCH for Windows x64 and ARM64. Windows execution remains unverified.

## Measurements

The [raw samples](maintenance/phase5b-compile.csv) compare Phase 5 and
Phase 5B without a PCH, then separate PCH creation and reuse. Each cell
shows seconds / peak MiB. The last column estimates the first number of
similar object compilations for which the saved time covers creation,
assuming serial compilation and a single shared PCH.

| Runtime | C++ | Phase 5 | Phase 5B | Create PCH | Reuse PCH | Break-even |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Lua 5.5.1 | 17 | 0.948 / 190.1 | 0.980 / 190.1 | 0.555 / 186.3 | 0.747 / 154.7 | 3 |
| Lua 5.5.1 | 20 | 1.091 / 213.2 | 1.076 / 213.2 | 0.726 / 216.5 | 0.790 / 159.0 | 3 |
| Lua 5.5.1 | 23 | 1.121 / 221.0 | 1.115 / 220.6 | 0.720 / 209.9 | 0.733 / 173.0 | 2 |
| Lua 5.5.1 | 26 | 1.286 / 222.6 | 1.207 / 220.1 | 0.742 / 208.5 | 0.801 / 174.7 | 2 |
| LuaJIT | 17 | 1.010 / 196.0 | 1.018 / 196.5 | 0.562 / 190.1 | 0.803 / 158.4 | 3 |
| LuaJIT | 20 | 1.224 / 219.3 | 1.202 / 219.5 | 0.745 / 216.3 | 0.710 / 162.1 | 2 |
| LuaJIT | 23 | 1.215 / 228.3 | 1.159 / 227.2 | 0.716 / 213.5 | 0.770 / 177.3 | 2 |
| LuaJIT | 26 | 1.382 / 228.0 | 1.253 / 227.5 | 0.806 / 211.8 | 0.823 / 179.2 | 2 |

## XMake

C++17 remains the default. To try the C++20 binding example with a
precompiled header (PCH), run these commands from the checkout.

```sh
xmake f -c -y -m release -o build/lua55-20-pch --cppstd=cxx20 --pch=y
xmake build -v sol-smoke
xmake run sol-smoke
```

For LuaJIT, use `--lua_runtime=luajit` with a different output directory.
The option affects only `sol-smoke`. It does not change downstream projects,
CMake, or the Xrepo package. Header isolation tests need ordinary includes
so that missing dependencies remain visible. The benchmark and regression
sources also use different configuration macros.

In an application, use `set_pcxxheader("src/pch.hpp")` inside an XMake C++
target. Put `#include <sol/sol.hpp>` in that header. Keep Lua headers,
language mode, architecture and Sol configuration consistent across the
target. Set shared macros with `add_defines` before the PCH is built.
Keep explicit includes in each source so the target can build without it.
A stable header shared by several binding files is a better candidate
than a file that changes on every edit.

## Include review

Removed unused includes from three headers. The table counts nonblank lines
after preprocessing a single C++20 include on Apple Clang 21 with libc++,
Lua 5.5.1, `-DNDEBUG -E -P` and no PCH.

| Header | Phase 5 | Phase 5B | Removed include |
| --- | ---: | ---: | --- |
| `sol/forward.hpp` | 32,107 | 5,916 | `<string_view>` |
| `sol/demangle.hpp` | 48,857 | 48,857 | `<locale>` |
| `sol/usertype_core.hpp` | 74,831 | 74,831 | `<sstream>` |
| `sol/sol.hpp` | 80,166 | 80,166 | No direct change |

The narrow forward header benefits most. The umbrella header still includes
`<sstream>` through `stack_core.hpp` for stream-based usertype conversion.
Other headers can supply the same dependencies transitively. For example,
the C++26 umbrella count fell from 76,532 to 75,019 lines with this libc++.
Line counts measure input volume, not compiler time.

## Reproduce the measurements

Use [the Phase 5 setup](PHASE5.md) and a separate checkout of `f6c56e31`
for the baseline. Run the following with Apple Clang and XMake 3.1.3.

```sh
python3 maintenance/standards.py build/phase5b --pch \
    --prefixes /path/to/deps --baseline-include /path/to/phase5/include
```

Add `--measure-only` if the ordinary regression matrix already ran separately.
The PCH smoke builds and execution still run. The Python PCH mode requires
Clang's explicit `-include-pch` flag. XMake 3.1.3 omits it from the exported
compilation database, so this mode captures the verbose rebuild commands.
It checks the language flag and PCH path before replaying them with private
output files. The non-PCH variants use the same command with both forced
include flags removed. The baseline substitutes only the Sol include path.

The benchmark compiles [smoke.cpp](maintenance/smoke.cpp) at `-O3` on macOS
ARM64 with Apple Clang 21, Lua 5.5.1 and LuaJIT 2.1.1795877850. One compiler
runs at a time, bypassing XMake's object cache. Each cell reports independent
medians after one warmup and three timed samples with alternating order.
Times exclude linking and configuration. Memory is peak resident memory
per compiler process. For the first object, add the two PCH times and take
the larger memory peak. Actual parallel build memory will differ.
