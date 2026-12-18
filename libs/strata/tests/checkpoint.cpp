// Check suspended execution and reject inconsistent history before it can
// affect a restored session. Valid controls must still replay byte for byte.
#include "checkpoint/fixture.hpp"
#include "checkpoint/requests.hpp"
#include "checkpoint/replay.hpp"
#include "checkpoint/work.hpp"
#include "checkpoint/provenance.hpp"
#include "session/codec.hpp"
#include "checkpoint/repetition.hpp"
#include "checkpoint/pages.hpp"
#include "checkpoint/packed.hpp"
#include "checkpoint/collection_retry.hpp"
#include "checkpoint/catalog.hpp"
#include <algorithm>

// Locate the count with a one-list differential so this test need not
// duplicate the variable-length checkpoint prefix or hard-code offsets.
static void list_counts(st_session *s) {
    auto original=save(s);
    Session fork(st_fork(s),st_close);
    expect(bool(fork),"list fork");
    fork->value.lists.emplace_back();
    auto larger=save(fork.get());
    auto offset=std::mismatch(original.begin(),original.end(),larger.begin(),larger.end()).first-original.begin();
    expect(size_t(offset)+16<=original.size(),"list offset");
    codec::Reader reader{original.data()+offset,8};
    size_t count;
    reader.integer(count);
    expect(count==s->value.lists.size(),"list count");
    // Streams can exceed the single-buffer limit. Both formats still
    // require a nonempty table, representable handles and enough bytes.
    struct Case { size_t count; const char *buffer; const char *stream; };
    const Case cases[]={
        {0,"invalid lists","invalid lists"},
        {codec::limit/8,"missing lists","missing lists"},
        {codec::limit/8+1,"invalid lists","missing lists"},
        {INT32_MAX,"invalid lists","missing lists"},
        {size_t(INT32_MAX)+1,"invalid lists","invalid lists"},
    };
    for (auto [n,buffer,stream] : cases) {
        codec::Writer bytes{original.substr(0,offset)};
        bytes.integer(n);
        bytes.data.append(original,offset+8,original.size()-offset-16);
        auto checksum=codec::digest(bytes.data.data(),bytes.data.size());
        bytes.integer(checksum);
        reject_bytes(s,bytes.data,buffer,stream);
    }
    expect(save(s)==original,"list control");
}

// Exercise host misuse separately from valid transfers of broken histories.
static void stream_errors(st_session *s) {
    auto bytes=save(s);
    auto n=bytes.size();
    expect(!st_save_stream(s,nullptr,nullptr) && Name(st_error())=="missing checkpoint writer","missing writer");
    expect(!st_restore_stream(s,n,nullptr,nullptr) && Name(st_error())=="invalid checkpoint stream","missing reader");
    std::string_view input(bytes.data(),n-8);
    expect(!st_restore_stream(s,23,read_checkpoint,&input) && Name(st_error())=="invalid checkpoint stream","short stream");
    expect(input.size()==n-8,"rejected size must not call reader");
    expect(!st_restore_stream(s,n,read_checkpoint,&input) && Name(st_error())=="checkpoint read failed","missing digest");
    expect(input.empty() && save(s)==bytes,"truncated stream isolation");
}

// Corrupt labels in an owned draft, without mutating a shared spelling on the control branch.
template<class F> static void relabel(World &w, F change) {
    Journal replacement;
    for (Position p=1;p<=w.journal.size();++p) {
        auto row=detach(w.entry(p));
        change(row,p);
        replacement.push_back(std::move(row));
    }
    w.journal=std::move(replacement);
}

