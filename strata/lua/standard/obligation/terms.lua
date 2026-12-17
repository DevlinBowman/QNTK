-- Compile live balance checks and edits from the same terms. Transfer and
-- repricing operate only on the outstanding part of the original commitment.
local a=require("lua.author")
local D=require("lua.standard.definition")
local receipt,to,amount=a.arg("receipt"),a.arg("to"),a.arg("amount")
local function active(name) return a.invoke(name..".active",receipt) end

local function transfer(name,book,spec)
    local args="receipt:event to:ref"
    local prior,due=book.get("obligor"),book.get("balance")
    local permitted=a.both(a.lt(0,due),a.negate(a.eq(prior,a.id(to))))
    if book.holds then permitted=a.both(permitted,a.negate(a.lt(book.holds.available(to),due))) end
    return {
        {kind="query",name=name..".transfer.allowed",params=args,result="bool",body={
            a.let("ok",false),
            a.when(active(name),{
                book.load(),a.when(permitted,{a.assign("ok",spec.accept(to,receipt))}),
            }),
            a.finish(a.var("ok")),
        }},
        D.procedure(name..".transfer",args,{
            a.guard(a.invoke(name..".transfer.allowed",receipt,to),"ineligible obligor"),
            book.load(),a.let("previous",prior),
            book.release(prior,due),book.reserve(to,due),
            book.set("obligor",a.id(to)),
            a.emit(name..".transferred",receipt,a.var("previous"),a.id(to),due),
        }),
    }
end

local function adjust(name,book,spec)
    local args="receipt:event amount:int"
    local who,due=book.get("obligor"),book.get("balance")
    local unit=a.recover(who)
    local limit=a.sub(2147483647,book.get("paid"))
    if book.holds then limit=a.min(limit,a.add(book.holds.available(unit),due)) end
    local valid=a.between(amount,0,limit)
    local test={a.assign("ok",valid)}
    if spec.adjust then
        test[#test+1]=a.when(a.var("ok"),{a.assign("ok",spec.adjust(unit,receipt,due,amount))})
    end
    return {
        {kind="query",name=name..".adjust.allowed",params=args,result="bool",body={
            a.let("ok",false),
            a.when(active(name),{
                book.load(),a.when(a.exists(who),test),
            }),
            a.finish(a.var("ok")),
        }},
        D.procedure(name..".adjust",args,{
            a.guard(a.invoke(name..".adjust.allowed",receipt,amount),"invalid obligation adjustment"),
            book.load(),a.let("previous",due),
            book.release(who,due),book.reserve(unit,amount),
            book.set("balance",amount),
            a.emit(name..".adjusted",receipt,who,a.var("previous"),amount),
        }),
    }
end

local function payable(name,book,spec)
    local who,due=book.get("obligor"),book.get("balance")
    return {kind="query",name=name..".payable",params="receipt:event",result="bool",body={
        a.let("ok",false),
        a.when(active(name),{
            book.load(),a.assign("ok",a.eq(due,0)),
            a.when(a.both(a.lt(0,due),a.exists(who)),{
                a.assign("ok",spec.accept(a.recover(who),receipt)),
            }),
        }),
        a.finish(a.var("ok")),
    }}
end

return function(name,book,spec)
    local opening="payer:ref amount:int paid:int"
    local payer,paid=a.arg("payer"),a.arg("paid")
    local allowed=a.both(a.lt(0,amount),a.between(paid,0,amount))
    if book.holds then allowed=a.both(allowed,a.negate(a.lt(book.holds.available(payer),amount))) end
    local defs={
        payable(name,book,spec),
        D.query(name..".open.allowed",opening,"bool",allowed),
        D.guarded_query(name..".active","receipt:event","bool",a.negate(a.eq(receipt,a.opening())),
            a.eq(a.count(book.find(receipt)),1),false),
        D.guarded_query(name..".balance","receipt:event","int",active(name),
            a.get(a.nth(book.find(receipt),1),name..".balance"),0),
        D.fact(name..".transferred","receipt:event previous:id to:id balance:int"),
        D.fact(name..".adjusted","receipt:event obligor:id previous:int balance:int"),
    }
    for _,builder in ipairs({transfer,adjust}) do
        for _,def in ipairs(builder(name,book,spec)) do defs[#defs+1]=def end
    end
    return {definitions=defs}
end
