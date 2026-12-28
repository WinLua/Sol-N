# Sol-N maintenance and modernization roadmap

Sol-N is WinLua’s continuation of [Sol3](https://github.com/ThePhD/sol2). Preserve the MIT license, authorship, header-only distribution, `<sol/sol.hpp>` and the `sol::` API. Keep existing consumers building from the same source. Measure the cost of any change before requiring it.

## Branches and review policy

Keep `main` and `develop` as clean upstream mirrors. Use `sol-n/develop` for reviewed integration and reserve `sol-n/stable` for tested releases. Keep the original repository as `upstream` and the WinLua fork as `origin`. Fetch submitted work into local review refs. Start each independent fix or feature from the appropriate upstream base, with one regression test and a focused diff. Document dependencies between branches. Preserve original commits and credit, and keep local packaging separate from shareable fixes.

## Phase 1 — Establish the baseline

Create a public GitHub fork, fetch all branches, tags and open PR heads, record revisions, inventory existing overlays and establish repeatable baseline tests on unchanged code. Capture compiler, build mode, timing, memory and size where measurable. Report native execution separately from cross-builds. Document missing environments and existing failures. Record review and release procedures.

Target Lua 5.5.1 first and LuaJIT 2.1 second on macOS ARM64, Windows x64 and ARM64, and Linux x64. Keep Lua 5.4 as a compatibility target and Lua 5.1–5.3 for extended checks. Start on the available Mac with LLVM-MinGW cross-builds. Native Windows and Linux runs require their own hosts or runners.

## Phase 2 — Assess community work

Review the 18 initially open submissions individually, refreshing the list before review. Prioritize correctness (#1723, #1716, #1758, #1722, #1630, #1677), then traits and performance (#1729, #1674, #1625), then build and maintenance (#1755, #1741, #1712, #1705, #1704, #1690, #1676, #1620, #1586). Investigate closed unmerged work, issue patches, active forks and the separate-compilation branch. Record author, SHA, scope, conflicts, evidence, risk and regression test for each recommendation. Distinguish unchanged acceptance, acceptance with corrections, supersession, deferral and rejection.

**Phase 2 review gate (completed).** Publish the foundation, baseline and review findings only. Review the findings before applying patches, submitting upstream, raising the C++ floor or releasing packages.

## Phase 3 — Runtime compatibility

[Integration results and branch map](PHASE3.md). The native Mac suites passed. Native Windows execution and Linux qualification remain open.

Reconcile WinLua’s Lua 5.5 overlay with PR #1723 and issues #1721 and #1747. Check allocator seed behavior, GC, finalizers, ownership, exceptions, numerical conversions, coroutines and LuaJIT. Keep older API paths covered. Retire the WinLua overlay only after a pinned replacement passes equivalent tests.

## Phase 4 — XMake and packaging

[Build instructions and measurements](PHASE4.md). XMake builds the smoke test, regression suite and benchmarks. The [local Xrepo recipe](xrepo/README.md) supports Lua 5.5.1, LuaJIT and application-provided Lua. CMake and direct header use remain supported. Native Windows and Linux verification and public registry submission remain open.

## Phase 5 — Language standards

[Phase 5 results and reproduction](PHASE5.md). Retain C++17 compatibility. Prefer C++20 for new development, test C++23 and probe C++26 features separately. Use feature tests and fallbacks. Prioritize demonstrated compatibility issues such as #1762 before considering concepts, span, source locations, expected, ranges or mdspan. Keep reflection (#1731) experimental. Require API regression tests and compile-cost comparisons for each change.

## Phase 5B — Precompiled headers and include costs

[Measurements and XMake instructions](PHASE5B.md). Keep precompiled headers opt-in. Preserve independent header tests and compare the cost of creating and reusing the header before adopting it in a new target.

## Phase 6 — Compilation and performance

The [Phase 6 experiment](PHASE6.md) compared header-only, PCH and a small static library on both runtimes with seven C++20 translation units. Further work can explore larger extractions and application-scale builds. Evaluate optional static/shared builds and modules against the default headers. Compare clean and incremental builds, peak memory, binary size, calls in both directions, properties, usertype allocation and GC against the baseline, LuaBridge3 and direct Lua C API with matched compiler settings.

## Phase 7 — Torch-N integration

Prototype device discovery and backend selection behind Lua bindings first. Retain the C plugin boundary and TH kernels. Validate ownership, tensor transfer, GC, numerical parity and performance before expanding into tensor and accelerator bindings.

## Provisional release sequence

| Candidate | Exit criterion |
| --- | --- |
| 3.5.1-n.1 | Baseline, review infrastructure and reproducible tests |
| 3.5.1-n.2 | Selected community fixes pass regression tests |
| 3.5.1-n.3 | Lua 5.5.1 and LuaJIT compatibility verified |
| 3.6.0 | Stable XMake distribution with CMake compatibility |
| 3.7.0 | Measured C++20/23 improvements |
| 3.8.0 | Validated build and runtime improvements |
| 4.0.0 | Separately reviewed architectural changes, if needed |

Recheck numbering against upstream before tagging. No release is implied by a planning milestone.