static void history(st_session *s) {
    reject(s,"invalid completion",[](auto &w){
        for (auto &e : w.journal) if (e.kind=="finish") e.parent=w.queue.read().front().origin;
    });
    reject(s,"invalid completion",[](auto &w){
        relabel(w,[](auto &e,Position){ if (e.kind=="finish") e.name="Cancel"; });
    });
    reject(s,"invalid fact parent",[](auto &w){
        for (auto &e : w.journal) if (e.kind=="fact" && w.entry(e.parent).kind=="begin") e.parent=0;
    });
    reject(s,"invalid fact parent",[](auto &w){
        Position group=0;
        for (auto &e : w.journal) {
            if (e.kind=="fact" && group) e.parent=group;
            else if (e.kind=="fact") group=e.parent;
        }
    });
    reject(s,"invalid publication member",[](auto &w){
        for (auto &e : w.journal) if (e.kind=="fact") e.parent=0;
    });
    reject(s,"missing inputs",[](auto &w){ w.inputs.clear(); });
    reject(s,"invalid event watermark",[](auto &w){ w.watermark=-1; });
    reject(s,"invalid event reservation",[](auto &w){ w.reservations[w.revision+1]=0; });
    reject(s,"invalid event reservation",[](auto &w){ w.reservations[0]=-1; });
    reject(s,"invalid event reservation",[](auto &w){ w.reservations[1]=w.watermark+1; });
    reject(s,"broken history",[](auto &w){ w.journal.front().revision=2; });
    reject(s,"broken history",[](auto &w){ w.journal.front().parent=1; });
    reject(s,"broken history",[](auto &w){ w.journal.front().reference=1; });
    reject(s,"invalid event order",[](auto &w){ w.journal[1].serial=w.journal.front().serial; });
    reject(s,"invalid event order",[](auto &w){ ++w.journal.back().serial; });
    reject(s,"invalid work order",[](auto &w){ w.queue.edit().front().origin=1; });
    reject(s,"invalid work order",[](auto &w){ auto item=w.queue.read().front(); w.queue.edit().push_back(item); });
    for (int n : {0,99}) {
        reject(s,"invalid publication",[n](auto &w){
            for (auto &e : w.journal) if (e.kind=="publication") e.after=n;
        });
    }
}

static void pending_work(st_session *s) {
    reject(s,"incorrect argument count for Job",[](auto &w){ w.queue.edit().front().args.push_back(1); });
    reject(s,"missing pending work",[](auto &w){ w.queue.edit().clear(); });
    auto removed=restore(s);
    int32_t out;
    expect(st_submit(removed.get(),1,1,"Cancel",nullptr,0,&out),"cancel");
    removed=restore(removed.get());
    auto item=s->value.queue.read().front();
    reject(removed.get(),"removed work still pending",[&](auto &w){ w.queue.edit().push_back(item); });
    reject(removed.get(),"expected a work event",[](auto &w){
        for (auto &e : w.journal) if (e.kind=="cancel") e.reference=1;
    });
    reject(removed.get(),"missing work transition",[](auto &w){
        relabel(w,[](auto &e,Position){ if (e.kind=="cancel") e.kind="settled"; });
    });
}

static Session ask(st_session *s,const char *command) {
    auto trial=restore(s);
    int32_t out;
    expect(st_submit(trial.get(),1,1,command,nullptr,0,&out),command);
    return restore(trial.get());
}

static Execution &pause(World &w) { return w.suspended.edit().back(); }
static Frame &frame(World &w) { return pause(w).frames.back(); }
static Entry &request(World &w) { return w.journal.at(pause(w).request.id-1); }

static void requests(st_session *choice,st_session *number,st_session *optional) {
    reject(choice,"inconsistent request kind",[](auto &w){ relabel(w,[&](auto &e,Position p){ if (p==pause(w).request.id) e.member.clear(); }); });
    reject(choice,"inconsistent request work",[](auto &w){ request(w).reference=w.queue.read().front().origin; });
    reject(choice,"missing request",[](auto &w){ relabel(w,[&](auto &e,Position p){ if (p==pause(w).request.id) e.kind="begin"; }); });
    reject(choice,"missing request",[](auto &w){ relabel(w,[&](auto &e,Position p){ if (p==pause(w).request.id) e.name="other"; }); });
    reject(choice,"missing request",[](auto &w){ pause(w).request.name="other"; });
    reject(choice,"missing request",[](auto &w){ --frame(w).pc; });
    reject(choice,"inconsistent request policy",[](auto &w){ request(w).args.push_back(1); });
    reject(optional,"inconsistent request policy",[](auto &w){ request(w).args.pop_back(); });
    reject(optional,"inconsistent request policy",[](auto &w){ request(w).args.back()=0; });
    for (int i : {1,2,3}) {
        reject(choice,"inconsistent request",[i](auto &w){ ++request(w).args[i]; });
    }
    reject(choice,"impossible request",[](auto &w){
        w.lists.emplace_back();
        pause(w).request.choices=request(w).args[3]=Number(w.lists.size()-1);
    });
    reject(choice,"impossible request",[](auto &w){ pause(w).request.choices=request(w).args[3]=0; });
    reject(number,"impossible request",[](auto &w){ pause(w).request.choices=request(w).args[3]=1; });
    reject(number,"impossible request",[](auto &w){ pause(w).request.low=request(w).args[1]=4; });
}

