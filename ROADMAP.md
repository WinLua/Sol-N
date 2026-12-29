# Sol-N maintenance and modernization roadmap

Sol-N is WinLua’s continuation of [Sol3](https://github.com/ThePhD/sol2). Preserve the MIT license, authorship, header-only distribution, `<sol/sol.hpp>` and the `sol::` API. Keep existing consumers building from the same source. Measure the cost of any change before requiring it.

The numbered program is complete through the CPU binding handoff. See the
[closeout, qualification results and final benchmarks](PHASE7.md).

## Branches and review policy

Use `main` as the default integration and release branch. Tag releases
on reviewed commits reachable from `main` using annotated
`sol-n-v<major>.<minor>.<patch>` tags. Development and experiment
branches are optional. Keep established branches and upstream tags
available for existing links and comparisons. Use `upstream` for the
original Sol repository and `origin` for WinLua’s fork. Preserve original
commits and authorship when carrying changes forward. Keep independent
upstream submissions on focused branches based on the appropriate upstream
revision.

## Phase 1 — Establish the baseline

Create a public GitHub fork, fetch all branches, tags and open PR heads, record revisions, inventory existing overlays and establish repeatable baseline tests on unchanged code. Capture compiler, build mode, timing, memory and size where measurable. Report native execution separately from cross-builds. Document missing environments and existing failures. Record review and release procedures.

Target Lua 5.5.1 first and LuaJIT 2.1 second on macOS ARM64, Windows x64 and ARM64, and Linux x64. Keep Lua 5.4 as a compatibility target and Lua 5.1–5.3 for extended checks. Start on the available Mac with LLVM-MinGW cross-builds. Native Windows and Linux runs require their own hosts or runners.

## Phase 2 — Assess community work

Review the 18 initially open submissions individually, refreshing the list before review. Prioritize correctness (#1723, #1716, #1758, #1722, #1630, #1677), then traits and performance (#1729, #1674, #1625), then build and maintenance (#1755, #1741, #1712, #1705, #1704, #1690, #1676, #1620, #1586). Investigate closed unmerged work, issue patches, active forks and the separate-compilation branch. Record author, SHA, scope, conflicts, evidence, risk and regression test for each recommendation. Distinguish unchanged acceptance, acceptance with corrections, supersession, deferral and rejection.

**Phase 2 review gate (completed).** Publish the foundation, baseline and review findings only. Review the findings before applying patches, submitting upstream, raising the C++ floor or releasing packages.

## Phase 3 — Runtime compatibility

[Integration results and branch map](PHASE3.md). The macOS suites passed in Phase 3. Native Windows and Linux coverage was added later under [Release qualification](#release-qualification).

Reconcile WinLua’s Lua 5.5 overlay with PR #1723 and issues #1721 and #1747. Check allocator seed behavior, GC, finalizers, ownership, exceptions, numerical conversions, coroutines and LuaJIT. Keep older API paths covered. Retire the WinLua overlay only after a pinned replacement passes equivalent tests.

## Phase 4 — XMake and packaging

[Build instructions and measurements](PHASE4.md). XMake builds the smoke test, regression suite and benchmarks. The [local Xrepo recipe](xrepo/README.md) supports Lua 5.5.1, LuaJIT and application-provided Lua. CMake and direct header use remain supported. Public registry submission remains open.

## Phase 5 — Language standards

[Phase 5 results and reproduction](PHASE5.md). Retain C++17 compatibility. Prefer C++20 for new development, test C++23 and probe C++26 features separately. Use feature tests and fallbacks. Prioritize demonstrated compatibility issues such as #1762 before considering concepts, span, source locations, expected, ranges or mdspan. Keep reflection (#1731) experimental. Require API regression tests and compile-cost comparisons for each change.

## Phase 5B — Precompiled headers and include costs

[Measurements and XMake instructions](PHASE5B.md). Keep precompiled headers opt-in. Preserve independent header tests and compare the cost of creating and reusing the header before adopting it in a new target.

## Phase 6 — Compilation and performance

Compared header-only, PCH and an experimental static archive in a seven-file C++20 workload. The PCH result informed Torch-N's build. The static prototype remains on the [Phase 6 branch](https://github.com/WinLua/Sol-N/tree/phase6/compiled). See the [closeout](PHASE7.md) for the C API and LuaBridge3 callback comparison.

## Phase 7 — Torch-N integration

Qualified the initial Torch-N CPU bindings for device selection, tensor ownership, interoperability with legacy tensors, garbage collection, numerical parity and performance. The CPU kernels remain in TH. See the [closeout](PHASE7.md) for validation scope and benchmark samples.

## Releases

`sol-n-v0.1.0` is the first Sol-N source release on `main`. It includes the
tested header-only bindings, compatibility fixes, build guides and
[Torch-N case study](TORCH-N-BENCHMARKS.md). Git release tags and Xrepo
recipe versions have separate numbering.

## Release qualification

[Windows Actions](https://github.com/WinLua/Sol-N/actions/workflows/windows.yml)
checks Windows x64 and ARM64 with both Lua 5.5.1 and LuaJIT. Each job uses
WinLua's pinned LLVM-MinGW toolchain and runs the 26 XMake checks in either
C++20 or C++23. The C++20 jobs also build and run a separate C++17 consumer
against the installed Sol-N headers. The jobs check the executable
architecture and verify the requested C++ mode.
[First passing Windows matrix](https://github.com/WinLua/Sol-N/actions/runs/52446162542)

[Linux Actions](https://github.com/WinLua/Sol-N/actions/workflows/ubuntu.yml)
runs the same checks and installed-header consumer on Ubuntu 24.04 x64
with Clang 18. Both Lua runtimes build from pinned source and the jobs
verify each ELF executable is x86-64 before running the tests.
[First passing Linux matrix](https://github.com/WinLua/Sol-N/actions/runs/52449552998)

The C++23 expansion passed on both runtimes across all three native
runner configurations.
[Windows C++23 validation](https://github.com/WinLua/Sol-N/actions/runs/52462217807)
· [Linux C++23 validation](https://github.com/WinLua/Sol-N/actions/runs/52462217814)

## Deferred follow-ups

The numbered Sol-N roadmap ends with the Torch-N CPU handoff. The following
items are recorded for later work.

- **Stock Torch7 CPU benchmark.** Run an identified upstream Torch7 release
  on the same host and equivalent workloads alongside Torch-N and PyTorch.
  Match precision, thread count, model inputs, and timing boundaries.
  Record each CPU math backend and check the numerical results. The
  [current study](TORCH-N-BENCHMARKS.md) already covers the early Torch-N
  build that used Torch7's scalar TH kernels.
