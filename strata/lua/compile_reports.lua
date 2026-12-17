-- Translate catalog evidence back to authored requirements and show the dependency a developer can supply.
local M={}
local diagnostic=require("lua.authoring.diagnostic")
local application=require("lua.symbol.application")

local hints={
    ["history.lifetime_conflict"]="Read the retention report without the limit to see all readers. Keep raw events longer or use a bounded reduction.",
    ["compile.unknown_field"]="Declare the field and its type in the game setup or correct the field name.",
    ["compile.unknown_route"]="Register a compatible target for this route family with D.route.",
    ["compile.missing_body"]="Supply a body for this declaration. Only facts have no body.",
    ["compile.private_operation"]="Use a published operation or provide a public wrapper with the necessary checks.",
    ["compile.unknown_definition"]="Include the missing declaration in the composed rulebook or correct the reference.",
}

local function requirement(report,origin)
    report.action,report.requirement,report.parameter=origin.action,origin.requirement,origin.parameter
    if report.code~="compile.unknown_definition" or not report.constraint then return end
    local role=origin.concept==report.constraint and "concept" or origin.relation==report.constraint and "relation"
    if not role then return end
    report.role=role
    report.message=("%s is undefined. %s requires it as a %s for parameter '%s'.")
        :format(report.constraint,origin.action,role,origin.parameter)
    local params=role=="concept" and "subject:ref" or "origin:ref subject:ref"
    report.hint=("Define %s with R.%s or supply a boolean query accepting %s.")
        :format(report.constraint,role,params)
end

local function describe(report,item)
    report.kind=item.kind or "rule"
    report.operation=item.name
    if item.on then report.target=item.on end
    if report.code=="compile.unknown_definition" then
        report.message=("%s is undefined. %s references it."):format(report.constraint,item.name)
        if report.kind=="ability" then
            report.hint="Check C.describe(book) for the name of a published query or procedure."
        end
    elseif report.code=="compile.private_operation" then
        report.message=("%s is private. Ability %s cannot call it."):format(report.constraint,item.name)
    elseif report.code=="compile.unknown_field" then
        report.message=("Field '%s' is undefined. %s reads or writes it."):format(report.constraint,item.name)
    end
    if item.source then requirement(report,item.source) end
end

-- Use the caller-local ordinal already validated and submitted to Strata.
local function origin(records,token,ordinal)
    if not records or not records.Symbol then return end
    local ref=token.applicationSite
    if ref and not token.sourceUse then
        local node=records.Symbol[ref.owner]
        if node then return application.at(node,ref.site) end
    end
    if not ordinal or ordinal==0 or not token.sourceUse then return end
    local node=records.Symbol[token.sourceUse.owner]
    local target=records.SymbolProgram[token.name]
    if node and target then return application.edge(node,ordinal,target.id) end
end

function M.from(report,item,tokens,records,ordinal)
    if type(report)~="table" or not report.code then
        report=diagnostic.authoring(report)
    end
    local original=report.message
    report.hint=hints[report.code] or report.hint
    if item then describe(report,item) end
    local token=tokens and tokens[report.instruction]
    if token then
        report.opcode,report.operand=token.op,token.name
        if token.op=="call" and report.code=="compile.invalid" then
            report.hint="Check the parameter types and argument order for "..tostring(token.name).."."
        end
    end
    if original~=report.message then report.detail=original end
    if token then diagnostic.attach(report,"compile",origin(records,token,ordinal)) end
    return report
end
return M
