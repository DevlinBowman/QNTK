// Admit one correction declaration and expose the exact frozen row used to
// compile it. A failed publication must leave no executable permission behind.
#include "api/admission.hpp"
using namespace strata;

int st_define_takeback(st_game *g, const char *id, const st_node *nodes, uint32_t n) {
    return catalog_status(id,[&] {
        auto &game = required(g).value;
        auto key = text(id);
        check(!key.empty(),"empty takeback id");
        auto row = CatalogRow::freeze(nodes,n);
        auto scope = game.compile_takeback(row);
        auto entry = game.takebacks.emplace(key,std::move(scope));
        check(entry.second,"duplicate takeback");
        try {
            game.publish_record("Takeback",key,std::move(row));
        } catch (...) {
            game.takebacks.erase(entry.first);
            throw;
        }
    });
}
