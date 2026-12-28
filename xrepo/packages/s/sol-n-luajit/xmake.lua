-- Native Apple Silicon only. Use LuaJIT's own DynASM configuration.
package("sol-n-luajit")
    set_homepage("https://luajit.org")
    set_description("LuaJIT for native macOS ARM64 Sol-N builds")
    set_license("MIT")
    set_urls("https://github.com/LuaJIT/LuaJIT.git")
    add_versions("2.1.20260109", "707c12bf00dafdfd3899b1a6c36435dbbf6c7022")
    add_links("luajit")
    on_install("macosx|arm64", function (package)
        assert(os.host() == "macosx" and os.arch() == "arm64", "Requires native Apple Silicon")
        local deployment = os.getenv("MACOSX_DEPLOYMENT_TARGET") or "11.0"
        os.vrunv("make", {"-j4", "BUILDMODE=static", "MACOSX_DEPLOYMENT_TARGET=" .. deployment})
        os.cp("src/libluajit.a", package:installdir("lib"))
        for _, header in ipairs({"lua.h", "lualib.h", "lauxlib.h", "luaconf.h", "lua.hpp", "luajit.h"}) do
            os.cp("src/" .. header, package:installdir("include"))
        end
        os.cp("COPYRIGHT", package:installdir("licenses"))
        os.vrunv("./src/luajit", {"-e", "local a=1; assert(a<2 and a+1==2)"})
    end)
package_end()
