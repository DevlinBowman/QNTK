// Intern by ordered contents, checking collisions exactly. A retired slot can never alias a later allocation.
#include "runtime/collections/store.hpp"

namespace strata {
static size_t hash_items(const Args &items) {
    size_t hash=items.size();
    for (auto n:items) hash=(hash ^ uint32_t(n))*1099511628211ULL;
    return hash;
}

Number Collections::intern(const Args &items) {
    auto hash=hash_items(items);
    auto [start,end]=index.read().equal_range(hash);
    for (auto it=start;it!=end;++it)
        if (payload(it->second)==items) return it->second;
    auto id=Number(distinct());
    auto &table=index.edit();
    values.push_back(items);
    try { table.emplace(hash,id); }
    catch (...) { values.pop_back(); throw; }
    return id;
}

const Args &Collections::operator[](size_t id) const {
    if (id>=settled()) return scratch.at(id-settled());
    auto value=slot(id);
    check(value>=0,"expired collection handle");
    return payload(value);
}

void Collections::rewind(size_t start,size_t count) noexcept {
    while (settled()>start) slots.pop_back();
    while (distinct()>count) {
        auto &table=index.edit();
        auto [it,end]=table.equal_range(hash_items(payload(distinct()-1)));
        while (it!=end && size_t(it->second)!=distinct()-1) ++it;
        if (it!=end) table.erase(it);
        values.pop_back();
    }
}

void Collections::settle(const std::vector<bool> &published) {
    const auto start=settled(),count=distinct();
    try {
        scratch.encode([&,i=size_t(0)](const Args &items) mutable {
            bool keep=published.empty() || published.at(i++);
            slots.push_back(keep ? intern(items) : -1);
        });
    } catch (...) {
        rewind(start,count);
        throw;
    }
    scratch.clear();
}

void Collections::restore_value(const Args &items) {
    auto expected=distinct();
    check(size_t(intern(items))==expected,"duplicate collection value");
}

void Collections::restore_slot(Number value) {
    check(value==-1 || (value>=0 && size_t(value)<distinct()),"invalid collection reference");
    slots.push_back(value);
}
}
