# Explicit opt-in for testing against an existing LuaJIT build. Use only with
# -DCMAKE_FIND_PACKAGE_PREFER_CONFIG=ON and -DLuaBuild_DIR=.../maintenance/luajit.
if(NOT SOL2_LUA_VERSION STREQUAL "luajit")
    message(FATAL_ERROR "Use this adapter only with -DSOL2_LUA_VERSION=luajit")
endif()
foreach(input luajit.h lua.hpp libluajit.a)
    if(NOT EXISTS "${SOL_N_JIT}/${input}")
        message(FATAL_ERROR "Set SOL_N_JIT to a built LuaJIT src directory containing ${input}")
    endif()
endforeach()
add_library(Lua::Lua STATIC IMPORTED GLOBAL)
set_target_properties(Lua::Lua PROPERTIES
    IMPORTED_LOCATION "${SOL_N_JIT}/libluajit.a"
    INTERFACE_INCLUDE_DIRECTORIES "${SOL_N_JIT}")
set(LUA_LIBRARIES Lua::Lua)
set(LUA_INCLUDE_DIRS "${SOL_N_JIT}")
set(LUA_VERSION_STRING "2.1")
set(LUABUILD_FOUND TRUE)
