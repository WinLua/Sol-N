# Sol-N Xrepo package

This directory is a local Xrepo repository. The `sol-n` package installs the
MIT-licensed headers and a copy of the license. Version `0.1.1` identifies the
recipe's pinned source snapshot, commit
`d551304b54b0c4a356eb65b85336122e9a079bb9`, the Phase 5B snapshot pinned by
Torch-N. Recipe version `0.1.0` remains available for `db3ca4f1`. These versions
identify package snapshots.
The archive is checked against the SHA-256 in the recipe.

## Install

From a Sol-N checkout, register the repository once with an absolute path.

```sh
xmake repo --add --global sol-n-local /absolute/path/to/Sol-N/xrepo
xrepo install -y 'sol-n 0.1.1'
xrepo install -y -f 'lua=luajit' 'sol-n 0.1.1'
xrepo install -y -f 'lua=none' 'sol-n 0.1.1'
```

If `xrepo` is not on PATH, use `xmake lua private.xrepo` in its place.
The default `lua=lua55` requests Lua 5.5.1. `luajit` requests the pinned
LuaJIT package. On native Apple Silicon the local `sol-n-luajit` recipe builds
the static library with the upstream Makefile. See the [regression results](../PHASE4.md). `none` installs only the headers, allowing the application to
provide its own Lua headers and library. Use a single Lua ABI throughout an
application. Remove the registration with `xmake repo --remove --global sol-n-local`.

## Consume

After registering the repository, add the following to a consumer's `xmake.lua`.

```lua
add_requires("sol-n 0.1.1", {configs = {lua = "lua55"}})
target("my-app")
    set_kind("binary")
    set_languages("cxx17")
    add_files("main.cpp")
    add_packages("sol-n")
```

Include `<sol/sol.hpp>` and link through `add_packages`. For `lua=none`, also
add the application's own Lua dependency, include directories and library.
The example shows a separately supplied `lua 5.5.1` dependency in that mode.

## Verify the example

The example registers the local repository itself, so no global registration is
needed. From `Sol-N/xrepo/example` run

```sh
xmake f -P . -y
xmake build -P .
xmake run -P . sol-n-example
```

The program prints `Sol-N consumer PASS`. To select another runtime, set
`SOL_N_LUA` to `luajit` or `none` before configuring and building. For example

```sh
SOL_N_LUA=luajit xmake f -P . -c -y
SOL_N_LUA=luajit xmake build -P .
SOL_N_LUA=luajit xmake run -P . sol-n-example
```

Repeat with `SOL_N_LUA=none` to verify the header-only package with a
consumer-supplied Lua. Set the variable consistently on each command.

The recipe and example were exercised on macOS arm64 with Xmake 3.1.3,
including package installation and a compiled, running consumer for all three
configurations. Other platforms require their own validation.
