// Allocate stable logical handles independently of the shared immutable payloads they name.
// Only a settled input promotes scratch values, so speculative work needs no interning or pool rollback.
#pragma once
#include "catalog/model.hpp"
#include "runtime/storage/archive.hpp"
#include "runtime/storage/snapshot.hpp"
#include <unordered_map>

namespace strata {
class Collections {
    using Index=std::unordered_multimap<size_t,Number>;
    Archive<Number> slots;
    Archive<Args> values, scratch;
    Snapshot<Number,Index> index;

    Number intern(const Args &items);
    void rewind(size_t start,size_t count) noexcept;
public:
    size_t size() const { return slots.size()+scratch.size(); }
    size_t settled() const { return slots.size(); }
    size_t distinct() const { return values.size(); }
    Number slot(size_t id) const { return slots.at(id); }
    const Args &payload(size_t i) const { return values.at(i); }
    const Args &operator[](size_t id) const;
    void emplace_back(Args items={}) { scratch.push_back(std::move(items)); }
    void pop_back() { scratch.pop_back(); }
    void settle(const std::vector<bool> &published);
    void restore_value(const Args &items);
    void restore_slot(Number value);
};
}
