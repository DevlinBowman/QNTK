// Preserve the dependency and source position of a rejected declaration across compiler passes.
#pragma once
#include "catalog/model.hpp"

namespace strata {
struct CatalogError : std::invalid_argument {
    const char *code;
    Name dependency, operation;
    uint32_t instruction = 0;

    CatalogError(const char *code, Name key, const Name &message, uint32_t position = 0)
        : std::invalid_argument(message), code(code), dependency(std::move(key)), instruction(position) {}
};
}
