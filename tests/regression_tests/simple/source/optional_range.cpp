// C++26 std::optional is a range, but still maps to a value or nil in Lua.
#include <catch2/catch_test_macros.hpp>
#include <sol/sol.hpp>
#include <optional>
#include <vector>

static_assert(!sol::is_container_v<std::optional<int>>);
static_assert(!sol::is_container_v<const std::optional<int>&>);
static_assert(sol::is_container_v<std::vector<int>>);

TEST_CASE("optional values retain value and nil semantics", "[sol2][regression][issue1762]") {
	sol::state lua;
	lua["x"] = std::optional<int>(42);
	REQUIRE(lua["x"].get<std::optional<int>>() == 42);
	lua["x"] = std::optional<int>();
	lua_getglobal(lua.lua_state(), "x");
	REQUIRE(lua_isnil(lua.lua_state(), -1));
	lua_pop(lua.lua_state(), 1);
	REQUIRE_FALSE(lua["x"].get<std::optional<int>>().has_value());
}
