-- Compare what the chooser can see with what the very same rulebook
-- accepts and ultimately publishes. Never infer legality from a prompt.
local S=require("lua.standard")
local T=S.Targets
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local E=require("lua.strata")
local define=S.Symbols.define
local unit=define("Concept","Unit")
local action=define("Action","Send")
local group=define("Selector","Team",{result=unit})
local item=T.bind("item",group)
local one,two,three=a.ref(1),a.ref(2),a.ref(3)

local function build(spec,...)
    local graph=S.Symbols.catalog()
    spec.targets={item}
    spec.items=function() return a.list(two,three,two) end
    spec.apply={a.emit("Sent",item)}
    local send=T.command(graph,action,spec)
    return graph:compile(S.compose({entities={{id=1},{id=2},{id=3}},
        definitions={D.fact("Sent","who:ref")}},send,...))
end

local function verify(book,expected,delivered)
    local s=E.open(arg[1],book)
    local record=s:record("Targets",action.id)
    local before=s:save()
    C.list("offered",select(2,T.choices(s,1,record,{})),{expected})
    local batch=T.project(s,1,record,{},{{item=1},{item=2},{item=3}})
    for i=1,3 do
        local input={item=i}
        C.equal("probe",batch[i].ok,i==expected)
        C.equal("check",T.check(s,1,record,{},input).ok,i==expected)
        local branch=s:fork()
        C.equal("submission",T.submit(branch,1,record,{},input)~=nil,i==expected)
        if i==expected then
            C.equal("committed",C.only(C.recover(branch),"Sent").who,delivered)
        else
            C.unchanged("no replacement question",branch,before)
        end
    end
    C.unchanged("uncharged inspection",s,before)
    return s,record
end

local function admission()
    local book=build{accepts=function(_,_,candidate) return a.negate(a.eq(candidate,three)) end}
    local s,row=verify(book,2,2)
    assert(T.submit(s,1,row,{}))
    s=C.recover(s)
    local offer=s:pending(1)
    C.list("deferred offer",offer.choices,{2})
    local saved=s:save()
    assert(not s:answer(1,offer,3))
    C.unchanged("preserve prompt",s,saved)
    assert(s:answer(1,offer,2))
    C.equal("deferred receipt",C.only(C.recover(s),"Sent").who,2)
end
admission()

local function redirects()
    local original=build{}
    local function change(to)
        return R.redirect(original,action,"item",{replace={priority=1,
            where=a.eq(a.arg("item"),two),value=to}})
    end
    local s,row=verify(change(one),3,3)
    C.equal("full proposal required",row.direct,false)
    C.command(s,1,"Send.declare.play",{},"explicit inputs required")
    C.equal("raw preview",s:query(1,"Send.declare.allowed",{}),0)
    local shifted=E.open(arg[1],change(three))
    assert(T.submit(shifted,1,row,{},{item=2}))
    C.equal("amended target",C.only(shifted,"Sent").who,3)
    local other=E.open(arg[1],original)
    C.equal("original deferral",other:record("Targets",action.id).direct,true)
    C.list("original pool",select(2,T.choices(other,1,row,{})),{2,3})
end
redirects()

local function requirements()
    local rule=R.concept(unit,{where=function() return true end})
    local link=define("Relation","CanSend",{from=unit,to=unit})
    local relation=R.relation(link,{where=function(actor,subject) return a.either(a.both(a.eq(actor,one),a.eq(subject,two)),a.both(a.eq(actor,two),a.eq(subject,three))) end})
    local book=build({requires={
        {name="canSend",relation=link,origin=a.actor(),parameter="item",reason="wrong recipient"},
        {"other",a.negate(a.eq(item,a.actor()))},
    }},{definitions={rule,relation}})
    local s,row=verify(book,2,2)
    local verdict=T.check(s,1,row,{},{item=3})
    C.equal("authored reason",verdict.reason,"wrong recipient")
    C.equal("subject",verdict.parameter,"item")
    C.list("new actor",select(2,T.choices(s,2,row,{})),{3})
    C.equal("no bypass",T.check(s,1,row,{}).status,"incomplete")
end
requirements()

