set_project("sol-n-phase6")
set_xmakever("3.1.3")
add_rules("mode.release")
set_defaultmode("release")
set_languages("cxx20")
set_policy("build.ccache", false)

option("variant")
    set_default("headers")
    set_values("headers", "pch", "compiled")
option_end()
option("lua_runtime")
    set_default("lua55")
    set_values("lua55", "luajit")
option_end()
option("lua_prefix")
    set_showmenu(true)
option_end()
option("sol_root")
    set_showmenu(true)
option_end()

local variant = get_config("variant") or "headers"
local runtime = get_config("lua_runtime") or "lua55"
local prefix = get_config("lua_prefix")
local root = get_config("sol_root") or path.absolute("../..", os.scriptdir())

local function sol_target()
    add_includedirs(path.join(root, "include"))
    add_sysincludedirs(path.join(prefix, "include"))
    if runtime == "luajit" then
        add_defines("SOL_LUAJIT=1")
    end
    if variant == "compiled" then
        add_defines("SOL_N_SEPARATE_COMPILATION=1")
    end
end

if variant == "compiled" then
    target("sol-n-experimental")
        set_kind("static")
        sol_target()
        add_files(path.join(root, "maintenance/phase6/compiled/sol_n_compiled.cpp"))
    target_end()
end

target("phase6")
    set_kind("binary")
    sol_target()
    add_files("src/*.cpp")
    add_linkdirs(path.join(prefix, "lib"))
    add_links(runtime == "luajit" and "luajit" or "lua")
    if is_plat("linux") then
        add_syslinks("dl", "m")
    end
    if variant == "pch" then
        set_pcxxheader("pch.hpp")
    elseif variant == "compiled" then
        add_deps("sol-n-experimental")
    end
target_end()
