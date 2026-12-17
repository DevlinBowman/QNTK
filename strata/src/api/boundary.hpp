// Hide internal ownership behind C handles and translate failures at each exported boundary.
#pragma once
#include "runtime/world.hpp"
#include "api/lookup_cache.hpp"
#include <cstdio>

struct st_game { strata::Game value; };
// Read-only queries temporarily append evidence and lists under the single-caller contract.
struct st_session {
    mutable strata::World value;
    mutable strata::LookupCache lookups{};
    strata::Name measured{};
    strata::Position measured_at = 0;
};

namespace strata {
extern thread_local char failure[1024];
st_verdict inspect_query(World &, Number actor, const Input &);
template<class T> T &required(T *p) {
    check(p != nullptr, "null argument");
    return *p;
}
inline Name text(const char *p) {
    check(p != nullptr, "missing text");
    return p;
}
template<class F> auto protect(F fn) noexcept -> decltype(fn()) {
    diagnostics.reset();
    try { return fn(); }
    catch (const std::exception &e) { std::snprintf(failure, sizeof failure, "%s", e.what()); }
    catch (...) { std::snprintf(failure, sizeof failure, "unexpected failure"); }
    diagnostics.fault(failure);
    return {};
}
template<class F> int status(F fn) noexcept {
    return protect([&] { fn(); return 1; });
}
}
