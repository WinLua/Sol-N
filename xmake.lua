set_project("sol-n")
set_xmakever("3.1.3")
add_rules("mode.debug", "mode.release")
set_defaultmode("release")

option("lua_runtime")
    set_showmenu(true)
    set_default("lua55")
    set_values("lua55", "luajit")
    set_description("Lua ABI for the executables")
option_end()
option("lua_prefix")
    set_showmenu(true)
    set_description("Optional prefix with include/lua.hpp and lib/lua or lib/luajit")
    set_default("")
option_end()
option("lua_link")
    set_showmenu(true)
    set_default("")
    set_description("Override the Lua library name under lua_prefix, e.g. lua55")
option_end()
option("catch_prefix")
    set_showmenu(true)
    set_description("Optional Catch2 v3 prefix with include and lib directories")
    set_default("")
option_end()
option("regression")
    set_default(false)
    set_showmenu(true)
    set_description("Build the default CMake regression matrix natively in XMake")
option_end()
option("benchmarks")
    set_default(false)
    set_showmenu(true)
    set_description("Build the binding microbenchmark")
option_end()
option("pch")
    set_default(false)
    set_showmenu(true)
    set_description("Use a precompiled header for sol-smoke only")
option_end()
option("cppstd")
    set_default("cxx17")
    set_values("cxx17", "cxx20", "cxx23", "cxx26")
    set_showmenu(true)
    set_description("Language mode for Sol-N executables")
option_end()

local vm = get_config("lua_runtime") or "lua55"
local prefix = get_config("lua_prefix") or ""
local catch = get_config("catch_prefix") or ""
local lua = vm == "luajit" and "luajit" or "lua"
if prefix == "" then
    if vm == "luajit" and is_plat("macosx") and is_arch("arm64") then
        add_repositories("sol-n-local " .. path.absolute("xrepo", os.scriptdir()))
        lua = "sol-n-luajit"
        add_requires("sol-n-luajit 2.1.20260109", {system = false})
    else
        add_requires(vm == "luajit" and "luajit 2.1.0-beta4.20260109" or "lua 5.5.1", {system = false})
    end
end
if has_config("regression") and catch == "" then
    add_requires("catch2 3.16.1", {system = false})
end

target("sol-n")
    set_kind("headeronly")
    add_headerfiles("include/(sol/**)")
    add_includedirs("include", {public = true})
    add_installfiles("LICENSE.txt", {prefixdir = "licenses/sol-n"})
target_end()

local function executable(name)
    target(name)
    set_kind("binary")
    set_languages(get_config("cppstd") or "cxx17")
    add_deps("sol-n")
    -- A WinLua SDK prefix can also contain an older copy of sol/.
    if prefix == "" then
        add_packages(lua)
    else
        add_sysincludedirs(path.join(prefix, "include"))
        add_linkdirs(path.join(prefix, "lib"))
        local link = get_config("lua_link") or ""
        add_links(link ~= "" and link or lua)
        if is_plat("linux") then add_syslinks("dl", "m") end
    end
    if vm == "luajit" then add_defines("SOL_LUAJIT=1") end
end

executable("sol-smoke")
    add_files("maintenance/smoke.cpp")
    if has_config("pch") then
        set_pcxxheader("maintenance/pch.hpp")
    end
    add_defines(vm == "luajit" and "SOL_N_EXPECT_JIT" or "SOL_N_EXPECT_55")
    add_tests("binding")
target_end()

if has_config("benchmarks") then
    executable("sol-bench")
        add_files("maintenance/benchmark.cpp")
    target_end()
end

if has_config("regression") then
    local function suite(name, dir, define, inclusion)
        executable("sol2.tests." .. name)
            add_files("tests/" .. dir .. "/source/**.cpp")
            add_defines("SOL_PRINT_ERRORS=1", "_CRT_SECURE_NO_WARNINGS", "_CRT_SECURE_NO_DEPRECATE")
            if not inclusion then
                -- sol2_create_basic_test enables safety for both named variants.
                add_defines("SOL_ALL_SAFETIES_ON=1")
                on_load(function (target)
                    target:add("defines", "SOL_TESTS_SIZEOF_VOID_P=" .. (target:is_arch("x86", "i386", "arm", "armv7") and 4 or 8))
                end)
            end
            if define then add_defines(define .. "=1") end
            if catch == "" then
                add_packages("catch2", {components = {"lib"}})
            else
                add_includedirs(path.join(catch, "include"))
                add_linkdirs(path.join(catch, "lib"))
                add_links("Catch2")
            end
            if is_plat("linux") then add_syslinks("pthread") end
            add_tests("regression")
        target_end()
    end
    for _,flag in ipairs({"SOL_ALL_SAFETIES_ON", "SOL_USE_INTEROP", "SOL_STRINGS_ARE_NUMBERS"}) do
        suite("inclusion." .. flag, "inclusion", flag, true)
    end
    suite("enum", "enum")
    suite("environment", "environment")
    for _,spec in ipairs({
        {"container_exhaustive"}, {"coroutines", "coroutines", "SOL_GET_FUNCTION_POINTER_UNSAFE"},
        {"exceptions"}, {"lua_lifetime"}, {"numerics"},
        {"config_function_pointers", "config_tests/function_pointers", "SOL_GET_FUNCTION_POINTER_UNSAFE"},
        {"config.integer_value_fits", "config_tests/integer_value_fits", "SOL_ALL_INTEGER_VALUES_FIT"},
        {"regression_1011", "regression_tests/1011"}, {"regression_1716", "regression_tests/1716"},
        {"regression.simple", "regression_tests/simple"}
    }) do
        for _,suffix in ipairs({"", ".SOL_ALL_SAFETIES_ON"}) do
            suite(spec[1] .. suffix, spec[2] or spec[1], spec[3])
        end
    end
end
