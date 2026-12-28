package("sol-n")
    set_kind("library", {headeronly = true})
    set_homepage("https://github.com/WinLua/Sol-N")
    set_description("C++ bindings for Lua, maintained by WinLua")
    set_license("MIT")
    add_urls("https://github.com/WinLua/Sol-N/archive/db3ca4f164ff21f7ea5b95c1a462973e1f47df22.tar.gz")
    add_versions("0.1.0", "258ff1aca105a65c12596d6a4f6d77642020da7cb4ed319eef737c123b672803")
    add_configs("lua", {description = "Lua runtime dependency", default = "lua55", type = "string", values = {"lua55", "luajit", "none"}})
    add_includedirs("include")
    on_load(function (package)
        local runtime = package:config("lua")
        if runtime == "lua55" then
            package:add("deps", "lua 5.5.1")
        elseif runtime == "luajit" then
            if package:is_plat("macosx") and package:is_arch("arm64") then
                package:add("deps", "sol-n-luajit 2.1.20260109")
            else
                package:add("deps", "luajit 2.1.0-beta4.20260109")
            end
        end
    end)
    on_install(function (package)
        os.cp("include/sol", package:installdir("include"))
        os.cp("LICENSE.txt", package:installdir("licenses"))
    end)
    on_test(function (package)
        if package:config("lua") ~= "none" then
            assert(package:check_cxxsnippets({test = [[
                #include <sol/sol.hpp>
                void test() {
                    sol::state lua;
                    lua.open_libraries(sol::lib::base);
                    lua.script("assert(6 * 7 == 42)");
                }
            ]]}, {configs = {languages = "c++17"}}))
        end
    end)
package_end()
