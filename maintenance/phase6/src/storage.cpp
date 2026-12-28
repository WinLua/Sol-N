#include "model.hpp"
#include <sol/sol.hpp>

namespace bench {
void register_storage(sol::table& module) {
    module.new_usertype<Storage>("Storage", sol::factories([](int size) { return std::make_shared<Storage>(size); }),
        "size", &Storage::size,
        "get", &Storage::get,
        "set", &Storage::set);
}
}
