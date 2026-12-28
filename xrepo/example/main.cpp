#include <sol/sol.hpp>
#include <iostream>

int main() {
    sol::state lua;
    lua.open_libraries(sol::lib::base);
    lua.set_function("twice", [](int n) { return n * 2; });
    auto result = lua.safe_script("local a=twice(21); assert(a>41 and a==42); return a", sol::script_pass_on_error);
    if (!result.valid() || result.get<int>() != 42) return 1;
    std::cout << "Sol-N consumer PASS\n";
}
