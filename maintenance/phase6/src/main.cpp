#include <sol/sol.hpp>
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdio>
#include <stdexcept>

namespace bench {
void register_device(sol::table&);
void register_storage(sol::table&);
void register_tensor(sol::table&);
void register_ops(sol::table&);
void register_session(sol::table&);
void register_callbacks(sol::table&);
}

int main() {
    sol::state lua;
    lua.open_libraries(sol::lib::base);
    auto module = lua.create_named_table("bench");
    bench::register_device(module);
    bench::register_storage(module);
    bench::register_tensor(module);
    bench::register_ops(module);
    bench::register_session(module);
    bench::register_callbacks(module);

    auto setup = lua.safe_script(R"(
        local storage = bench.Storage.new(8)
        local a = bench.Tensor.new(storage)
        storage:set(0, 3)
        a:set(1, 5)
        assert(a:size() == 8 and a:sum() == 8)
        storage = nil
        collectgarbage("collect")
        assert(a:storage():get(1) == 5)
        local session = bench.Session.new()
        assert(session:device():label() == "cpu:0")
        assert(session:step() == 1 and session:steps() == 1)
        assert(not pcall(function() a:get(9) end))
        assert(not pcall(function() bench.add(a, bench.Tensor.new(4)) end))
        local function offset(x) return x + 1 end
        assert(not pcall(function()
            bench.run_callback(function() error("callback failed") end, 1)
        end))
        function run(count)
            local checksum = 0
            for i = 1, count do
                local b = bench.scale(a, 2)
                local c = bench.add(a, b)
                checksum = checksum + c:sum() + bench.dot(a, b)
                         + bench.run_callback(offset, c:get(1))
            end
            return checksum
        end
    )", sol::script_pass_on_error);
    if (!setup.valid()) {
        sol::error error = setup;
        std::fprintf(stderr, "%s\n", error.what());
        return 1;
    }

    sol::protected_function run = lua["run"];
    constexpr int iterations = 20'000;
    std::array<double, 7> samples{};
    for (int sample = -2; sample < static_cast<int>(samples.size()); ++sample) {
        lua.collect_garbage();
        auto start = std::chrono::steady_clock::now();
        auto result = run(iterations);
        auto stop = std::chrono::steady_clock::now();
        if (!result.valid()) {
            sol::error error = result;
            std::fprintf(stderr, "%s\n", error.what());
            return 1;
        }
        if (result.get<int>() != iterations * 108) {
            std::fputs("unexpected checksum\n", stderr);
            return 1;
        }
        if (sample >= 0)
            samples[sample] = std::chrono::duration<double, std::nano>(stop - start).count() / iterations;
    }
    std::sort(samples.begin(), samples.end());
#ifdef LUAJIT_VERSION
    const char* runtime = LUAJIT_VERSION;
#else
    const char* runtime = LUA_RELEASE;
#endif
    std::printf("%s | checksum %d | %.2f ns/step\n", runtime, iterations * 108, samples[3]);
}
