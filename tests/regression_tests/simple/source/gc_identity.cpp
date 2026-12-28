#include <sol/sol.hpp>
#include <catch2/catch_test_macros.hpp>

namespace {
	struct first_callback {};
	struct second_callback {};
	struct same_display_name {
		static const std::string& user_gc_metatable() {
			static const std::string value = "shared callback name";
			return value;
		}
	};
}

// Simulate compilers giving distinct closure types the same display name.
namespace sol {
	template <> struct usertype_traits<first_callback> : same_display_name {};
	template <> struct usertype_traits<second_callback> : same_display_name {};
}

TEST_CASE("default finalizers are shared only within a single type", "[gc][callbacks]") {
	sol::state lua;
	lua_State* L = lua.lua_state();
	sol::stack::push<sol::user<first_callback>>(L, first_callback {});
	sol::stack::push<sol::user<second_callback>>(L, second_callback {});
	sol::stack::push<sol::user<first_callback>>(L, first_callback {});
	for (int index = 1; index <= 3; ++index) {
		REQUIRE(lua_getmetatable(L, index) != 0);
	}
	REQUIRE(lua_rawequal(L, 4, 6) != 0);
	REQUIRE(lua_rawequal(L, 4, 5) == 0);
	lua_settop(L, 0);
	lua.collect_garbage();
}

TEST_CASE("independent captured callbacks release their owners", "[gc][callbacks]") {
	std::weak_ptr<int> first;
	std::weak_ptr<long> second;
	{
		sol::state lua;
		auto a = std::make_shared<int>(17);
		auto b = std::make_shared<long>(25);
		first = a;
		second = b;
		lua.set_function("first", [a] { return *a; });
		lua.set_function("second", [b] { return *b; });
		a.reset();
		b.reset();
		REQUIRE(lua.script("return first() + second()").get<int>() == 42);
	}
	REQUIRE(first.expired());
	REQUIRE(second.expired());
}
