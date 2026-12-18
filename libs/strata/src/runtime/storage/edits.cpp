// Maintain exact-match indexes for fields requested by rules or trusted host lookups.
// Buckets include live entities using the field default and preserve ascending identity order.
#include "runtime/world.hpp"

namespace strata {
void World::reindex_work() {
    work_links.clear();
    work_order.clear();
    for (const auto &work : queue.read()) {
        if (work.link) work_links.emplace(work.link,work.origin);
        if (!game->ranks.empty()) work_order.emplace(work.name,work.origin);
    }
}

void World::reindex() {
    reindex_work();
    members.clear();
    claims.clear();
    if (!game->memberships.empty()) {
        Edits initial;
        for (const auto &[key,value] : state)
            if (value && live.count(key.first)) initial.attach(*this,key.first,key.second,0,value);
        initial.validate_locations(*this);
    }
    indexes.clear();
    for (const auto &name : game->lookups) {
        auto &index = indexes[name];
        for (Number id : live) index.emplace(read(id,name),id);
    }
}

bool World::has_value(const Name &field, Number value) const {
    const auto &index = indexes.at(field);
    const auto first = index.lower_bound({value,0});
    return first != index.end() && first->first == value;
}

Args World::matching(const Name &field, Number value) const {
    const auto &index = indexes.at(field);
    Args matches;
    for (auto it = index.lower_bound({value,0}); it != index.end() && it->first == value; ++it)
        matches.push_back(it->second);
    return matches;
}

// Intersect the two existing ordered indexes. Seek past gaps without
// materializing either input bucket, even for common default values.
Args World::matching(const Name &field, Number first, const Name &other, Number second) const {
    const auto &left = indexes.at(field);
    const auto &right = indexes.at(other);
    auto a = left.lower_bound({first,0});
    auto b = right.lower_bound({second,0});
    Args matches;
    while (a != left.end() && a->first == first && b != right.end() && b->first == second) {
        if (a->second < b->second) a = left.lower_bound({first,b->second});
        else if (b->second < a->second) b = right.lower_bound({second,a->second});
        else {
            matches.push_back(a->second);
            ++a;
            ++b;
        }
    }
    return matches;
}

void Edits::create(World &w, Number id) {
    live.insert(w.live,id);
    for (auto &[name,index] : w.indexes)
        fields.insert(index,{w.game->field(name).initial,id});
}

void Edits::retire(World &w, Number id) {
    for (auto &[name,index] : w.indexes)
        fields.erase(index,{w.read(id,name),id});
    live.erase(w.live,id);
}

void Edits::assign(World &w, Number id, const Name &name, Number before, Number value) {
    auto index = w.indexes.find(name);
    if (index != w.indexes.end() && before != value) {
        fields.erase(index->second,{before,id});
        fields.insert(index->second,{value,id});
    }
    if (cells.size() == cells.capacity()) cells.reserve(2 * cells.size() + 1);
    auto [it, inserted] = w.state.try_emplace({id,name},value);
    cells.push_back({it,before,inserted});
    it->second = value;
}

void Edits::rewind(World &w, Mark mark) noexcept {
    order.rewind(mark.order);
    links.rewind(mark.links);
    claims.rewind(mark.claims);
    members.rewind(mark.members);
    fields.rewind(mark.fields);
    live.rewind(mark.live);
    while (cells.size() > mark.cells) {
        const auto &cell = cells.back();
        if (cell.inserted) w.state.erase(cell.item);
        else cell.item->second = cell.before;
        cells.pop_back();
    }
}
}
