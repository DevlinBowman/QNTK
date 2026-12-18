-- Check the actual program stream against each application slot. Rebuild
-- the outstanding obligations independently on every book publication.
local diagnostic=require("lua.authoring.diagnostic")
local source=require("lua.symbol.application")
local verified=require("lua.standard.symbols.fields").verified
local M={}

-- Scalar read paths already come from the application binder. Multiple
-- operands may use one slot, including through an adjustment.
local function operands(pending,wanted,owner,app,origin)
    for key,reads in pairs(app.reads or {}) do
        local field={origin=origin,key=key,path=owner.id.."."..app.site.."."..key}
        for _,path in ipairs(reads) do wanted[path]=field end
        pending.missing[field]=true
    end
end

-- A builder may return several parts. Only installed instructions count.
-- Rebuild this check per publication, including after a catalog transform.
function M.pending(graph)
    local pending={missing={}}
    for owner,bindings in pairs(graph.expansions or {}) do
        local wanted={}
        local node=graph.nodes[owner.id]
        for _,binding in pairs(bindings) do
            local origin=binding.fields and source.at(node,binding.application)
            if binding.executable then
                operands(pending,wanted,owner,node.applications[binding.application],origin)
            end
            for _,field in ipairs(binding.fields or {}) do
                local input={origin=origin,key=field.key,path=field.path,output=field.output}
                wanted[field.index]=input
                pending.missing[input]=true
            end
        end
        if next(wanted) then pending[owner]=wanted end
    end
    return pending
end

local function lookup(pending,ref)
    local wanted=pending[ref.owner]
    return wanted and wanted[ref.index]
end

-- A changed token may claim a different slot. Only the recorded proof
-- can identify the producer of the instruction that failed verification.
local function verifier(pending)
    return function(original,problem)
        for _,ref in ipairs(original.applicationFields) do
            local field=lookup(pending,ref)
            if field then diagnostic.reject("publish",field.origin,problem,field.key) end
        end
    end
end

-- The compact body must retain the same field uses as its full program.
-- Reusing an unrelated program's instruction cannot satisfy this check.
function M.consume(pending,token,required,compact)
    pending.onChange=pending.onChange or verifier(pending)
    assert(verified(token,nil,pending.onChange),"unverified declaration instruction")
    required=required or {}
    for _,ref in ipairs(token.applicationFields) do
        local field=lookup(pending,ref)
        assert(field,"foreign declaration input on "..ref.owner.id)
        if compact then
            if required[field]==nil then
                diagnostic.reject("publish",field.origin,"unexpected compact use of "..field.path,field.key)
            end
            required[field]=false
        else
            pending.missing[field]=nil
            required[field]=true
        end
    end
    return required
end

function M.finish(required,label)
    local first
    for field,missing in pairs(required) do
        if missing and (not first or first.output and not field.output
            or field.output==first.output and field.path<first.path) then first=field end
    end
    if first and first.output then
        diagnostic.reject("publish",first.origin,"discarded executable output in "..label,first.key)
    elseif first then
        diagnostic.reject("publish",first.origin,"missing executable use of "..first.path.." in "..label,first.key)
    end
end

return M
