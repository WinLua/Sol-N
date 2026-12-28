#include "model.hpp"
#include <sol/sol.hpp>
#include <memory>

namespace bench {
void register_tensor(sol::table& module) {
    module.new_usertype<Tensor>("Tensor",
        sol::constructors<Tensor(int), Tensor(std::shared_ptr<Storage>)>(),
        "sum", &Tensor::sum,
        "get", &Tensor::get,
        "set", &Tensor::set,
        "size", &Tensor::size,
        "storage", &Tensor::storage);
}
}
