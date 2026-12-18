-- Index the lifecycle by the original commitment handle. A host can explain
-- transfers, price changes and both debits after the live entry is gone.
local a=require("lua.author")
local D=require("lua.standard.definition")
local M={}

function M.library(name)
    local defs,record={},{}
    for _,kind in ipairs({"opened","adjusted","transferred","settled","released"}) do
        local query=name..".byReceipt."..kind
        record[kind]=query
        defs[#defs+1]=D.query(query,"receipt:event ordinal:int","event",
            a.history_by(name.."."..kind,"receipt",a.arg("receipt"),a.arg("ordinal")))
    end
    return {records={Obligation={[name]=record}},definitions=defs}
end

local function changes(s,result,read)
    local edits={}
    for _,kind in ipairs({"adjusted","transferred"}) do
        local i=1
        local event,row=read(kind,i)
        while row do
            edits[#edits+1]={kind=kind,event=event,obligor=row.obligor or row.to,
                previous=row.previous,balance=row.balance}
            i=i+1
            event,row=read(kind,i)
        end
    end
    table.sort(edits,function(x,y) return s:position(x.event)<s:position(y.event) end)
    for _,edit in ipairs(edits) do result.obligor,result.balance=edit.obligor,edit.balance end
    result.changes=edits
end

function M.inspect(s,actor,name,receipt)
    local record=s:record("Obligation",name)
    local function read(kind,ordinal)
        local event=s:query(actor,record[kind],{receipt,ordinal or 1})
        if event~=0 then return event,s:inputsAt(event,name.."."..kind) end
    end
    local opening,row=read("opened")
    if not row then return nil end
    local result={receipt=receipt,opened=opening,payer=row.payer,obligor=row.payer,
        amount=row.amount,paid=row.paid,debit=row.debit,balance=row.amount-row.paid}
    changes(s,result,read)
    local final,settled=read("settled")
    local release=read("released")
    if final or release then
        result.status=final and "settled" or "released"
        result.completion=final or release
        result.finalDebit=settled and settled.debit or 0
        result.charged=settled and settled.amount+result.paid or 0
        result.balance=0
    else
        result.status=s:query(actor,name..".active",{receipt})==1 and "active" or "settling"
    end
    return result
end
return M
