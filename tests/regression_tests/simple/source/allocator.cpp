#include <sol/sol.hpp>
#include <catch2/catch_test_macros.hpp>
#include <cstdlib>

namespace {
	void* counting_alloc(void* ud, void* ptr, std::size_t, std::size_t size) {
		auto& live = *static_cast<std::size_t*>(ud);
		if (size == 0) {
			if (ptr != nullptr)
				--live;
			std::free(ptr);
			return nullptr;
		}
		const bool fresh = ptr == nullptr;
		void* result = std::realloc(ptr, size);
		if (result != nullptr && fresh)
			++live;
		return result;
	}
}

TEST_CASE("state preserves the custom allocator and frees its storage", "[state][allocator]") {
	std::size_t live = 0;
	{
		sol::state lua(sol::default_at_panic, counting_alloc, &live);
		void* context = nullptr;
		REQUIRE(lua_getallocf(lua.lua_state(), &context) == counting_alloc);
		REQUIRE(context == &live);
		REQUIRE(live > 0);
		lua.script("answer = 6 * 7");
		REQUIRE(lua.get<int>("answer") == 42);
	}
	REQUIRE(live == 0);
}
