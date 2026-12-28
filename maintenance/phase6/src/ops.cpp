#include "model.hpp"
#include <sol/sol.hpp>

namespace bench {
void register_ops(sol::table& module) {
    module.set_function("scale", &scale);
    module.set_function("add", &add);
    module.set_function("dot", &dot);
}
}
