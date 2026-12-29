set_project("sol-n-consumer")

option("cppstd")
    set_default("cxx17")
    set_values("cxx17", "cxx20", "cxx23")
    set_showmenu(true)
    set_description("C++ language mode for the Sol-N consumer")
option_end()

add_repositories("sol-n-local " .. path.absolute("..", os.scriptdir()))
local standard = get_config("cppstd") or "cxx17"
local runtime = os.getenv("SOL_N_LUA") or "lua55"
add_requires("sol-n 0.2.0", {configs = {lua = runtime}})
-- For 'none', the caller supplies its own Lua ABI.
if runtime == "none" then
    add_requires("lua 5.5.1", {alias = "consumer-lua"})
end
target("sol-n-example")
    set_kind("binary")
    set_languages(standard)
    add_defines("SOL_N_CXX_STANDARD=" .. standard:sub(4))
    add_files("main.cpp")
    add_packages("sol-n")
    if runtime == "none" then
        add_packages("consumer-lua")
    elseif runtime == "luajit" then
        add_defines("SOL_N_EXPECT_LUAJIT")
    else
        add_defines("SOL_N_EXPECT_LUA55")
    end
target_end()
