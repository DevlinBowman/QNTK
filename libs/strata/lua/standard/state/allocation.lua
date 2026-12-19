-- Keep a spendable account total and debit only its live credit lots in the
-- declared order. Each allocation links back to the exact earning occurrence.
local a=require("lua.author")
local D=require("lua.standard.definition")
local owner,amount=a.arg("account"),a.arg("amount")
local lot,line=a.var("lot"),a.var("line")
local receipt=a.arg("receipt")
local obligation=a.arg("obligation")

local function credit(name)
    local total=name..".total"
    return D.procedure(name..".credit","account:ref amount:int source:event",{
        a.guard(a.lt(0,amount),"invalid credit"),
        a.let("lot",a.create()),
        a.set(lot,name..".account",owner),
        a.set(lot,name..".remaining",amount),
        a.set(lot,name..".source",a.arg("source")),
        a.set(lot,name..".unspent",true),
        a.set(owner,total,a.add(a.get(owner,total),amount)),
    },"ref",lot)
end

local function allocate(name,newest)
    local left,n=a.var("left"),a.var("n")
    local available=a.get(lot,name..".remaining")
    local index,lots=a.var("index"),a.var("lots")
    return {
        a.let("lots",a.lookup_pair(name..".account",owner,name..".unspent",true)),
        a.let("index",newest and a.count(lots) or 1),
        a.let("left",amount),
        a.stabilize(65536,{
            a.let("lot",a.nth(lots,index)),
            a.let("n",a.min(available,left)),
            a.let("line",a.create()),
            a.set(line,name..".receipt",a.anchor()),
            a.set(line,name..".obligation",obligation),
            a.set(line,name..".lot",lot),
            a.set(line,name..".units",n),
            a.set(lot,name..".remaining",a.sub(available,n)),
            a.when(a.eq(available,0),{a.set(lot,name..".unspent",false)}),
            a.assign("left",a.sub(left,n)),
            a.assign("index",a.add(index,newest and -1 or 1)),
        },a.lt(0,left)),
    }
end

local function debit(name,newest)
    local body={
        a.guard(a.lt(0,amount),"invalid debit"),
        a.guard(a.invoke(name..".debit.allowed",owner,amount),"insufficient funds"),
        a.set(owner,name..".total",a.sub(a.get(owner,name..".total"),amount)),
        unpack(allocate(name,newest)),
    }
    body[#body+1]=a.together({
        a.each(a.lookup(name..".receipt",a.anchor()),"line",{
            a.emit(name..".spent",a.anchor(),owner,a.get(line,name..".units"),
                a.get(a.get(line,name..".lot"),name..".source"),obligation),
        }),
    })
    return D.procedure(name..".charge","account:ref amount:int obligation:event",body,"event",a.anchor())
end

local function reverse(name)
    local account,units=a.get(lot,name..".account"),a.get(line,name..".units")
    local total=name..".total"
    return D.procedure(name..".restore","receipt:event obligation:event",{
        a.guard(a.negate(a.eq(receipt,a.opening())),"missing debit"),
        a.let("lines",a.lookup(name..".receipt",receipt)),
        a.guard(a.lt(0,a.count(a.var("lines"))),"inactive debit"),
        a.each(a.var("lines"),"line",{
            a.guard(a.eq(a.get(line,name..".obligation"),obligation),"debit belongs to another commitment"),
            a.let("lot",a.get(line,name..".lot")),
            a.set(lot,name..".remaining",a.add(a.get(lot,name..".remaining"),units)),
            a.set(lot,name..".unspent",true),
            a.set(account,total,a.add(a.get(account,total),units)),
            a.retire(line),
        }),
        a.emit(name..".reversed",receipt),
    })
end

-- Return the exact spent fact rather than just its source. Restrict reads
-- to this debit, including after a later reversal has retired the live lines.
local function select_line(name,query,spec)
    local fact=name..".spent"
    local order=spec.order or "first"
    assert(order=="first" or order=="last","invalid allocation selection")
    local count=a.var("matches")
    local function arg(key) return a.event_arg(fact,line,key) end
    local eligible=spec.where(arg("source"),arg("amount"),arg("account"),line)
    local ordinal,chosen=a.var("ordinal"),a.var("chosen")
    return {kind="query",name=query,params="receipt:event",result="event",body={
        a.let("matches",a.count_by(fact,"receipt",receipt)),
        a.let("ordinal",order=="first" and count or 1),
        a.let("chosen",a.opening()),
        a.times(count,{a.when(a.eq(chosen,a.opening()),{
            a.let("line",a.history_by(fact,"receipt",receipt,ordinal)),
            a.when(eligible,{a.assign("chosen",line)}),
            a.assign("ordinal",a.add(ordinal,order=="first" and -1 or 1)),
        })}),
        a.finish(chosen),
    }}
end

-- Only the obligation coordinator may move a hold. The same account can back
-- several obligation types, while an ordinary debit sees only its free funds.
local function holds(name,available)
    local held=name..".held"
    return {
        operation=name..".debit",
        available=available,
        reserve=function(who,n) return a.set(who,held,a.add(a.get(who,held),n)) end,
        release=function(who,n) return a.set(who,held,a.sub(a.get(who,held),n)) end,
        debit=function(who,n,key)
            return {a.let("charge",a.invoke(name..".charge",who,n,key))},a.var("charge")
        end,
        compensate=function(_,_,key,charge) return {a.invoke(name..".restore",charge,key)} end,
    }
end

local function construct(name,default,spec)
    local order=spec and spec.order or "oldest"
    assert(order=="oldest" or order=="newest","unknown allocation order")
    local total,held=a.get(owner,name..".total"),a.get(owner,name..".held")
    local available=a.sub(total,held)
    local query=require("lua.symbol").define("Query",name..".available",{
        params="account:ref",returns="int",balanceField=name..".total",
    })
    return {
        holds=holds(name,query),
        select=function(query,policy) return select_line(name,query,policy) end,
        records={Allocation={[name]={order=order,available=query.name,spent=name..".spent"}}},
        fields={{name..".account","ref",default},{name..".remaining","int",0},{name..".source","event",0},
            {name..".receipt","event",0},{name..".lot","ref",default},{name..".units","int",0},
            {name..".obligation","event",0},{name..".unspent","bool",false},
            {name..".total","int",0},{name..".held","int",0}},
        definitions={
            D.fact(name..".spent","receipt:event account:ref amount:int source:event obligation:event"),
            D.fact(name..".reversed","receipt:event"),
            D.query(name..".balance","account:ref","int",total),
            D.query(name..".reserved","account:ref","int",held),
            D.query(query,query.params,query.returns,available),
            D.query(name..".debit.allowed","account:ref amount:int","bool",a.between(amount,1,available)),
            D.procedure(name..".debit","account:ref amount:int",{},"event",
                a.invoke(name..".charge",owner,amount,a.opening())),
            D.procedure(name..".reverse","receipt:event",{a.invoke(name..".restore",receipt,a.opening())}),
            credit(name),debit(name,order=="newest"),reverse(name),
        },
    }
end
return require("lua.authoring.arguments").call("S.Allocation",construct)
