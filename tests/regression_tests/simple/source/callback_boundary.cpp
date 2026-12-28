#include <sol/sol.hpp>
#include <catch2/catch_test_macros.hpp>
#include <stdexcept>

TEST_CASE("checked callbacks reject mismatched arguments before invocation", "[callbacks][checks]") {
	sol::state lua;
	int calls = 0;
	lua.set_function("checked", [&calls](bool flag) {
		++calls;
		return flag;
	});
	auto rejected = lua.safe_script("checked(1)", sol::script_pass_on_error);
	REQUIRE_FALSE(rejected.valid());
	REQUIRE(calls == 0);
	auto valid = lua.safe_script("return checked(true)", sol::script_pass_on_error);
	REQUIRE(valid.valid());
	REQUIRE(valid.get<bool>());
	REQUIRE(calls == 1);
}

#if SOL_IS_ON(SOL_EXCEPTIONS) && SOL_IS_OFF(SOL_PROPAGATE_EXCEPTIONS)
TEST_CASE("protected calls retain exception messages and leave the VM usable", "[callbacks][exceptions]") {
	sol::state lua;
	lua.set_function("throws", [] { throw std::runtime_error("callback diagnostic"); });
	{
		auto result = lua.safe_script("throws()", sol::script_pass_on_error);
		REQUIRE_FALSE(result.valid());
		sol::error err = result;
		REQUIRE(std::string(err.what()).find("callback diagnostic") != std::string::npos);
	}
	REQUIRE(lua_gettop(lua.lua_state()) == 0);
	REQUIRE(lua.script("return 42").get<int>() == 42);
}
#endif
