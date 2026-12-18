// Resolve aggregate declarations once, sharing a single accumulator across equivalent readers.
#pragma once
#include "catalog/model.hpp"

namespace strata {
Measure parse_measure(const Game &,const Name &,const Name &);
void bind_measure(Game &,Instruction &,const Name &,std::map<std::pair<Name,Name>,size_t> &);
}
