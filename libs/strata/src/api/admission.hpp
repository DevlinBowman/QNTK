// Translate catalog failures only while building a rulebook. Runtime lookups retain their own diagnostics.
#pragma once
#include "api/boundary.hpp"
#include "catalog/error.hpp"

namespace strata {
template<class F> void admit(const char *owner, F fn) {
    try { fn(); }
    catch (const CatalogError &error) {
        auto &d = diagnostics.add("catalog",error.code,"compile",error.what());
        label(d.operation,owner ? owner : error.operation.c_str());
        label(d.constraint,error.dependency.c_str());
        d.instruction = error.instruction;
        throw;
    }
    catch (const std::invalid_argument &error) {
        auto &d = diagnostics.add("catalog","compile.invalid","compile",error.what());
        label(d.operation,owner);
        throw;
    }
}

template<class F> int catalog_status(const char *owner, F fn) noexcept {
    return status([&] { admit(owner,fn); });
}
}
