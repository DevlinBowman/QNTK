// Keep bounded evidence outside the simulation. A trusted API call owns the current
// thread's trace until the next call, even when transaction unwinding destroys its work.
#pragma once
#include "catalog/model.hpp"
#include <algorithm>
#include <cstdio>
#include <iterator>

namespace strata {
template<size_t N> inline void label(char (&dest)[N], const char *value) noexcept {
    std::snprintf(dest,N,"%s",value ? value : "");
}
struct Diagnostics {
    st_diagnostic entries[8]{};
    size_t count = 0;
    uint64_t serial = 0, revision = 0, request = 0;
    Number actor = 0;
    const char *input = nullptr;
    bool preview = false, submitting = false;

    // A nested attempt can wrap the ring and overwrite its caller's reports.
    // Save only occupied slots and keep the original input's numbering.
    struct Mark {
        size_t count;
        std::vector<st_diagnostic> slots;
    };
    Mark mark() const {
        return {count,{entries,entries + std::min(count,std::size(entries))}};
    }
    void rewind(const Mark &prior) noexcept {
        std::copy(prior.slots.begin(),prior.slots.end(),entries);
        count = prior.count;
    }

    void reset() noexcept {
        count = revision = request = actor = 0;
        input = nullptr;
        preview = submitting = false;
    }
    void begin(uint64_t rev, Number who, const char *name, uint64_t answer = 0, bool probe = false) {
        reset();
        revision = rev;
        actor = who;
        request = answer;
        input = name;
        submitting = true;
        preview = probe;
        if (!probe) ++serial;
    }
    st_diagnostic &add(const char *category, const char *code, const char *stage, const char *message) {
        auto &d = entries[count++ % 8];
        d = {};
        d.attempt = submitting && !preview ? serial : 0;
        d.revision = revision;
        d.actor = actor;
        d.request = request;
        label(d.input,input);
        label(d.category,category);
        label(d.code,code);
        label(d.stage,stage);
        label(d.message,message);
        label(d.outcome,preview ? "probe" : submitting ? "rolled_back" : "rejected");
        return d;
    }
    st_diagnostic *last() { return count ? &entries[(count-1)%8] : nullptr; }
    void fault(const char *message) {
        if (!count || last()->policy[0]) add("fault","execution.failed","execute",message);
    }
    void commit() {
        for (size_t i=0; i<count && i<8; ++i) label(entries[i].outcome,"committed");
    }
};
inline thread_local Diagnostics diagnostics;

[[noreturn]] inline void invalid_input(const char *code, const char *reason) {
    diagnostics.add("input",code,"admission",reason);
    throw std::invalid_argument(reason);
}
inline void refusal(const st_verdict &v, bool unavailable = false) {
    auto &d = diagnostics.add(unavailable ? "availability" : "rule",
        unavailable ? "requirement.unavailable" : "rule.refused","execute",v.reason);
    label(d.operation,v.operation);
    label(d.parameter,v.parameter);
    d.requested = v.requested;
    d.effective = v.effective;
}
}
