#include <sol/sol.hpp>

#if defined(SOL_N_EXPECT_JIT) && !defined(LUAJIT_VERSION)
#error Expected LuaJIT headers
#elif !defined(SOL_N_EXPECT_JIT) && LUA_VERSION_NUM != 505
#error Expected Lua 5.5 headers
#endif

static_assert(__cplusplus == 201703L, "This consumer should build as C++17");

struct Counter {
    static int destroyed;
    int value = 0;
    int add(int amount) { return value += amount; }
    ~Counter() { ++destroyed; }
};

int Counter::destroyed = 0;

int main() {
    {
        sol::state lua;
        lua.open_libraries(sol::lib::base);
        lua.new_usertype<Counter>("Counter", sol::constructors<Counter()>(), "add", &Counter::add);
        lua.set_function("twice", [](int value) { return value * 2; });
        auto result = lua.safe_script(
            "counter = Counter.new(); return twice(counter:add(21))",
            sol::script_pass_on_error);
        if (!result.valid() || result.get<int>() != 42)
            return 1;
    }
    return Counter::destroyed == 1 ? 0 : 2;
}
