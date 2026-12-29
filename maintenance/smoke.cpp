// Build against one Lua implementation at a time. See BASELINE.md.
#include <sol/sol.hpp>
#include <iostream>

#if defined(SOL_N_EXPECT_JIT) && !defined(LUAJIT_VERSION)
#error Expected LuaJIT headers
#elif defined(SOL_N_EXPECT_55) && LUA_VERSION_NUM != 505
#error Expected Lua 5.5 headers
#endif

struct Counter {
    int value = 0;
    int add(int n) { return value += n; }
};

int main() {
    sol::state lua;
    lua.open_libraries(sol::lib::base);
    lua.new_usertype<Counter>("Counter", sol::constructors<Counter()>(), "add", &Counter::add);
    lua.set_function("twice", [](int n) { return n * 2; });
    auto result = lua.safe_script(
        "local c = Counter.new(); assert(c:add(2)==2); return twice(c:add(19))",
        sol::script_pass_on_error);
    if (!result.valid()) {
        sol::error err = result;
        std::cerr << err.what() << '\n';
        return 1;
    }
    if (result.get<int>() != 42) return 2;
    lua.collect_garbage();
#ifdef LUAJIT_VERSION
    std::cout << LUAJIT_VERSION;
#else
    std::cout << LUA_RELEASE;
#endif
    std::cout << " binding smoke passed (cplusplus=" << __cplusplus << ")\n";
}
