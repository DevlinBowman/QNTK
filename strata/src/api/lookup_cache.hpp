// Reuse deterministic decisions within a single session revision. Cache full refusals so a later
// request for the reason needs no execution, even when the first caller requested only viability.
#pragma once
#include "catalog/model.hpp"
#include <list>
#include <memory>
#include <tuple>

namespace strata {
enum class RequestKind { command, predicate, scalar, list };
struct Answer {
    st_verdict decision{};
    Number value = 0;
    std::shared_ptr<const Args> items{};
    std::shared_ptr<const st_diagnostic> diagnostic{};
    bool retainable() const {
        return decision.status != ST_INVALID && (!items || items->size() <= 1024);
    }
};

class LookupCache {
    static constexpr size_t capacity = 4096;
    using Key = std::tuple<Number,RequestKind,Name,Args>;
    using Recent = std::list<const Key *>;
    struct Slot {
        Answer answer;
        Recent::iterator order;
    };
    std::map<Key, Slot> entries;
    Recent recent;
    st_lookup_counts counts{};

    void retain(Key key, Answer answer) {
        auto it = entries.emplace(std::move(key),Slot{std::move(answer),{}}).first;
        try { recent.push_front(&it->first); }
        catch (...) { entries.erase(it); throw; }
        it->second.order = recent.begin();
        if (entries.size() > capacity) {
            auto oldest = entries.find(*recent.back());
            recent.pop_back();
            entries.erase(oldest);
        }
    }

public:
    LookupCache() = default;
    LookupCache(const LookupCache &) = delete;
    LookupCache &operator=(const LookupCache &) = delete;

    void reset(uint64_t revision) {
        recent.clear();
        entries.clear();
        counts = {revision,0,0,0};
    }

    st_lookup_counts at(uint64_t revision) {
        if (counts.revision != revision) reset(revision);
        counts.retained = entries.size();
        return counts;
    }

    template<class Evaluate>
    Answer get(Number actor, RequestKind kind, const st_candidate &item, Evaluate evaluate) {
        if (!item.name || item.count > 64 || (item.count && !item.values) ||
            std::char_traits<char>::length(item.name) > 256) {
            ++counts.evaluated;
            return evaluate();
        }
        Key key{actor,kind,item.name,item.count ? Args(item.values,item.values+item.count) : Args{}};
        auto found = entries.find(key);
        if (found != entries.end()) {
            ++counts.reused;
            recent.splice(recent.begin(),recent,found->second.order);
            return found->second.answer;
        }
        ++counts.evaluated;
        auto result = evaluate();
        if (result.retainable()) retain(std::move(key),result);
        return result;
    }
};
}
