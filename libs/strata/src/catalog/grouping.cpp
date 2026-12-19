// Keep indexes lexical and opaque. Only typed projections of the original
// event collections and their admitted key expressions can leave this scope.
#include "catalog/compiler.hpp"

namespace strata::admission {
void Compiler::close_index(Block block) {
    check(!stack.empty(),"empty outcome key");
    std::vector<Type> keys;
    for (const auto &operand:stack) {
        check(!collection_type(operand.type),"expected scalar outcome key");
        keys.push_back(operand.type);
    }
    if (!--filters) accumulator.clear();
    stack = std::move(block.baseline);
    locals = std::move(block.locals);
    const Name name = code[block.jump].member;
    check(!locals.count(name),"duplicate local " + name);
    push(Type::none,Op::index_next,{},block.jump + 1,Number(keys.size()));
    code[block.jump].slot = code.size();
    locals[name] = slots.size();
    indexes.emplace(slots.size(),std::move(keys));
    push(Type::none,Op::store,name,slots.size());
    slots.push_back(Type::none);
}

void Compiler::project_group(const Name &op, const Name &name, const Name &member, Number column) {
    auto index = [&](const Name &key) {
        check(locals.count(key) && indexes.count(locals.at(key)),"unknown event index " + key);
        return locals.at(key);
    };
    const auto anchor = index(name);
    if (op == "group_heads") return push(Type::event_list,Op::group_heads,name,anchor);
    expect(Type::event);
    const auto &types = indexes.at(anchor);
    if (op == "group_key") {
        check(column > 0 && size_t(column) <= types.size(),"invalid outcome key column");
        return push(types[column-1],Op::group_key,name,anchor,column-1);
    }
    const auto target = index(member);
    check(types == indexes.at(target),"incompatible outcome keys");
    push(Type::event_list,Op::group_members,name,anchor,Number(target));
}
}
