# Phase 5 — C++ compatibility and compile cost

Keep C++17 as the public minimum and XMake default. C++20 is the preferred
mode for new applications. The C++26 checks exercise compiler draft modes.
They cannot certify the entire standard or every standard library.

## Correctness

[Issue #1762](https://github.com/ThePhD/sol2/issues/1762) affects libraries
where `std::optional` exposes iterators. GCC 16.2 / libstdc++ in C++26 mode
selected both the container and optional pushers when compiling
`lua["x"] = std::optional<int>(42)`. The same source compiled in C++23.
Apple Clang 21 / libc++ did not reproduce the ambiguity even in C++26 mode.

The fix excludes recognized optional types from container detection after
removing cv and reference qualifiers. No language-version switch is needed.
[The regression](tests/regression_tests/simple/source/optional_range.cpp)
keeps vectors classified as containers and checks both an integer and an
empty optional. It checks nil on the Lua stack because looking up a missing
global through a Sol proxy can report `type::none`.

The standalone change on `fix/optional-range` applies to upstream `c1f95a77`.
A GCC C++26 LuaJIT probe failed to compile on that base and passed after
the fix. On Sol-N, GCC 16.2 compiled and ran the focused round trip with
both Lua 5.5.1 and LuaJIT in C++23 and C++26. These were standalone probes.
The full XMake suite below used Apple Clang on macOS ARM64.

## Results on macOS ARM64

Apple Clang 21.0.0, XMake 3.1.3, Catch2 3.16.1, Lua 5.5.1 and LuaJIT
2.1.1795877850 with local library prefixes. Each run includes the 25
regression executables and the binding smoke check. All eight binaries for
the simple regression suite also passed the new case when selected directly.

The columns show Phase 4 (`23b448ed`) → Phase 5 (`1f787c42`) for one release
compilation. [Individual measurements](maintenance/phase5-compile.csv)
use `baseline` and `current` for those header sets.

| Runtime | C++ | XMake checks | Seconds | Peak RSS (MiB) |
| --- | --- | ---: | ---: | ---: |
| Lua 5.5.1 | 17 | 26/26 | 0.876 → 0.877 | 190.1 → 190.6 |
| Lua 5.5.1 | 20 | 26/26 | 1.007 → 1.018 | 212.6 → 212.7 |
| Lua 5.5.1 | 23 | 26/26 | 1.033 → 1.029 | 220.4 → 220.3 |
| Lua 5.5.1 | 26 | 26/26 | 1.044 → 1.092 | 221.3 → 221.5 |
| LuaJIT | 17 | 26/26 | 0.953 → 0.930 | 195.5 → 195.5 |
| LuaJIT | 20 | 26/26 | 1.040 → 1.053 | 218.3 → 217.7 |
| LuaJIT | 23 | 26/26 | 1.097 → 1.088 | 226.0 → 225.9 |
| LuaJIT | 26 | 26/26 | 1.110 → 1.098 | 227.1 → 228.9 |

## Reproduce

Run from the repository root with Python 3.9+ and XMake 3.1.3. The runner
uses macOS or Linux process accounting and Clang/GCC-style compiler flags.
Each runtime and standard gets its own configuration and output directory.

```sh
python3 maintenance/standards.py build/standards --jobs 5
```

By default XMake resolves packages. To use prebuilt libraries, pass
`--prefixes /path/to/deps` with the [Phase 4](PHASE4.md) layout under
`lua55`, `luajit` and `catch2`. To collect the same measurements after
testing separately, use the following command with a Phase 4 checkout.

```sh
python3 maintenance/standards.py build/measure --measure-only \
    --prefixes /path/to/deps --baseline-include /path/to/phase4/include
```

The runner replays the XMake compilation database entry for
[smoke.cpp](maintenance/smoke.cpp) at release optimization. It verifies the
requested standard flag and compiles directly to an object file, bypassing
XMake's object cache. The baseline changes only the Sol include directory.
The measurements include header parsing, template instantiation and code
generation for a bound function and usertype. They exclude linking, tests,
configuration, and package builds.

Only one compiler runs at a time. One warmup per configuration precedes
three timed samples in alternating order. The runner writes individual
samples to `compile.csv`. Wall time and compiler peak resident memory are
independent medians. Peak RSS measures one compiler invocation, so these
numbers cannot predict the memory needed by a parallel build.
