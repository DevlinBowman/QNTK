// Produce inconsistent but checksummed snapshots by changing one fact in a fork.
// Only the fixture touches internal state. Serialization and restore use the public API.
#pragma once
#include "api/boundary.hpp"
#include <cstdlib>
#include <cstring>
#include <string_view>
#include <iostream>
#include <iterator>

using namespace strata;
using Session = std::unique_ptr<st_session, decltype(&st_close)>;

static void expect(bool ok, const char *what) {
    if (!ok) {
        std::cerr << what << " (" << st_error() << ")\n";
        std::exit(1);
    }
}

static Session fixture(bool compact=false,bool published=false) {
    std::unique_ptr<st_game, decltype(&st_destroy)> g(st_create(), st_destroy);
    expect(g && st_entity(g.get(),1) && st_entity(g.get(),2), "entities");
    const st_code start[]={{"publication"},{"emit","Marker"},{"end"},{"drop"},{"emit","Marker"},{"actor"},{"enqueue","Job"},{"return"}};
    const st_code cancel[]={{"cancel"},{"return"}};
    const st_code choose[]={{"actor"},{"entities"},{"offer","item"},{"return"}};
    const st_code number[]={{"actor"},{"int"},{"int",nullptr,nullptr,3},{"prompt","value"},{"return"}};
    const st_code loop[]={{"int",nullptr,nullptr,1},{"times"},{"actor"},{"int"},{"int",nullptr,nullptr,3},
                          {"prompt","value"},{"drop"},{"end"},{"return"}};
    const st_code empty[]={{"return"}};
    const st_code optional[]={{"actor"},{"int"},{"int"},{"prompt","maybe"},{"provided","n"},{"end"}};
    auto define=[&](const char *kind,const char *name,const char *type,const auto &body) {
        expect(st_declare(g.get(),kind,name,"",type),name);
        expect(st_program(g.get(),"body",name,name,body,std::size(body)),name);
    };
    expect(st_declare(g.get(),"fact","Marker","","void"),"fact");
    define("procedure","Job","void",empty);
    define("command","Start","event",start);
    define("command","Cancel","void",cancel);
    define("command","Choose","id",choose);
    const st_code pass[]={{"ref",nullptr,nullptr,2},{"transfer"},{"return"}};
    define("interrupt","Pass","void",pass);
    define("interrupt","Interject","int",number);
    define("command","Counted","void",loop);
    define("command","Number","int",number);
    define("command","Optional","void",empty);
    expect(st_program(g.get(),"before","Ask","Optional",optional,std::size(optional)),"before");
    if (compact) expect(st_history(g.get(),"mode","replay",""),"compact fixture");
    if (compact) expect(st_history(g.get(),"collections",published ? "published" : "all",""),"collection fixture");
    Session s(st_open(g.get()),st_close);
    int32_t out;
    expect(s && st_submit(s.get(),0,1,"Start",nullptr,0,&out),"start");
    return s;
}

static Name save(st_session *s) {
    uint32_t n;
    expect(st_save(s,nullptr,0,&n),"size");
    Name data(n,'\0');
    expect(st_save(s,data.data(),n,&n),"save");
    return data;
}

static Session restore(st_session *s) {
    auto data=save(s);
    Session copy(st_restore(s,data.data(),data.size()),st_close);
    expect(copy && save(copy.get())==data,"round trip");
    return copy;
}

static int read_checkpoint(void *context, char *out, uint32_t n) {
    auto &input=*static_cast<std::string_view *>(context);
    if (input.size()<n) return 0;
    std::memcpy(out,input.data(),n);
    input.remove_prefix(n);
    return 1;
}

static void reject_bytes(st_session *s, const Name &bytes, const char *reason, const char *stream_reason=nullptr) {
    Session loaded(st_restore(s,bytes.data(),bytes.size()),st_close);
    expect(!loaded && Name(st_error())==reason,reason);
    std::string_view input(bytes);
    Session streamed(st_restore_stream(s,bytes.size(),read_checkpoint,&input),st_close);
    if (!stream_reason) stream_reason=reason;
    expect(!streamed && Name(st_error())==stream_reason,stream_reason);
}

template<class Change> static void reject(st_session *s,const char *reason,Change change) {
    auto before=save(s);
    Session fork(st_fork(s),st_close);
    expect(bool(fork),"fork");
    change(fork->value);
    reject_bytes(s,save(fork.get()),reason);
    expect(save(s)==before,"control changed");
}

