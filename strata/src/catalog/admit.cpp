// Resolve the game's declared types and identities and reject incomplete catalogs before play.
#include "catalog/error.hpp"
#include <sstream>

namespace strata {
Type type(const Name &name) {
    if (name == "event") return Type::event;
    if (name == "int") return Type::integer;
    if (name == "ref") return Type::reference;
    if (name == "optional_ref") return Type::optional_reference;
    if (name == "bool") return Type::boolean;
    if (name == "id") return Type::identity;
    if (name == "list") return Type::list;
    if (name == "void") return Type::none;
    throw std::invalid_argument("unknown type " + name);
}

Name identifier(const Name &name) {
    const char *alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.";
    check(!name.empty() && name.find_first_not_of(alphabet) == Name::npos, "invalid name " + name);
    return name;
}

size_t Signature::slot(const Name &key) const {
    for (size_t i = 0; i < params.size(); ++i)
        if (params[i].name == key) return i;
    throw std::invalid_argument(name + " has no parameter " + key);
}

// A rewritten operation must consume the same bound inputs in the same
// order. Apply this contract at compilation and on restored edits.
void Signature::check_replacement(const Signature &next) const {
    check(next.kind==kind && next.output==output && params.size()==next.params.size(),
          "incompatible replacement");
    for (size_t i=0;i<params.size();++i)
        check(params[i].type==next.params[i].type && params[i].name==next.params[i].name,
              "incompatible parameter");
}

size_t Signature::outcome_key(const Name &key) const {
    if (key.empty()) return 0;
    const auto index = slot(key);
    check(!collection_type(params[index].type), "expected scalar outcome key");
    return index+1;
}

Signature declare(Name kind, Name name, Name signature, Name output) {
    check(kind == "command" || kind == "ability" || kind == "interrupt" || kind == "query" || kind == "procedure" || kind == "fact", "unknown declaration kind");
    // A selector may return a frozen work list after publishing its receipts.
    // These lists remain internal results. Never admit a supplied handle.
    const bool projection = kind == "query" || kind == "procedure";
    auto result = projection && output == "event_list" ? Type::event_list : type(output);
    Signature s{kind, identifier(name), signature, output, {}, result};
    check(kind != "fact" || s.output == Type::none, "facts cannot return values");
    std::istringstream stream(signature);
    std::set<Name> names;
    Name item;
    while (stream >> item) {
        auto separator = item.find(':');
        check(separator != Name::npos, "missing parameter type");
        auto key = identifier(item.substr(0, separator));
        auto t = type(item.substr(separator + 1));
        check(t != Type::none && names.insert(key).second, "invalid parameter " + key);
        s.params.push_back({key, t});
    }
    return s;
}

const Definition &Game::definition(const Name &key) const {
    auto it = definitions.find(key);
    if (it == definitions.end()) throw CatalogError("compile.unknown_definition",key,"unknown definition " + key);
    return it->second;
}

const Field &Game::field(const Name &key) const {
    auto it = fields.find(key);
    if (it == fields.end()) throw CatalogError("compile.unknown_field",key,"unknown field " + key);
    return it->second;
}

void Game::validate(Type t, Number value) const {
    if (t == Type::optional_reference && value != 0) t = Type::reference;
    if (t == Type::reference || t == Type::identity) check(entities.count(value), "unknown entity " + std::to_string(value));
    if (t == Type::event) check(value == 0, "event fields must start empty");
    if (t == Type::list) check(value == 0, "default list must be empty");
    if (t == Type::boolean) check(value == 0 || value == 1, "invalid boolean");
}

void Game::ready() const {
    check(!entities.empty(), "a session needs an actor");
    for (const auto &[flag,group] : requirements) {
        bool found = false;
        for (const auto &[name,spec] : memberships) found |= spec.exclusive == group;
        check(found,"missing membership group for " + flag);
    }
    for (const auto &[key, f] : fields) validate(f.type, f.initial);
    for (const auto &[key, value] : seeds) validate(field(key.second).type, value);
    for (const auto &[key, d] : definitions)
        if (d.signature.kind != "fact" && d.body.empty())
            throw CatalogError("compile.missing_body",key,"missing body for " + key);
}
}
