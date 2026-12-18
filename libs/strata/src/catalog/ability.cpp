// Restrict Ability bodies to value composition and operations explicitly exported by the rulebook.
#include "catalog/error.hpp"

namespace strata {
void check_ability_instruction(const Game &game, const Name &op, const Name &name) {
    if (op == "call") {
        if (!game.definition(name).exported)
            throw CatalogError("compile.private_operation",name,"private operation " + name);
        return;
    }
    static const std::set<Name> values{
        "int","bool","arg","original","controller","let","assign","local","return","drop",
        "if","end","packet","require","available","eq","lt","between","not","and","or","add","sub","mul","div","min","max","abs",
        "each","times","and_then","any","filter","map_refs","flat_refs","collect_events","empty","append","erase","contains","count","nth","take","unique",
        "index_events","group_heads","group_key","group_members",
        "opening","earlier","latest","no_ref","some_ref","ref_items"
    };
    check(values.count(op), "ability cannot use " + op + " directly");
}
}
