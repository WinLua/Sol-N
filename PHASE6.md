# Phase 6 — Multi-file C++20 binding builds

This experiment uses the same seven C++ translation units in every build.
Six units register a device, shared storage, tensor usertype, tensor
operations, a session and protected callbacks. A Lua script checks shared
ownership through garbage collection, shape checks and exception propagation.
It runs an eight-element tensor workload with Lua calling C++ and C++
calling back into Lua. It checks a checksum of 2,160,000 on both runtimes.
The workload models the binding layer of a tensor library. Its kernels
are small loops inside the example.

## Upstream separate compilation

The upstream branch `feature/non-header-only` was verified at
`edf525d5b5a4b3801f07fc37bd5924fad5581b18`. Its root CMake target is still
`INTERFACE`. The source tree starts extracting pair iteration and the
compatibility implementation. The pairs source contains unresolved
identifiers such as `m_L` and `source_`, and the header-only include path
for its implementation does not match the tree. A direct Apple Clang
probe with Lua 5.5.1 failed first in the `SOL_DLL` conditional and the
compatibility headers. The LuaJIT source probe with `SOL_DLL=0` failed
on the missing `compat-5.3.c.h`. These are independent obstacles to
building the branch. [Upstream snapshot](https://github.com/ThePhD/sol2/tree/edf525d5b5a4b3801f07fc37bd5924fad5581b18)

The benchmark's static Sol-N target moves `default_at_panic`,
`default_traceback_error_handler` and `push_type_panic_string` into one
archive. The same implementation bodies are inline in the other modes.
This tests the effect of moving non-template code out of line while C++
continues to instantiate type-specific bindings in each translation unit.
It does not measure a more extensive design that moves implementation
dependencies behind a smaller public interface. The experimental library
and its consumers share a Lua ABI and Sol configuration.

## Results

Apple Clang 21 on macOS ARM64 with Lua 5.5.1 and LuaJIT 2.1.1795877850.
Median across three trials per combination. The runtime unit is one
eight-element binding workload iteration. [Raw samples](maintenance/phase6/results.csv)

| Runtime | Mode | Clean (s) | Clean peak (MiB) | Incremental (s) | Incremental peak (MiB) | Runtime (ns/step) |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| Lua 5.5.1 | headers | 3.501 | 233.9 | 0.994 | 180.7 | 390.4 |
| Lua 5.5.1 | pch | 2.502 | 214.2 | 0.479 | 121.3 | 386.0 |
| Lua 5.5.1 | compiled | 3.262 | 232.6 | 0.917 | 179.7 | 387.5 |
| LuaJIT | headers | 4.042 | 237.5 | 1.087 | 184.9 | 411.7 |
| LuaJIT | pch | 4.049 | 217.7 | 0.616 | 122.6 | 406.9 |
| LuaJIT | compiled | 3.613 | 238.2 | 0.984 | 183.5 | 410.5 |

PCH reuse cut incremental wall time by 52% with Lua 5.5.1 and 43% with
LuaJIT. Peak compiler RSS on that edit fell by about one-third in both
cases. Creating the PCH still left the Lua 5.5.1 clean build 29% faster.
The LuaJIT clean build varied substantially across rounds. PCH took
2.43–6.17 seconds and the header-only build took 3.31–4.93 seconds.
The medians were effectively tied.

The experimental archive's clean-build medians were 7–11% lower than
header-only. The direction changed between rounds, so a durable speedup
is unconfirmed. The archive made little difference to peak memory.
Executable size was identical across modes for each runtime. The PCH
files occupied about 27 MiB per runtime, and the static archives were
about 10–13 KiB. Runtime medians varied by about 1% across the modes on
each runtime, with the same checksum in every trial.

The regular C++20 XMake suite also passed 26/26 checks on each runtime
with the experimental macro disabled. Both archives exported all three
extracted functions.

The experiment supports testing PCH on Torch-N's C++20 binding target
once it has several translation units. A compiled Sol-N design would need
to move enough implementation dependencies out of the consumer headers
to demonstrate an additional benefit on a larger workload.

## Reproduce

Run from the Sol-N root with Python 3, Apple Clang and XMake 3.1.3.
Supply existing Lua prefixes as described in [Phase 4](PHASE4.md).
The output directory should be new.

```sh
python3 maintenance/phase6/run.py build/phase6 \
    --prefixes /path/to/deps --jobs 4 --samples 3
```

Each case starts with an isolated XMake project and empty build directory.
The clean wall time starts after configuration and includes compilation,
PCH creation or archive creation where applicable, and linking. The
incremental build changes only the callback source and checks that XMake
compiles exactly one file. The XMake object cache is disabled. Cases run
serially with up to four build jobs each. The runner reverses case order
in the second round to vary ordering.

Peak memory is the maximum individual compiler RSS from a serial replay
of the recorded XMake commands. It excludes linker RSS and does not
measure concurrent build memory. The runtime benchmark reports the
median of seven timed samples after two warmups, with 20,000 iterations
per sample. GC runs before each sample and can also run during it.
