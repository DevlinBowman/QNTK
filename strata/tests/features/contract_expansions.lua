-- Check the same expansion boundary with a non-card producer. Local
-- annotations stay editable while operation and binding identity survive.
local S=require("lua.standard.symbols")
local C=require("tests.contracts.check")
local person=S.define("Concept","Customer")
local award=S.define("Operation","Credit")
local record,check=S.expansions("reward",function(row)
    return {operation=row.operation,inputs=row.inputs}
end)
local customer=S.binding("buyer",person)
local function reward()
    return record({operation=award,inputs={customer,{amount=4}}})
end
local row=reward()
row.title="Loyalty points"
assert(check(row))
assert(not check({operation=award,inputs=row.inputs}))
row.operation=S.define("Operation","Credit")
C.rejects("reward.operation",check,row)
row=reward()
row.inputs[1]=S.binding("buyer",person)
C.rejects("reward.inputs.1",check,row)
row=reward()
row.inputs[2].amount=5
C.rejects("reward.inputs.2.amount",check,row)
row=reward()
row.inputs[3]=true
C.rejects("reward.inputs.3",check,row)
assert(check(reward()))
