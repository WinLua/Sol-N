#include "model.hpp"
#include <sol/sol.hpp>

namespace bench {
void register_session(sol::table& module) {
    module.new_usertype<Session>("Session", sol::constructors<Session()>(),
        "device", &Session::device,
        "step", &Session::step,
        "steps", &Session::steps);
}
}
