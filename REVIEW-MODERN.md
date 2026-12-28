# Review of type traits, conversions and separate compilation

These assessments compare each submitted head with `upstream/develop`. They are static code reviews. No patch was integrated or benchmarked for these entries.

## [#1729 Simplify type traits](https://github.com/ThePhD/sol2/pull/1729)

Author ZXShady. Head `9814d0ca89def618a48bc625a53750a1e687a768`.

**Defer pending regression tests.** The patch replaces recursive traits with variable templates and constexpr loops across core binding headers. It changes the behavior of limited counts at a zero limit and eagerly instantiates predicates across the pack. The latter can break predicates that rely on short-circuiting. It also changes `index_in_pack`'s missing-value representation from `SIZE_MAX` to signed `-1`. Check consumers and user specializations before adopting.

Compare old and new static assertions for empty packs, zero and one limits, missing types, duplicate types and predicates defined only for selected types. Compile representative bindings on GCC, Clang and MSVC and measure clean build time and peak compiler memory.

## [#1674 Faster track for lightuserdata_value](https://github.com/ThePhD/sol2/pull/1674)

Author Perl99. Head `9c588fbd90d931bfc3768d84c0bc13965817a8c2`.

**Consider with corrections after testing.** The patch removes the Lua type argument from `qualified_checker` and routes `user<T>` through an as-value checker. It changes checker dispatch beyond light userdata. Existing specializations and external extensions may depend on the old template signature. No performance gain has been measured.

Compile custom checker specializations and test full userdata, light userdata, wrong Lua types, const references and `user<T>` with stack balance checks. Compare call overhead with the baseline before claiming a speedup.

## [#1625 Support for std::string_view in proxy_base](https://github.com/ThePhD/sol2/pull/1625)

Author misyltoad. Head `d1d30416993f605004e31fc615cb02368c357161`.

**Consider after lifetime and overload tests.** The patch adds an implicit conversion to `std::string_view` for proxies. The view borrows Lua-managed storage and can become invalid after the underlying string is collected. The extra conversion may affect overload resolution.

Test direct conversion and explicit get on table and global proxies, overloads accepting strings and views, embedded NULs, and GC with the string rooted. Document the lifetime requirement and check behavior after releasing the root without dereferencing a dangling view.

## [Separate compilation branch](https://github.com/ThePhD/sol2/tree/feature/non-header-only)

Author ThePhD. Head `edf525d5b5a4b3801f07fc37bd5924fad5581b18`. The branch has one unique commit and is 63 commits behind the reviewed development base.

**Keep experimental.** The branch starts moving pairs helpers into source files. The new implementation contains incomplete functions and references to names such as `m_L` and `source_` that require repair. A separate library also introduces linkage and ABI obligations.

First build a minimal separate-compilation target against the current headers. Test linking from multiple translation units and shared-library use on Windows and Linux. Compare compilation time, memory and runtime against header-only builds before expanding the scope.
