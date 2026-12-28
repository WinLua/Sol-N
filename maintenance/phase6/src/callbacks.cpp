#include "model.hpp"
#include <sol/sol.hpp>
#include <stdexcept>
#include <string>

namespace bench {
double run_callback(sol::protected_function f, double x) {
    sol::protected_function_result result = f(x);
    if (!result.valid()) {
        sol::error error = result;
        throw std::runtime_error(error.what());
    }
    if (result.return_count() != 1 || !result.get<sol::object>().is<double>()) {
        throw std::runtime_error("callback must return one number");
    }
    return result.get<double>();
}
void register_callbacks(sol::table& module) {
    module.set_function("run_callback", &run_callback);
}
}
