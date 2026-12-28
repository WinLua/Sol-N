# Sol-N closeout and Torch-N qualification

Torch-N's CPU bindings use the header-only Sol-N snapshot
`d551304b54b0c4a356eb65b85336122e9a079bb9` with C++20 and XMake PCH.
Sol-N still supports C++17 consumers and the existing CMake export.
The [local Xrepo recipe](xrepo/README.md) exposes the same snapshot as
`sol-n 0.1.1`. Its consumer ran with Lua 5.5.1, LuaJIT and application-provided Lua.

The Torch-N snapshot was taken from its in-progress checkout based on
`f1e1063`. This identifies the starting Git revision. The [input hashes](maintenance/phase7/torch-n-source-sha256.txt)
identify key working files and the benchmark checkpoint. Torch-N's
implementation and release remain in its own repository.

## CPU qualification

- macOS ARM64 passed the 96-test Torch suite, with 507 assertions per run.
  The same binaries exercised scalar TH and Accelerate on Lua 5.5.1 and
  LuaJIT 2.1.1795877850, using both the legacy and Sol-N operation routes.
- All 16 operation-group combinations passed the gradient, CNN and XOR
  checks on each runtime. The public graph checks passed in both modes.
- The PyTorch 2.16.0 reference checked 125 operation values and 103
  ownership values per dtype across each runtime/provider pair.
  Maximum absolute differences were 4.441e-16 for Float64 and 1.49e-7
  for Float32 across the two fixtures.
- AddressSanitizer-instrumented scalar runners passed the device,
  ownership and graph tests in both routes on both runtimes. This run
  instrumented the C and C++ runner sources. It used an existing static
  LuaJIT archive and disabled leak reporting. The normal test runner also
  checks that the native tensor handle count is zero after closing Lua.
- The Windows x64 and ARM64 scalar runners for both Lua runtimes linked,
  passed PE architecture and import checks, and produced valid ZIPs.
  [Archive hashes](maintenance/phase7/windows.sha256)

Native Windows and Linux execution, out-of-memory recovery, and GPU device
support remain outside this CPU qualification.

## Torch-N and PyTorch

Single-thread Float64 CPU time on macOS ARM64 with Accelerate on Torch-N.
The workload uses a fixed MNIST checkpoint and the same 128-image batches.
Training covers ten Adam updates. Inference covers twenty forward passes.
The table pools 14 timed samples per Torch-N route and runtime and 28 for
PyTorch. Rounds ran in legacy, Sol-N, Sol-N, legacy order.
[Raw samples](maintenance/phase7/mnist.csv)

| Runtime / route | Training (ms) | Inference (ms) |
| --- | ---: | ---: |
| Lua 5.5.1 / legacy | 3.585 | 1.684 |
| Lua 5.5.1 / Sol-N | 3.247 | 1.491 |
| LuaJIT / legacy | 3.596 | 1.579 |
| LuaJIT / Sol-N | 3.209 | 1.453 |
| PyTorch 2.16.0 | 3.455 | 1.260 |

All route and reference checksums agreed within the harness tolerance.
Training timing ranges overlapped, including the PyTorch reference.

The [paired workload](maintenance/phase7/torch_pair.py) isolates smaller
operations with identical inputs and five alternating samples per route.
The 64×64 case measures matrix multiplication plus a sum. The shared
view case narrows a 64×64 tensor and reads the view's element count.
The 32→16→10 model measures ten Adam updates on a 32-item synthetic
batch and includes per-sample model setup.
[Raw samples](maintenance/phase7/torch-pair.csv)

| Workload | Unit | Lua 5.5.1 legacy → Sol-N | LuaJIT legacy → Sol-N |
| --- | --- | ---: | ---: |
| 64×64 multiply + sum | µs per operation | 7.718 → 7.240 | 7.685 → 7.208 |
| Shared narrow + element count | ns per operation | 303.4 → 210.2 | 345.5 → 220.1 |
| Small model training | ms for ten updates | 0.811 → 0.829 | 1.203 → 1.810 |

The small model results vary by runtime and workload. The individual operation benchmarks keep inputs in the corresponding
legacy userdata or Sol-N usertype. The MNIST and small-model runs include
the graph route and any conversion it performs.

## Binding calls

Apple Clang 21, C++20 release, the same Lua scripts and checksum for all
three bindings. Each process warms up twice and rotates nine timed
samples of 500,000 calls. The table reports the median of five process
medians. LuaBridge3 uses cached revision `9825b29a`. The wrappers perform
their own validation and dispatch. These measurements include the Lua loop.
[Harness](maintenance/phase7/callbacks/benchmark.cpp) · [Raw samples](maintenance/phase7/callbacks.csv)

| Runtime | Call | C API (ns) | Sol-N (ns) | LuaBridge3 (ns) |
| --- | --- | ---: | ---: | ---: |
| Lua 5.5.1 | double | 10.03 | 15.42 | 18.54 |
| Lua 5.5.1 | counter.step | 28.40 | 17.16 | 52.18 |
| LuaJIT off | double | 8.00 | 11.51 | 17.85 |
| LuaJIT off | counter.step | 15.16 | 12.53 | 47.66 |
| LuaJIT on | double | 7.99 | 11.47 | 17.66 |
| LuaJIT on | counter.step | 15.32 | 12.49 | 47.30 |

To rerun, enter `maintenance/phase7/callbacks` and supply absolute prefixes.

```sh
xmake f -c -y -m release --lua_prefix="$LUA_PREFIX" --bridge_headers="$LUABRIDGE_SOURCE"
xmake build callbacks
xmake run callbacks 500000
```

For LuaJIT add `--lua_link=luajit` during configuration, select its prefix,
and pass `off` or `on` after the iteration count.

## Build decision

The [multi-file build experiment](https://github.com/WinLua/Sol-N/blob/7dc78736554eab5657a21a6496f748a83975f986/PHASE6.md)
found 52% and 43% faster one-file rebuilds with PCH on Lua 5.5.1 and LuaJIT,
respectively. PCH remains an application build choice. The experimental
archive moved three non-template functions out of line. Its build results
varied and the prototype requires more work for single-header generation.
The separate-compilation experiment remains on its own branch.

The tested CPU binding handoff completes the numbered Sol-N roadmap.
Further Torch-N migration, broader platform qualification and any
registry submission can be tracked as follow-up work.