static void frames(st_session *choice,st_session *optional) {
    reject(choice,"invalid request depth",[](auto &w){ w.suspended.edit().resize(49); });
    reject(choice,"invalid suspension",[](auto &w){ pause(w).frames.clear(); });
    reject(choice,"invalid suspension",[](auto &w){ pause(w).frames.resize(49); });
    reject(choice,"bad frame",[](auto &w){ frame(w).args.push_back(1); });
    reject(choice,"bad frame",[](auto &w){ frame(w).original.push_back(1); });
    reject(choice,"bad continuation",[](auto &w){ frame(w).anchor=0; });
    reject(choice,"bad continuation",[](auto &w){ frame(w).anchor=frame(w).parent+1; });
    reject(choice,"bad continuation",[](auto &w){ frame(w).parent=0; });
    reject(choice,"bad continuation",[](auto &w){ frame(w).parent=w.journal.size()+1; });
    reject(choice,"bad instruction",[](auto &w){ frame(w).pc=99; });
    reject(choice,"bad instruction",[](auto &w){ frame(w).pc=0; });
    reject(optional,"bad continuation",[](auto &w){ frame(w).phase=3; });
    reject(optional,"bad rule",[](auto &w){ ++frame(w).rule; });
    reject(optional,"bad rule",[](auto &w){ frame(w).pc=0; });
    reject(optional,"bad rule",[](auto &w){ frame(w).pc=99; });
}

static void resume(st_session *s, int value, bool decline=false) {
    auto copy=restore(s);
    st_offer q{};
    expect(st_pending(copy.get(),1,&q) && q.id,"missing offer");
    int32_t out;
    if (decline) expect(st_decline(copy.get(),q.revision,1,q.id,&out),"decline");
    else expect(st_answer(copy.get(),q.revision,1,q.id,value,&out) && out==value,"answer");
    expect(st_pending(copy.get(),1,&q) && !q.id,"unresolved offer");
    Session replay(st_replay(copy.get(),0),st_close);
    expect(replay && save(replay.get())==save(copy.get()),"resumed replay");
}

int main(int argc,char **argv) {
    auto base=fixture();
    auto s=base.get();
    auto choice=ask(s,"Choose");
    auto counted=ask(s,"Counted");
    auto number=ask(s,"Number");
    auto optional=ask(s,"Optional");
    if (argc==1) {
        catalog_identity();
        archive_pages();
        packed_checkpoints();
        resume(counted.get(),0);
        resume(choice.get(),2);
        resume(number.get(),3);
        resume(optional.get(),0);
        resume(optional.get(),0,true);
        return 0;
    }
    expect(argc==2 && Name(argv[1])=="--inconsistent","unexpected arguments");
    expect(!st_restore(s,nullptr,24) && Name(st_error())=="invalid checkpoint size","null data");
    expect(!st_restore(s,"",64*1024*1024+1) && Name(st_error())=="invalid checkpoint size","size limit");
    partial_collections();
    collection_retry();
    invalid_publications();
    contradictory_proposals();
    request_authority();
    replay_integrity();
    queue_integrity();
    retention_faults();
    packed_limits();
    damaged_repetition(counted.get());
    stream_errors(s);
    list_counts(s);
    history(s);
    pending_work(s);
    requests(choice.get(),number.get(),optional.get());
    frames(choice.get(),optional.get());
}
