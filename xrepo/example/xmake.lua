set_project("sol-n-consumer")
set_languages("cxx17")
add_repositories("sol-n-local " .. path.absolute("..", os.scriptdir()))
local runtime = os.getenv("SOL_N_LUA") or "lua55"
add_requires("sol-n 0.1.1", {configs = {lua = runtime}})
-- For 'none', the caller supplies its own Lua ABI.
if runtime == "none" then
    add_requires("lua 5.5.1", {alias = "consumer-lua"})
end
target("sol-n-example")
    set_kind("binary")
    add_files("main.cpp")
    add_packages("sol-n")
    if runtime == "none" then
        add_packages("consumer-lua")
    end
target_end()
