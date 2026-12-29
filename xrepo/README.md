# Sol-N Xrepo package

This directory is a local Xrepo repository. The `sol-n` package installs the
MIT-licensed headers and a copy of the license. Version `0.2.0` downloads the
`sol-n-v0.2.0` source archive and verifies its SHA-256. The earlier package
versions remain available at their original commits (`0.1.1` at `d551304b`
and `0.1.0` at `db3ca4f1`).

## Install

From a Sol-N `main` checkout, register the repository once with an absolute path.

```sh
xmake repo --add --global sol-n-local /absolute/path/to/Sol-N/xrepo
xrepo install -y 'sol-n 0.2.0'
xrepo install -y -f "lua='luajit'" 'sol-n 0.2.0'
xrepo install -y -f "lua='none'" 'sol-n 0.2.0'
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
add_requires("sol-n 0.2.0", {configs = {lua = "lua55"}})
target("my-app")
    set_kind("binary")
    set_languages("cxx20")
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
xmake f -P . -y --cppstd=cxx20
xmake build -P .
xmake run -P . sol-n-example
```

The example prints `Sol-N consumer PASS` with the C++ standard it used. Set
`--cppstd=cxx23` to check C++23. C++17 remains the default when no
`--cppstd` is given. To select another runtime, set
`SOL_N_LUA` to `luajit` or `none` before configuring and building. For example

```sh
SOL_N_LUA=luajit xmake f -P . -c -y --cppstd=cxx23
SOL_N_LUA=luajit xmake build -P .
SOL_N_LUA=luajit xmake run -P . sol-n-example
```

Repeat with `SOL_N_LUA=none` to verify the header-only package with a
consumer-supplied Lua. Set the variable consistently on each command.

On macOS ARM64 with Xmake 3.1.3, all three Xrepo install commands passed and
the C++17 example built and ran with each configuration. The
[Xrepo consumer workflow](https://github.com/WinLua/Sol-N/actions/workflows/xrepo.yml)
installs the tagged package and runs the example with Lua 5.5.1 and LuaJIT on
Windows x64, Windows ARM64, and Linux x64. It checks C++20 and C++23 and keeps
C++17 in the matrix for compatibility.
