# Community review at c1f95a77

The [upstream](https://github.com/ThePhD/sol2) main and develop branches were identical at review. The snapshot includes three upstream branches, 97 local tags and 180 fetched PR heads. All 18 open submissions targeted develop. Each reviewed head matched the live API SHA. Review refs stay local. This records the pre-integration assessment. See [Phase 3](PHASE3.md) for the branches subsequently integrated.

| Review | Scope |
| --- | --- |
| [Runtime and correctness](REVIEW-RUNTIME.md) | 6 PRs covering Lua 5.5, ownership, registry references, callbacks, assignment and compatibility |
| [Modernization](REVIEW-MODERN.md) | 3 PRs covering traits, userdata and string views, plus the experimental compilation branch |
| [Build and maintenance](REVIEW-BUILD.md) | 9 PRs covering CMake, containers, encoding and documentation |
| [Baseline](BASELINE.md) | Unmodified tests and isolated comparison with #1723 |

## Recommended order

1. Use #1723 as the starting point for Lua 5.5. Separate header compatibility from CMake and CI. Compare its zero default seed against the existing WinLua overlay's generated seed for custom allocators. Verify default and custom allocation on both runtimes. Pay particular attention to [#1747](https://github.com/ThePhD/sol2/issues/1747).
2. Review #1716 and #1758 separately with their lifetime tests. Triage [#1743](https://github.com/ThePhD/sol2/issues/1743), a report of lambda type-name collisions during teardown on this exact base, before a release. The report has not been independently reproduced here.
3. Evaluate #1704 and #1705 together for system Lua. Keep automatic Lua version selection explicit. Isolate the sentinel fix in #1690 from the extra null-key change in #1676.
4. Resolve correctness issues before performance rewrites. Track [#1762](https://github.com/ThePhD/sol2/issues/1762) with a compiler and standard-library matrix for optional and container detection.

## Integration checks

Git merge-tree against the unchanged base reported 15 clean textual merges and three conflicts. #1630 and #1586 are superseded. Rework #1620 directly against the current README. A clean textual merge makes no guarantee about behavior or interactions.

Ancestry checks confirmed that #1677 already contains the reviewed heads of #1716, #1758, #1729 and #1674. Its 19 commits also include follow-up fixes. Avoid merging it wholesale or double-counting those changes. Compare remaining commits after the smaller topics are resolved.

## Other sources

The closed-PR query returned 37 closed, unmerged submissions. A reverse-application check against the baseline matched [#1654](https://github.com/ThePhD/sol2/pull/1654), [#1621](https://github.com/ThePhD/sol2/pull/1621) and [#1454](https://github.com/ThePhD/sol2/pull/1454). Their diffs appear present even though GitHub records the PRs as unmerged. A failed reverse check alone cannot establish that work is missing. [#1689](https://github.com/ThePhD/sol2/pull/1689) still differs from the generator's pipe handling. Check the closure discussion before reviving it.

A targeted search of open issue bodies for patch markers and commit links yielded eight leads. [#1724](https://github.com/ThePhD/sol2/issues/1724) includes a reproduction diff for container exception handling. Treat it as test material. [#1727](https://github.com/ThePhD/sol2/issues/1727) uses MoonJIT, so first check whether LuaJIT reproduces the optional-table behavior. This search did not enumerate all attachments or comments.

The fork inventory identified 68 other repositories with push activity after 2025-03-08. Push dates alone do not prove divergence. Three comparisons against develop showed the following leads, all zero commits behind at review.

| Fork and branch | Ahead | Relevant work |
| --- | ---: | --- |
| [reworks-org](https://github.com/reworks-org/sol2/tree/ae3561e4cf) develop | 16 | Already combines Lua 5.5 and Visual Studio encoding changes. Compare its testing before integration. |
| [Nerixyz](https://github.com/Nerixyz/sol2/tree/4c8272cf1b) solpp | 30 | Luau compatibility and MSVC exception flags. Check compiler fixes independently of runtime extensions. |
| [NougatBitz](https://github.com/NougatBitz/sol2/tree/d114b27bd2) develop | 14 | Luau, environment inspection and build definitions. Review shared changes for overlap. |

These are selected comparisons of commit histories. No fork code was imported. For the next review, follow the [workflow](maintenance/CONTRIBUTING.md) and refresh all moving references.
