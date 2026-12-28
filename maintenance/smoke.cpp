// Build against one Lua implementation at a time. See BASELINE.md.
#include <sol/sol.hpp>
#include <iostream>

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
    std::cout << LUA_VERSION << " binding smoke passed\n";
}