local function delayed()
    local function eligible(_,_,candidate) return a.get(candidate,"active") end
    local book=build({queued=true,accepts=eligible,invalid={a.emit("Lost")}},{
        fields={{"active","bool",true}},definitions={
            D.fact("Lost",""),D.command("Leave","who:ref",{a.set(a.arg("who"),"active",false)}),
            D.command("Run","",{a.resolve()}),
        },
    })
    local base=E.open(arg[1],book)
    local row=base:record("Targets",action.id)
    assert(T.submit(base,1,row,{},{item=2}))
    local work=C.only(base,"Declaration.pushed").work
    for _,leaving in ipairs({2,3}) do
        local s=base:fork()
        C.command(s,1,"Leave",{leaving})
        s=C.recover(s)
        local before=s:save()
        local state=S.Timing.inspectAdmission(s,1,row.admission,work)
        C.equal("live eligibility",state.state,leaving==2 and "blocked" or "pending")
        C.unchanged("inspected work",s,before)
        C.command(s,1,"Run",{})
        C.equal("executed",#s:events("Sent"),leaving==2 and 0 or 1)
        C.equal("invalidated",#s:events("Lost"),leaving==2 and 1 or 0)
        C.recover(s)
    end
end
delayed()

-- Publication can impose a presence rule after the command has been built.
-- A second, unrestricted route sharing the same selector stays independent.
local function published()
    local graph=S.Symbols.catalog()
    local required=define("Action","PresentOnly",{present={"item"}})
    local function route(owner)
        return T.command(graph,owner,{targets={item},items=function() return a.list(two,three) end,
            apply={a.emit("Sent",item)}})
    end
    local present=R.concept(unit,{where=function(subject) return a.eq(subject,two) end})
    local base=S.compose({entities={{id=1},{id=2},{id=3}},
        definitions={D.fact("Sent","who:ref"),present}},route(required),route(action))
    local book=R.publish(base,{present=unit})
    local redirected=R.redirect(book,required,"item",{Pass={priority=1,where=false,value=one}})
    local s=E.open(arg[1],graph:compile(redirected))
    local row=s:record("Targets",required.id)
    C.list("present targets",select(2,T.choices(s,1,row,{})),{2})
    C.equal("presence refusal",T.check(s,1,row,{},{item=3}).reason,"absent item")
    C.equal("no missing subject",T.check(s,1,row,{}).status,"incomplete")
    local other=s:record("Targets",action.id)
    C.equal("unrelated route still interactive",other.direct,true)
    C.list("unrelated population",select(2,T.choices(s,1,other,{})),{2,3})
    assert(T.submit(s,1,row,{},{item=2}))
    C.equal("published target",C.only(s,"Sent").who,2)
end
published()

-- A payment with no other target can itself complete the proposal. Its
-- optional reference must satisfy the same guard before spending it.
local function payment()
    local graph=S.Symbols.catalog()
    local fee=S.Payment.Cost("Ticket",{
        product=unit,candidates=function() return a.lookup("usable",true) end,
        debit=function(_,id) return {a.set(id,"usable",false)} end,
    })
    local ticket=fee("ticket")
    local send=T.command(graph,action,{costs={ticket},requires={
        {"eligible",a.eq(a.arg("ticket"),a.some_ref(two)),reason="wrong ticket"},
    },apply={a.emit("Sent",ticket.product)}})
    local book=graph:compile(S.compose({
        entities={{id=1},{id=2,usable=true},{id=3,usable=true}},
        fields={{"usable","bool",false}},definitions={D.fact("Sent","who:ref")},
    },send))
    local s=E.open(arg[1],book)
    local row=s:record("Targets",action.id)
    C.list("approved tickets",select(2,T.choices(s,1,row,{})),{2})
    local saved=s:save()
    assert(not T.submit(s,1,row,{},{ticket=3}))
    C.unchanged("unconsumed ticket",s,saved)
    assert(T.submit(s,1,row,{},{ticket=2}))
    C.equal("paid subject",C.only(C.recover(s),"Sent").who,2)
    C.equal("retained other ticket",s:get(3,"usable"),1)
end
payment()

local gate=define("Permission","Permit")
local gated=build({requires={{"approved",permission=gate}}},R.permission(gate,"item:ref"))
verify(R.extend(gated,gate,{OnlyThree={priority=1,where=a.eq(a.arg("item"),three)}}),3,3)
