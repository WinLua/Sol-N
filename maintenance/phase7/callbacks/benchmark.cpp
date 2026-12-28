// Binding microbenchmark. Build against one Lua ABI at a time.
#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <new>
#include <stdexcept>
#include <string>
#include <vector>

extern "C" {
#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
#if LUA_VERSION_NUM == 501 && __has_include(<luajit.h>)
#include <luajit.h>
#endif
}

#ifdef LUAJIT_VERSION
#define SOL_LUAJIT 1
#endif
// Compile this source twice. The bridge-only translation unit avoids LuaJIT
// compatibility macro collisions between Sol-N and LuaBridge3.
#if defined(BRIDGE_ONLY)
#include <LuaBridge/LuaBridge.h>

namespace {
struct Counter {
	lua_Integer value = 0;
	lua_Integer step() { return ++value; }
};
}

void register_bridge(lua_State* L) {
	luabridge::getGlobalNamespace(L)
	    .beginClass<Counter>("Counter")
	        .addFunction("step", &Counter::step)
	    .endClass()
	    .addFunction("double_value", +[](lua_Integer value) -> lua_Integer { return value * 2; })
	    .addFunction("make_counter", +[]() -> Counter { return Counter {}; });
}
#else
#include <sol/sol.hpp>

void register_bridge(lua_State* L);

namespace {
struct Counter {
	lua_Integer value = 0;
	lua_Integer step() { return ++value; }
};

int raw_double(lua_State* L) {
	auto value = luaL_checkinteger(L, 1);
	lua_pushinteger(L, value * 2);
	return 1;
}

int raw_counter(lua_State* L) {
	auto* value = static_cast<Counter*>(lua_newuserdata(L, sizeof(Counter)));
	new (value) Counter {};
	luaL_getmetatable(L, "bench.Counter");
	lua_setmetatable(L, -2);
	return 1;
}

int raw_step(lua_State* L) {
	auto* value = static_cast<Counter*>(luaL_checkudata(L, 1, "bench.Counter"));
	lua_pushinteger(L, value->step());
	return 1;
}

void register_raw(lua_State* L) {
	lua_pushcfunction(L, raw_double);
	lua_setglobal(L, "double_value");
	lua_pushcfunction(L, raw_counter);
	lua_setglobal(L, "make_counter");
	luaL_newmetatable(L, "bench.Counter");
	lua_newtable(L);
	lua_pushcfunction(L, raw_step);
	lua_setfield(L, -2, "step");
	lua_setfield(L, -2, "__index");
	lua_pop(L, 1);
}

void register_sol(lua_State* L) {
	sol::state_view lua(L);
	lua.set_function("double_value", [](lua_Integer value) { return value * 2; });
	lua.new_usertype<Counter>("Counter", sol::constructors<Counter()>(), "step", &Counter::step);
	lua.set_function("make_counter", [] { return Counter {}; });
}

void check(lua_State* L, int status) {
	if (status != 0) {
		std::string message = lua_tostring(L, -1) ? lua_tostring(L, -1) : "Lua error";
		lua_pop(L, 1);
		throw std::runtime_error(message);
	}
}

int compile(lua_State* L, const char* source) {
	check(L, luaL_loadstring(L, source));
	return luaL_ref(L, LUA_REGISTRYINDEX);
}

double sample(lua_State* L, int ref, int n, lua_Integer expected) {
	lua_rawgeti(L, LUA_REGISTRYINDEX, ref);
	lua_pushinteger(L, n);
	auto start = std::chrono::steady_clock::now();
	int status = lua_pcall(L, 1, 1, 0);
	auto end = std::chrono::steady_clock::now();
	check(L, status);
	if (lua_tointeger(L, -1) != expected) {
		lua_pop(L, 1);
		throw std::runtime_error("unexpected checksum");
	}
	lua_pop(L, 1);
	return std::chrono::duration<double, std::nano>(end - start).count() / n;
}
} // namespace

int main(int argc, char** argv) {
	try {
		int n = argc > 1 ? std::stoi(argv[1]) : 200000;
		if (n < 1000 || n > 1000000)
			throw std::runtime_error("iterations must be between 1000 and 1000000");
		std::string mode = argc > 2 ? argv[2] : "off";
		if (mode != "off" && mode != "on")
			throw std::runtime_error("JIT mode must be on or off");
#ifdef LUAJIT_VERSION
		std::cout << LUAJIT_VERSION << " JIT requested " << mode << '\n';
#else
		std::cout << LUA_VERSION << " (interpreter)\n";
#endif
		lua_State* states[] = {luaL_newstate(), luaL_newstate(), luaL_newstate()};
		if (!states[0] || !states[1] || !states[2])
			throw std::runtime_error("cannot create Lua state");
#ifdef LUAJIT_VERSION
		for (auto* L : states) {
			if (!luaJIT_setmode(L, 0, LUAJIT_MODE_ENGINE | (mode == "on" ? LUAJIT_MODE_ON : LUAJIT_MODE_OFF)))
				throw std::runtime_error("cannot set JIT mode");
		}
#endif
		for (auto* state : states) luaL_openlibs(state);
		register_raw(states[0]);
		register_sol(states[1]);
		register_bridge(states[2]);
		const char* scripts[] = {
			"local n=...; local sum=0; for i=1,n do sum=sum+double_value(i) end; return sum",
			"local n=...; local c=make_counter(); local sum=0; for i=1,n do sum=sum+c:step() end; return sum"
		};
		for (int kind = 0; kind < 2; ++kind) {
			int refs[] = {compile(states[0], scripts[kind]), compile(states[1], scripts[kind]), compile(states[2], scripts[kind])};
			lua_Integer expected = static_cast<lua_Integer>(n) * (n + 1) / 2;
			if (kind == 0) expected *= 2;
			std::vector<double> times[3];
			// Rotate order to reduce systematic drift. Discard two warmups.
			for (int round = -2; round < 9; ++round) {
				for (int offset = 0; offset < 3; ++offset) {
					int which = (round + 2 + offset) % 3;
					double ns = sample(states[which], refs[which], n, expected);
					if (round >= 0) times[which].push_back(ns);
				}
			}
			for (int which = 0; which < 3; ++which) {
				std::sort(times[which].begin(), times[which].end());
				std::cout << (kind == 0 ? "double" : "counter.step") << " "
				          << (which == 0 ? "C API" : which == 1 ? "Sol-N" : "LuaBridge3") << " "
				          << std::fixed << std::setprecision(2) << times[which][4] << " ns/call\n";
				luaL_unref(states[which], LUA_REGISTRYINDEX, refs[which]);
			}
		}
		for (auto* L : states) lua_close(L);
	} catch (const std::exception& e) {
		std::cerr << e.what() << '\n';
		return 1;
	}
}

#endif // BRIDGE_ONLY
