# Contributing to Sol-N

Read the original [contribution guide](../CONTRIBUTING.md) and [MIT license](../LICENSE.txt). Use `origin` for WinLua/Sol-N and `upstream` for ThePhD/sol2. Use `main` for reviewed Sol-N changes and releases. Development branches are optional.

## Review an existing change

From a clean fork clone with the upstream remote configured, replace 1723 with the requested number.

```sh
git fetch upstream --tags
git fetch upstream refs/pull/1723/head:refs/review/pr/1723
git rev-parse refs/review/pr/1723
git diff upstream/develop...refs/review/pr/1723
git merge-tree --write-tree upstream/develop refs/review/pr/1723
```

Compare the head SHA with the review record. A changed SHA needs another review. The merge simulation leaves the worktree untouched. Review external code before executing it. Use a separate checkout or extracted headers and avoid exposing credentials to test builds.

## Prepare a focused change

1. Reproduce on the exact upstream base and record compiler, runtime and expected behavior. Check related PRs and prior fixes.
2. Start a topic branch from `upstream/develop` for each independent upstream fix. Keep fork-only work separate. State dependencies explicitly. Preserve authorship, license notices and original PR links when carrying community commits. Keep corrections in separate commits.
3. Add the smallest regression test. Run the [baseline](../BASELINE.md) plus relevant runtime and platform checks. Distinguish execution from cross-linking. Format changed code with upstream's style and check the diff for unrelated churn.
4. Record the review decision, source SHA and evidence. Integrate reviewed topics individually into `main`. Coordinate with the original author before offering an upstream PR, especially when one already exists.
5. Before a release, verify a clean build, supported runtime matrix, consumer compatibility, licensing and release notes. Tag the tested commit on `main` with an annotated `sol-n-v<major>.<minor>.<patch>` tag after release approval. Recheck upstream before carrying local fixes forward.
