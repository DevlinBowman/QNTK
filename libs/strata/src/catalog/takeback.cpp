// Validate the scope once during admission. Only explicitly listed fields
// can be restored, and each one is tied to a typed subject operand.
#include "catalog/compiler.hpp"
#include <algorithm>

namespace strata {
static TakebackScope decode(const std::vector<st_node> &nodes) {
    TakebackScope scope;
    std::set<size_t> subjects;
    for (const auto &node : nodes) {
        check(node.key && *node.key, "unnamed takeback property");
        if (!node.parent) {
            Name key = node.key;
            check(node.kind == ST_TABLE && (key == "fields" || key == "orders" ||
                  key == "commands" || key == "facts"), "unknown takeback property");
            continue;
        }
        const auto &parent = nodes[node.parent-1];
        check(!parent.parent, "nested takeback property");
        Name key = parent.key;
        if (key == "commands" || key == "facts") {
            check(node.kind == ST_BOOLEAN && node.value, "expected allowed takeback name");
            (key == "commands" ? scope.commands : scope.facts).insert(node.key);
        } else {
            check(node.kind == ST_INTEGER && node.value > 0, "invalid takeback subject");
            auto &fields = key == "fields" ? scope.fields : scope.orders;
            fields.emplace(node.key,node.value-1);
            subjects.insert(node.value);
        }
    }
    check(!scope.commands.empty() && !subjects.empty(), "empty takeback scope");
    scope.subjects = subjects.size();
    check(*subjects.rbegin() == scope.subjects, "sparse takeback subjects");
    return scope;
}

TakebackScope Game::compile_takeback(const CatalogRow &row) const {
    auto scope = decode(row.nodes());
    for (const auto &name : scope.commands)
        check(definition(name).signature.kind == "command", "expected takeback command");
    for (const auto &name : scope.facts)
        check(definition(name).signature.kind == "fact", "expected takeback fact");
    for (const auto &[field,index] : scope.fields) {
        this->field(field);
        check(!scope.orders.count(field), "conflicting takeback permissions");
    }
    for (const auto &[field,index] : scope.orders)
        check(this->field(field).type == Type::list, "ordering requires a list");
    return scope;
}

void admission::Compiler::takeback(const Name &command,const Name &key,Number inverse) {
    check(phase == "body" && self.kind == "command" && self.output == Type::none,
          "takeback requires a void command");
    check(game.takebacks.count(key), "unknown takeback scope");
    const auto &scope = game.takebacks.at(key);
    check(scope.commands.count(command), "command outside takeback scope");
    check(inverse == 0 || inverse == 1, "invalid takeback mode");
    for (size_t i=0; i<scope.subjects; ++i) expect(Type::reference);
    expect(Type::event);
    push(Type::none,Op::retract,command,scope.subjects,inverse);
    code.back().member=key;
}
}
