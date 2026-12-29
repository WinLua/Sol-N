#include <sol/sol.hpp>
#include <iostream>
#include <string>

#ifdef _MSVC_LANG
constexpr long cpp_version = _MSVC_LANG;
#else
constexpr long cpp_version = __cplusplus;
#endif

// C++23 preview modes may report a provisional value.
#if SOL_N_CXX_STANDARD == 23
static_assert(cpp_version > 202002L, "Expected C++23 mode");
#elif SOL_N_CXX_STANDARD == 20
static_assert(cpp_version == 202002L, "Expected C++20 mode");
#else
static_assert(cpp_version == 201703L, "Expected C++17 mode");
#endif

#if defined(SOL_N_EXPECT_LUAJIT)
static_assert(LUAJIT_VERSION_NUM >= 20100, "Expected LuaJIT 2.1");
#elif defined(SOL_N_EXPECT_LUA55)
static_assert(LUA_VERSION_RELEASE_NUM == 50501, "Expected Lua 5.5.1");
#endif

int main() {
    sol::state lua;
    lua.open_libraries(sol::lib::base);
#if defined(SOL_N_EXPECT_LUAJIT)
    lua.open_libraries(sol::lib::jit);
    if (lua["jit"]["version"].get<std::string>() != LUAJIT_VERSION) return 1;
#elif defined(SOL_N_EXPECT_LUA55)
    if (lua["_VERSION"].get<std::string>() != LUA_VERSION) return 1;
#endif
    lua.set_function("twice", [](int n) { return n * 2; });
    auto result = lua.safe_script("local a=twice(21); assert(a>41 and a==42); return a", sol::script_pass_on_error);
    if (!result.valid() || result.get<int>() != 42) return 1;
    std::cout << "Sol-N consumer PASS (C++" << SOL_N_CXX_STANDARD << ")\n";
}
