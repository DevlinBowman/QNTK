-- A direct read names its source and subject before lowering. Keep both
-- in the ordinary instruction operands so copies cannot drift from the read.
local node=require("lua.authoring.instructions").node
local Symbol=require("lua.symbol")
local signature=require("lua.inputs").signature
local pack=require("lua.authoring.arguments").pack
local M={}

function M.field(subject,field)
    return node("get",field,{subject})
end

function M.subjectQuery(query)
    if not Symbol.is(query,"Query") or type(query.params)~="string" then return false end
    local parameters=signature(query.params)
    local _,kind=parameters()
    return kind=="ref" and parameters()==nil
end

function M.invoke(name,...)
    local inputs=pack("a.invoke inputs",...)
    return node("call",name,inputs)
end

-- Use the instruction itself. Extra tags on a read become part of
-- authored records and change checkpoint identity for unchanged games.
function M.address(read)
    if type(read)~="table" or type(read.inputs)~="table" or #read.inputs~=1 then return end
    if read.op=="get" then return "Field",read.name,read.inputs[1] end
    if read.op=="call" and M.subjectQuery(read.name) then
        return "Query",read.name,read.inputs[1]
    end
end

return M
