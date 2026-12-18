// Own every label referenced by a committed row. Forks share the vocabulary and detach only on a new spelling.
#pragma once
#include "catalog/model.hpp"
#include "runtime/storage/archive.hpp"
#include "runtime/storage/snapshot.hpp"
#include <unordered_map>
#include <string_view>

namespace strata {
using Position = uint64_t;
template<class Text> struct Evidence {
    Position revision, parent;
    Number actor;
    Text kind, name;
    Text member = {};
    Number subject = 0, before = 0, after = 0;
    Args args = {};
    Position reference = 0;
    Number serial = 0;
    bool removes_work() const { return kind=="resolve" || kind=="cancel" || kind=="withdraw"; }
    bool opens_work() const { return kind == "enqueue" || kind == "copy"; }
};
using Draft = Evidence<Name>;
using Entry = Evidence<const Name &>;

inline Draft detach(const Entry &e) {
    return {e.revision,e.parent,e.actor,e.kind,e.name,e.member,e.subject,e.before,e.after,e.args,e.reference,e.serial};
}

class Journal {
    using Vocabulary = std::unordered_map<std::string_view,std::shared_ptr<const Name>>;
    Snapshot<Name,Vocabulary> words;
    Archive<Entry> rows;

    const Name &intern(const Name &name) {
        const auto &v=words.read();
        auto it=v.find(name);
        if (it!=v.end()) return *it->second;
        auto word=std::make_shared<const Name>(name);
        words.edit().emplace(*word,word);
        return *word;
    }
public:
    void push_back(Draft row) {
        rows.push_back({row.revision,row.parent,row.actor,intern(row.kind),intern(row.name),intern(row.member),
            row.subject,row.before,row.after,std::move(row.args),row.reference,row.serial});
    }
    void pop_back() { rows.pop_back(); }
    size_t size() const { return rows.size(); }
    size_t shared() const { return rows.shared(); }
    bool empty() const { return rows.empty(); }
    const Entry &operator[](size_t i) const { return rows[i]; }
    Entry &operator[](size_t i) { return rows[i]; }
    Entry &at(size_t i) { return rows.at(i); }
    Entry &back() { return rows.back(); }
    Entry &front() { return rows.front(); }
    auto begin() { return rows.begin(); }
    auto end() { return rows.end(); }
};
}
