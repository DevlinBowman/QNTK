// Fail one allocation at a time during a queue edit or recovery of a suspended transfer.
// This executable owns its allocator. No fault hook is installed in the library.
#include "checkpoint/fixture.hpp"
#include "checkpoint/pending_transfer.hpp"
#include <new>

namespace {
size_t countdown=0;
bool injected=false;
}

void *operator new(size_t n) {
    if (countdown && !--countdown) {
        injected=true;
        throw std::bad_alloc();
    }
    if (void *p=std::malloc(n ? n : 1)) return p;
    throw std::bad_alloc();
}
void operator delete(void *p) noexcept { std::free(p); }
void operator delete(void *p,size_t) noexcept { std::free(p); }

static Session setup(st_event &work) {
    std::unique_ptr<st_game,decltype(&st_destroy)> g(st_create(),st_destroy);
    expect(g && st_entity(g.get(),1) && st_entity(g.get(),2),"entities");
    const st_code queue[]={{"actor"},{"enqueue","Job"},{"return"}};
    const st_code transfer[]={{"actor"},{"handoff"},{"return"}};
    const st_code stop[]={{"actor"},{"handoff"},{"actor"},{"handoff"},{"cancel"},{"return"}};
    const st_code job[]={{"return"}};
    auto define=[&](const char *kind,const char *name,const char *type,const auto &body) {
        expect(st_declare(g.get(),kind,name,"",type),name);
        expect(st_program(g.get(),"body",name,name,body,std::size(body)),name);
    };
    define("procedure","Job","void",job);
    define("command","Queue","event",queue);
    define("command","Transfer","void",transfer);
    define("command","Stop","void",stop);
    Session s(st_open(g.get()),st_close);
    expect(s && st_submit(s.get(),0,1,"Queue",nullptr,0,&work),"queue");
    return s;
}

static void authority(st_session *s,st_event work,int owner,unsigned changes,bool pending=true) {
    // Never enter a lookup that would read the tail of an empty history.
    for (auto &bucket:s->value.handoffs) expect(!bucket.second.empty(),"empty handoff history");
    st_work_control_info control{};
    expect(st_work_control(s,work,0,&control),"control");
    expect(control.initial==1 && control.controller==owner && control.count==changes,"authority");
    st_work_progress state{};
    expect(st_work_state(s,work,&state),"work state");
    expect(Name(state.status)==(pending ? "pending" : "cancelled"),"work disposition");
    if (!pending) return;
    st_work_info item{};
    expect(st_work(s,work,&item,nullptr,0) && item.controller==owner,"queued owner");
}

template<class Submit>
static bool attempt(Session &s,Submit submit,size_t nth) {
    injected=false;
    countdown=nth;
    bool success=submit(s);
    countdown=0;
    expect(success!=injected,"allocation failure status");
    return success;
}

template<class Submit,class Verify>
static Name sweep(const char *name,st_session *base,Submit submit,Verify verify) {
    verify(base,false);
    const auto before=save(base);
    Session control(st_fork(base),st_close);
    expect(control && attempt(control,submit,0),"clean control");
    verify(control.get(),true);
    const auto after=save(control.get());
    for (size_t nth=1;;++nth) {
        Session branch(st_fork(base),st_close);
        expect(bool(branch),"fork");
        bool success=attempt(branch,submit,nth);
        if (!success) {
            expect(save(branch.get())==before,"rollback");
            verify(branch.get(),false);
            expect(attempt(branch,submit,0),"retry");
        }
        verify(branch.get(),true);
        expect(save(branch.get())==after && save(base)==before,"retry and fork isolation");
        if (success) {
            expect(nth>1,"allocator inactive");
            std::cout << name << " " << nth-1 << " allocation failures recovered\n";
            return after;
        }
    }
}

static void exercise(const char *command,unsigned changes,bool pending) {
    st_event work;
    auto base=setup(work);
    sweep(command,base.get(),[&](Session &s) {
        int32_t out;
        return st_submit(s.get(),1,2,command,nullptr,0,&out);
    },[&](auto *s,bool done) {
        expect(st_revision(s)==(done ? 2u : 1u),"revision");
        authority(s,work,done ? 2 : 1,done ? changes : 0,!done || pending);
    });
}

static void resume_transfer() {
    st_event work;
    st_offer request{};
    auto base=paused_transfer::setup(work,request);
    auto answer=[&](st_session *s) {
        int32_t out;
        return st_answer(s,request.revision,2,request.id,1,&out);
    };
    auto verify=[&](auto *s,bool done) { paused_transfer::verify(s,work,request,done); };
    auto expected=sweep("Resume",base.get(),[&](Session &s) { return answer(s.get()); },verify);

    const auto bytes=save(base.get());
    auto recover=[&](const char *name,auto rebuild) {
        sweep(name,base.get(),[&](Session &s) {
            auto copy=rebuild(s.get());
            if (copy) s.reset(copy);
            return copy!=nullptr;
        },[&](auto *s,bool recovered) {
            verify(s,false);
            if (!recovered) return;
            expect(save(s)==bytes,"recovered pause");
            expect(answer(s),"answer after recovery");
            verify(s,true);
            expect(save(s)==expected,"recovered play diverged");
        });
    };
    recover("Restore",[&](auto *s) { return st_restore(s,bytes.data(),bytes.size()); });
    recover("Replay",[](auto *s) { return st_replay(s,0); });
}

int main() {
    exercise("Transfer",1,true);
    exercise("Stop",2,false);
    resume_transfer();
}
