# Sol-N

Sol-N is WinLua’s maintained fork of Sol3, the MIT-licensed C++ bindings for Lua. It keeps the header-only layout, the `<sol/sol.hpp>` entry point and the `sol::` API. The first Sol-N release focuses on Lua 5.5.1 and LuaJIT, with XMake and Xrepo support alongside the existing CMake interface.

[`sol-n-v0.1.0` source](https://github.com/WinLua/Sol-N/tree/sol-n-v0.1.0) · [Roadmap](ROADMAP.md) · [Build instructions](PHASE4.md) · [Xrepo](xrepo/README.md) · [Contributing](maintenance/CONTRIBUTING.md)

## Compatibility

| C++ standard | Status | Lua 5.5.1 | LuaJIT 2.1 |
| --- | --- | ---: | ---: |
| C++17 | Minimum supported standard | 26/26 | 26/26 |
| C++20 | Preferred for new projects | 26/26 | 26/26 |
| C++23 | Qualified on macOS ARM64, Windows x64 and ARM64, and Linux x64 | 26/26 | 26/26 |
| C++26 | Experimental compiler mode | 26/26 | 26/26 |

The 208 XMake checks ran on macOS ARM64 with Apple Clang 21. GCC 16.2 also passed focused C++23 and C++26 checks for the `std::optional` compatibility fix. CMake passed 25 checks on each runtime and its installed package worked in a separate C++20 consumer. [Compiler and runtime matrix](PHASE5.md) · [CMake and XMake results](PHASE4.md)

Native GitHub Actions jobs run 26 checks each in C++20 and C++23 for both Lua runtimes on Windows x64, Windows ARM64, and Ubuntu 24.04 x64. The C++20 jobs also build and run a separate C++17 consumer against the installed headers. [Windows Actions](https://github.com/WinLua/Sol-N/actions/workflows/windows.yml) · [Linux Actions](https://github.com/WinLua/Sol-N/actions/workflows/ubuntu.yml)

## Quick start

Clone the tag, add its `include` directory to your target and link one Lua runtime.

```sh
git clone --branch sol-n-v0.1.0 https://github.com/WinLua/Sol-N.git
```

```cpp
#include <sol/sol.hpp>

int main() {
    sol::state lua;
    lua.open_libraries(sol::lib::base);
    lua.set_function("square", [](int x) { return x * x; });

    auto result = lua.safe_script("return square(6)", sol::script_pass_on_error);
    if (!result.valid()) return 1;
    return result.get<int>() == 36 ? 0 : 1;
}
```

CMake consumers can use `find_package(sol2 CONFIG REQUIRED)` and link `sol2::sol2` alongside Lua. The local Xrepo recipe offers Lua 5.5.1, LuaJIT and application-provided Lua. [CMake and XMake setup](PHASE4.md) · [Xrepo consumer example](xrepo/README.md)

## Performance in Torch-N

Torch-N uses Sol-N for C++20 CPU bindings and keeps tensor data in the existing TH backend. Moving graph values and gradients into native owners reduced conversions through legacy Lua tensors.

| Same-binary Torch-N comparison | Lua 5.5.1 | LuaJIT |
| --- | ---: | ---: |
| CPU time for 100 Adam updates | **14.4% lower** | **16.2% lower** |
| Peak process RSS for the same workload | **23.3% lower** | **16.8% lower** |
| MNIST training CPU time | **7.8% lower** | **8.1% lower** |

These results compare the native ownership route with the legacy-tensor bridge in the same executable, using Float64 and single-threaded Accelerate on an Apple M4 Max. Loss checksums matched. The committed benchmarks also include slower cases on scalar TH. [Torch-N results, measurement details and raw samples](TORCH-N-BENCHMARKS.md)

For a seven-file C++20 binding project, XMake PCH cut a one-file rebuild by **52% with Lua 5.5.1** and **43% with LuaJIT**. The Lua 5.5.1 counter-method microbenchmark measured **17.2 ns** via Sol-N, **28.4 ns** via a checked C wrapper and **52.2 ns** via LuaBridge3. The wrappers perform different checks and dispatch. [Build and callback benchmarks](PHASE7.md)

## Roadmap and releases

The numbered roadmap is complete through the Torch-N CPU handoff. `main` carries the maintained history and release tags. Development branches are optional. The separate-compilation experiment remains available for future work. [Roadmap](ROADMAP.md) · [CPU qualification](PHASE7.md)

## Upstream

Sol-N builds on Sol by Rapptz, ThePhD and contributors under the [MIT license](LICENSE.txt). [Original upstream README](README.upstream.md) · [Upstream repository](https://github.com/ThePhD/sol2)
