// Check scalar grouping and summation against the source signature before allocating runtime slots.
#include "catalog/history/measure.hpp"
#include "catalog/compiler.hpp"
#include <sstream>

namespace strata {
Measure parse_measure(const Game &g,const Name &event,const Name &text) {
    const auto &sig=g.definition(event).signature;
    std::istringstream in(text+"|");
    Measure m;
    m.event=event;
    for (auto field:{&m.method,&m.key,&m.amount,&m.start,&m.stop})
        check(bool(std::getline(in,*field,'|')),"invalid history measure");
    check(in.peek()==EOF,"invalid history measure");
    check(m.method=="count" || m.method=="sum" || m.method=="any","unknown history measure");
    check((m.method=="sum")==!m.amount.empty(),"sum requires a value");
    if (!m.key.empty()) {
        m.key_slot=sig.slot(m.key);
        check(!collection_type(sig.params[m.key_slot].type),"expected scalar grouping key");
    }
    if (!m.amount.empty()) {
        m.value_slot=sig.slot(m.amount);
        check(sig.params[m.value_slot].type==Type::integer,"expected integer summand");
    }
    check(m.stop.empty() || (!m.start.empty() && m.start!=m.stop),"invalid measure period");
    for (const auto &name:{m.start,m.stop}) if (!name.empty()) g.definition(name);
    return m;
}

void admission::Compiler::measure(const Name &name,const Name &member) {
    auto spec=parse_measure(game,name,member);
    if (!spec.key.empty()) expect(game.definition(name).signature.params[spec.key_slot].type);
    push(spec.method=="any" ? Type::boolean : Type::integer,Op::measure,name);
    code.back().member=member;
}

void bind_measure(Game &game,Instruction &i,const Name &owner,std::map<std::pair<Name,Name>,size_t> &slots) {
    auto &p=game.history;
    const auto [it,fresh]=slots.emplace(std::make_pair(i.name,i.member),p.measures.size());
    i.slot=it->second;
    if (fresh) {
        auto m=parse_measure(game,i.name,i.member);
        for (const auto &name:std::set<Name>{m.event,m.start,m.stop}) {
            if (name.empty()) continue;
            p.updates[name].push_back(i.slot);
            if (game.definition(name).signature.kind=="query") p.readers[name].insert("aggregate");
        }
        p.measures.push_back(std::move(m));
    }
    const auto &m=p.measures.at(i.slot);
    auto &why=p.summaries[i.name];
    why+=" "+m.method+(m.key.empty()?"":" by "+m.key)+(m.start.empty()?" match":
        m.stop.empty()?" since "+m.start:" previous "+m.start+".."+m.stop)+" for "+owner;
}
}
