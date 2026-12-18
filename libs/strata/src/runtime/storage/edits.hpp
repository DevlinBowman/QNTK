// Keep undo records for the cells and set memberships actually touched by an input.
// Extracted set nodes can be restored without allocating, including during exception unwinding.
#pragma once
#include "catalog/model.hpp"
#include <tuple>

namespace strata {
struct World;
using WorkOrder = std::pair<Name, uint64_t>;
using WorkLink = std::pair<Number, uint64_t>;
using FieldKey = std::pair<Number, Number>;
using MembershipKey = std::tuple<Number, Name, Number>;
using ClaimKey = std::pair<Number, Name>;
using FieldIndex = std::set<FieldKey>;

template<class Key> class SetEdits {
    using Set = std::set<Key>;
    struct Change {
        Set *target;
        Key key;
        typename Set::node_type removed;
    };
    std::vector<Change> changes;
public:
    size_t size() const { return changes.size(); }

    void insert(Set &target, Key key) {
        if (changes.size() == changes.capacity()) changes.reserve(2 * changes.size() + 1);
        check(target.insert(key).second, "duplicate membership");
        changes.push_back({&target,std::move(key),{}});
    }

    void erase(Set &target, Key key) {
        auto it = target.find(key);
        check(it != target.end(), "missing membership");
        changes.push_back({&target,std::move(key),{}});
        changes.back().removed = target.extract(it);
    }

    void rewind(size_t start) noexcept {
        while (changes.size() > start) {
            auto &change = changes.back();
            if (change.removed) change.target->insert(std::move(change.removed));
            else change.target->erase(change.key);
            changes.pop_back();
        }
    }
};

class Edits {
    struct Cell {
        Values::iterator item;
        Number before;
        bool inserted;
    };
    std::vector<Cell> cells;
    SetEdits<Number> live;
    SetEdits<FieldKey> fields;
    SetEdits<MembershipKey> members;
    SetEdits<ClaimKey> claims;
    std::vector<MembershipKey> affected;
public:
    SetEdits<WorkLink> links;
    SetEdits<WorkOrder> order;
    struct Mark { size_t cells, live, fields, members, claims, links, order; };
    Mark mark() const { return {cells.size(),live.size(),fields.size(),members.size(),claims.size(),links.size(),order.size()}; }
    void rewind(World &, Mark) noexcept;
    void create(World &, Number);
    void retire(World &, Number);
    void validate_locations(const World &);
    void detach(World &, Number, const Name &, Number before, Number value);
    void attach(World &, Number, const Name &, Number before, Number value);
    void assign(World &, Number, const Name &, Number before, Number value);
};
}
