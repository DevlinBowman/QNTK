// Freeze arbitrary prepared definition trees at setup. Matches and forks share the data,
// while checkpoint compatibility includes the ordered keys, structure and scalar values.
#include "api/admission.hpp"
#include "session/codec.hpp"
#include <tuple>

namespace strata {
struct Record {
    std::vector<st_node> nodes;
    std::deque<Name> strings;

    const char *retain(codec::Writer &io, const char *s) {
        strings.emplace_back(s);
        io.string(strings.back());
        return strings.back().c_str();
    }
};

const std::vector<st_node> &CatalogRow::nodes() const { return data->nodes; }

CatalogRow CatalogRow::freeze(const st_node *input, uint32_t n) {
    check(!n || input, "missing record nodes");
    check(n <= 65536, "record too large");
    auto data = std::make_shared<Record>();
    std::set<std::tuple<uint32_t,bool,Name,Number>> keys;
    codec::Writer io;
    for (uint32_t i=0; i<n; ++i) {
        auto node = input[i];
        check(node.parent <= i && (!node.parent || input[node.parent-1].kind == ST_TABLE), "bad record parent");
        check(node.kind <= ST_BOOLEAN && (node.kind != ST_TEXT || node.text), "bad record value");
        check(node.kind != ST_BOOLEAN || node.value == 0 || node.value == 1, "bad boolean");
        bool named = node.key != nullptr;
        if (named) node.index = 0;
        check(keys.emplace(node.parent,named,named ? node.key : "",node.index).second,"duplicate record key");
        if (node.kind == ST_TABLE || node.kind == ST_TEXT) node.value = 0;
        codec::record(io,node.parent,node.kind,named,node.index,node.value);
        if (named) node.key = data->retain(io,node.key);
        node.text = node.kind == ST_TEXT ? data->retain(io,node.text) : nullptr;
        data->nodes.push_back(node);
    }
    return {data,codec::digest(io.data.data(),io.data.size())};
}

void Game::publish_record(const Name &collection, const Name &key, CatalogRow row) {
    auto found = records.find(collection);
    if (found == records.end()) {
        std::map<Name,CatalogRow> rows;
        rows.emplace(key,std::move(row));
        records.emplace(collection,std::move(rows));
    } else {
        check(found->second.emplace(key,std::move(row)).second,"duplicate record");
    }
}
}
using namespace strata;

int st_define_record(st_game *g, const char *collection, const char *id, const st_node *nodes, uint32_t n) {
    return catalog_status(collection,[&] {
        auto name = identifier(text(collection)), key = text(id);
        check(!key.empty(),"empty record id");
        required(g).value.publish_record(name,key,CatalogRow::freeze(nodes,n));
    });
}

int st_record_keys(const st_session *s, const char *collection, const char **keys, uint32_t capacity, uint32_t *count) {
    return status([&] {
        const auto &all = required(s).value.game->records;
        auto it = all.find(text(collection));
        required(count) = it == all.end() ? 0 : uint32_t(it->second.size());
        if (!keys || !*count) return;
        check(capacity >= *count,"record key buffer too small");
        for (const auto &row : it->second) *keys++ = row.first.c_str();
    });
}

int st_record(const st_session *s, const char *collection, const char *id, const st_node **nodes, uint32_t *count) {
    return status([&] {
        const auto &all = required(s).value.game->records;
        auto it = all.find(text(collection));
        auto key = text(id);
        check(it != all.end() && it->second.count(key),"unknown record");
        const auto &data = it->second.at(key).nodes();
        required(nodes) = data.data();
        required(count) = uint32_t(data.size());
    });
}
