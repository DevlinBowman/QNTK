// Each non-polymorphic instruction declares its operand order, result and authority once.
#pragma once
#include "catalog/model.hpp"

namespace strata {
enum class Access { read, change, ask, interrupt };
struct Builtin {
    Op op;
    std::vector<Type> operands;
    Type output;
    Access access = Access::read;
};
const std::map<Name, Builtin> &builtins();
}
