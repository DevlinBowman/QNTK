-- Revalidate an ordered selection on one pending occurrence before changing it.
-- The host supplies procedure bindings, authorization and live selector rules.
local a=require("lua.author")
local D=require("lua.standard.definition")
local collections=require("lua.standard.collections")
local sequence=require("lua.sequence")
local M={}
local work,from,to=a.arg("work"),a.arg("from"),a.arg("to")
local params="work:event from:ref to:ref"
local targets=a.arg("targets")

local function validator(entry)
    if not entry.plan then return assert(entry.valid,"missing target validation") end
    assert(not entry.valid and not entry.field,"target plan already supplies field and validation")
    return function(_,values,read,controller)
        local valid,complete=entry.plan:recheck(read,controller,values)
        return a.both(complete,valid)
    end
end

local function register(book,name,entry)
    local key,proc,field=entry.key,assert(entry.proc),entry.plan and "targets" or assert(entry.field)
    assert(type(key)=="number" and key>0 and key%1==0,"expected positive binding key")
    local function add(kind,definition)
        book.definitions[#book.definitions+1]=definition
        book.routes[#book.routes+1]=D.route(name.."."..kind,key,definition.name)
    end
    local prefix=name.."."..key
    local function read(slot) return a.pending_at(work,proc,slot) end
    add("read",D.guarded_query(prefix..".read","work:event","list",a.matching_at(work,proc),read(field),a.empty()))
    local valid=validator(entry)(work,targets,read,a.owner_at(work))
    local store={a.retarget_at(work,proc,field,targets)}
    -- A selector can refresh captured evidence when a replacement is
    -- accepted. Validate retained subjects before replacing that evidence.
    for _,capture in ipairs(entry.plan and entry.plan.captures or {}) do
        if capture.onRetarget then
            local before=read(field)
            local item=a.var("retained")
            local keep=capture.onRetarget(item,read(capture.name))
            local stale=a.both(a.contains(before,item),a.negate(keep))
            valid=a.both(valid,a.eq(a.count(a.filter(targets,"retained",stale)),0))
            store[#store+1]=a.retarget_at(work,proc,capture.name,capture.value)
        end
    end
    add("validate",D.guarded_query(prefix..".validate","work:event targets:list","bool",
        collections.allLive(targets),valid,false))
    add("store",D.procedure(prefix..".store","work:event targets:list",store))
end

local function current(name,key)
    return {kind="query",name=name..".current",params="work:event",result="list",body={
        a.let("current",a.empty()),
        a.when(a.has_work(work),{
            a.let("key",key),
            a.when(a.routed(name..".read",a.var("key")),{
                a.assign("current",a.dispatch(name..".read",a.var("key"),work)),
            }),
        }),
        a.finish(a.var("current")),
    }}
end

local function substitute(name)
    local slot=a.var("slot")
    local after=a.var("after")
    return {kind="query",name=name..".substitute",params="targets:list from:ref to:ref",result="list",body={
        a.let("after",a.empty()),
        a.each(targets,"slot",{
            a.let("value",slot),
            a.when(a.eq(slot,from),{a.assign("value",to)}),
            a.assign("after",a.append(after,a.var("value"))),
        }),
        a.finish(after),
    }}
end

local function action(name,spec,key,receipt,reference)
    local R=require("lua.standard.rulebook")
    local current=a.invoke(name..".current",work)
    local proposed=a.invoke(name..".substitute",current,from,to)
    local cause=a.work_of(a.anchor())
    local authority=assert(spec.authorized,"missing retarget authority")(cause,work,from,to)
    local checks={
        {"pending",a.has_work(work),parameter="work",reason="expected pending work"},
        {"authority",authority,reason="unauthorized retarget"},
    }
    for _,test in ipairs(sequence(spec.requires or {},"requirements")) do checks[#checks+1]=test end
    checks[#checks+1]={"selected",a.contains(current,from),parameter="from",reason="missing target"}
    checks[#checks+1]={"replacement",a.negate(a.eq(from,to)),parameter="to",reason="unchanged target"}
    if spec.distinct then
        checks[#checks+1]={"distinct",a.negate(a.contains(current,to)),parameter="to",reason="duplicate target"}
    end
    local valid=a.dispatch(name..".validate",key,work,proposed)
    checks[#checks+1]={"legal",valid,parameter="to",reason="illegal replacement target"}
    return R.action(reference,{params=params,requires=checks,settle=spec.settle,public=spec.public,apply={
        a.let("before",current),
        a.let("after",a.invoke(name..".substitute",a.var("before"),from,to)),
        a.dispatch(name..".store",key,work,a.var("after")),
        a.emit(receipt,work,from,to,a.var("before"),a.var("after"),cause,a.owner_at(work)),
    }})
end

-- A search reports current membership only. Reassignment still needs
-- authorization and complete live validation on the requested occurrence.
local function search(defs,name,query)
    local slots=a.var("slots")
    local predicate=name..".targetsOnly"
    defs[#defs+1]={kind="query",name=predicate,params=params,result="bool",body={
        a.let("slots",a.invoke(name..".current",work)),
        a.finish(a.both(a.contains(slots,from),a.negate(a.contains(slots,to)))),
    }}
    local matches=a.invoke(predicate,a.var("entry"),from,to)
    defs[#defs+1]=D.export(D.query(query,"from:ref to:ref","event_list",a.filter(a.work_items(),"entry",matches)))
end

function M.define(reference,spec)
    local name=require("lua.symbol").name(reference,"Action")
    local key=assert(spec.key,"missing retarget binding")(work)
    local receipt=spec.receipt or name..".changed"
    local book={definitions={
        current(name,key),substitute(name),
        D.fact(receipt,params.." before:list after:list cause:event controller:ref"),
        D.query(name..".count","work:event","int",a.count_by(receipt,"work",work)),
        D.query(name..".change","work:event index:int","event",a.history_by(receipt,"work",work,a.arg("index"))),
    },routes={},records={Retarget={[name]={receipt=receipt,distinct=spec.distinct or false}}}}
    for _,entry in ipairs(sequence(spec.entries,"target bindings")) do register(book,name,entry) end
    -- Admission can ask if a subject is targeted before a replacement
    -- has been chosen. Retargeting still rechecks the full proposed list.
    if spec.targeting then
        local selected=a.invoke(name..".current",a.var("entry"))
        local matches=a.filter(a.work_items(),"entry",a.contains(selected,from))
        local query=D.query(spec.targeting,"from:ref","event_list",matches)
        table.insert(book.definitions,D.export(query))
        book.records.Retarget[name].targeting=require("lua.symbol").name(spec.targeting,"Query")
    end
    if spec.search then
        search(book.definitions,name,spec.search)
        book.records.Retarget[name].search=require("lua.symbol").name(spec.search,"Query")
    end
    assert(#book.routes>0,"expected target bindings")
    return D.compose(book,action(name,spec,key,receipt,reference))
end

function M.changes(s,actor,reference,occurrence)
    local name=require("lua.symbol").name(reference,"Action")
    local rows={}
    local count=s:query(actor,name..".count",{occurrence})
    for i=1,count do
        local receipt=s:query(actor,name..".change",{occurrence,count-i+1})
        local args=s:inputsAt(receipt)
        rows[i]={receipt=receipt,work=args.work,from=args.from,to=args.to,before=s:items(args.before),
            after=s:items(args.after),cause=args.cause,controller=args.controller}
    end
    return rows
end
return require("lua.authoring.arguments").exports("S.Selection.Retarget.",M)
