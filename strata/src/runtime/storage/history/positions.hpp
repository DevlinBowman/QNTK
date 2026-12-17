// A failed index append can leave a newly created bucket empty. Rollback
// discards it while preserving earlier positions on an existing chain.
#pragma once
#include "runtime/storage/history/journal.hpp"

namespace strata {
template<class Map, class Key>
static void pop_position(Map &index, const Key &key, Position pos) noexcept {
    auto it = index.find(key);
    if (it == index.end()) return;
    auto &positions = it->second;
    if (!positions.empty() && positions.back() == pos) positions.pop_back();
    if (positions.empty()) index.erase(it);
}
}
