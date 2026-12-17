// Maintain inverse membership and shared exclusion groups from ordered list writes.
// Only changed spans need new index entries during an append, removal or transfer.
#include "runtime/world.hpp"
#include <algorithm>

namespace strata {
template<class Visit>
static void changed(const Args &items, const Args &other, Visit visit) {
    size_t first = 0, tail = 0;
    const size_t limit = std::min(items.size(),other.size());
    while (first < limit && items[first] == other[first]) ++first;
    while (tail < limit-first && items[items.size()-1-tail] == other[other.size()-1-tail]) ++tail;
    for (size_t i = first; i < items.size()-tail; ++i) visit(items[i]);
}

static st_diagnostic &violation(const Name &group, Number member, const char *code, const char *reason) {
    auto &d = diagnostics.add("constraint",code,"membership",reason);
    label(d.constraint,group.c_str());
    d.subject = member;
    return d;
}

static void conflict(const World &w, Number member, const Name &name, Number owner, const Name &group) {
    auto &d = violation(group,member,"membership.conflict","duplicate membership");
    label(d.proposed,name.c_str());
    d.proposed_owner = owner;
    for (auto it=w.members.lower_bound({member,"",0}); it!=w.members.end(); ++it) {
        const auto &[subject,field,id] = *it;
        if (subject != member) break;
        if (group.empty() ? (field!=name || id!=owner) : w.game->memberships.at(field).exclusive!=group) continue;
        label(d.current,field.c_str());
        d.owner = id;
        break;
    }
    throw std::invalid_argument(d.message);
}

void Edits::detach(World &w, Number id, const Name &name, Number before, Number value) {
    auto it = w.game->memberships.find(name);
    if (it == w.game->memberships.end() || before == value) return;
    const auto &spec = it->second;
    auto remove = [&](Number member) {
        members.erase(w.members,{member,name,id});
        if (spec.exclusive.empty()) return;
        claims.erase(w.claims,{member,spec.exclusive});
        if (!w.game->requirements.empty()) affected.emplace_back(member,name,id);
    };
    if (!spec.self) changed(w.items(before),w.items(value),remove);
    else if (before) remove(id);
}

void Edits::attach(World &w, Number id, const Name &name, Number before, Number value) {
    if (before == value) return;
    auto it = w.game->memberships.find(name);
    if (it == w.game->memberships.end()) {
        if (value && w.game->requirements.count(name)) affected.emplace_back(id,"",0);
        return;
    }
    const auto &spec = it->second;
    auto add = [&](Number member) {
        if (!w.live.count(member)) {
            auto &d = violation(spec.exclusive,member,"membership.retired","unknown entity");
            label(d.proposed,name.c_str());
            d.proposed_owner = id;
            throw std::invalid_argument(d.message);
        }
        try {
            if (!spec.exclusive.empty()) claims.insert(w.claims,{member,spec.exclusive});
            members.insert(w.members,{member,name,id});
        } catch (const std::invalid_argument &) {
            conflict(w,member,name,id,spec.exclusive);
        }
    };
    if (spec.self) {
        if (value) add(id);
        return;
    }
    const auto &items = w.items(value);
    if (spec.capacity && items.size() > size_t(spec.capacity)) {
        auto &d = violation(spec.exclusive,items[spec.capacity],"membership.capacity","membership capacity exceeded");
        label(d.proposed,name.c_str());
        d.proposed_owner = id;
        throw std::invalid_argument(d.message);
    }
    changed(items,w.items(before),add);
}

// Only a release or entry into a required domain can make a claim go missing.
// Batch callers validate once after every incoming claim is in the index.
void Edits::validate_locations(const World &w) {
    for (const auto &[member,field,owner] : affected) {
        for (const auto &[flag,group] : w.game->requirements) {
            if (!w.read(member,flag) || w.claims.count({member,group})) continue;
            auto &d = violation(group,member,"membership.missing","missing required membership");
            label(d.current,field.c_str());
            d.owner = owner;
            throw std::invalid_argument(d.message);
        }
    }
    affected.clear();
}

Args World::member_owners(const Name &field, Number member) const {
    Args result;
    auto it = members.lower_bound({member,field,0});
    for (; it != members.end() && std::get<0>(*it) == member && std::get<1>(*it) == field; ++it)
        result.push_back(std::get<2>(*it));
    return result;
}

void World::check_detached(Number id) const {
    auto it = members.lower_bound({id,"",0});
    auto reject = [&](Number member, const Name &name, Number owner, const char *reason) {
        auto &d = violation(game->memberships.at(name).exclusive,member,"membership.attached",reason);
        label(d.current,name.c_str());
        d.owner = owner;
        throw std::invalid_argument(reason);
    };
    if (it != members.end() && std::get<0>(*it)==id)
        reject(id,std::get<1>(*it),std::get<2>(*it),"detach member before retirement");
    for (const auto &[name,spec] : game->memberships) {
        if (spec.self) continue; // Self claims were checked in the member index above.
        auto value = read(id,name);
        if (value) reject(items(value).front(),name,id,"empty membership before retirement");
    }
}
}
