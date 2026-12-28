#include "model.hpp"
#include <sol/sol.hpp>

namespace bench {
void register_device(sol::table& module) {
    module.new_usertype<Device>("Device", sol::no_constructor,
        "name", &Device::name,
        "index", &Device::index,
        "label", &Device::label);
}
}
