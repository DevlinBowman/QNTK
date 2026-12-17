-- Replacing an editable fragment or its base with a namesake must fail even
-- when the program signatures, instructions and resulting state agree.
local a=require("lua.author")
local S=require("lua.standard")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local Session=require("lua.strata")
local function part(name)
    local effect=D.ability("Execute."..name,"",{})
    effect.declaration=S.Symbols.define("Program",name)
    return effect
end
local base,fragment=part("Base"),part("Stamp")
local program=S.Program.define("Form",{fragment})
local run=program.attach(1,"Print","parts",base,{base={},work="parts:list"})
local function assemble(first,second)
    return D.compose({entities={{id=1},{id=2,[program.field]=1}},definitions={
        first,second,D.procedure("Print","parts:list",run.apply),
        D.command("Submit","",{a.invoke("Print",a.list(a.ref(1),a.ref(2),a.ref(2)))}),
    }},program)
end
for _,book in ipairs({assemble(part("Base"),fragment),assemble(base,part("Stamp"))}) do
    C.rejects("foreign declaration",Session.open,arg[1],book)
    local graph=S.Symbols.catalog()
    C.rejects("duplicate definition Program.",graph.compile,graph,book)
end
local spec=S.Symbols.catalog():compile(assemble(base,fragment))
local s=Session.open(arg[1],spec)
C.command(s,1,"Submit",{})
local function check(session,part,count)
    local name=part.name..".run"
    local hits=session:events(name)
    assert(#hits==count and session:record("SymbolProgram",name).id==part.declaration.id)
    for _,id in ipairs(hits) do assert(session:occurrence(id).symbol==part.declaration.id) end
end
check(s,base,1)
check(s,fragment,2)
check(C.recover(s),fragment,2)

-- Reusing an unowned effect in two plans cannot leak the enclosing owner
-- into the template. An independently owned effect keeps its own identity.
local function operation(effect,owner)
    local defs={}
    S.Timing.operation("Request",{plan=S.Targets.define{targets={}},owner=owner,
        definitions=defs,effect=function() return effect end})
    return {entities={{id=1}},definitions=defs}
end
local template=D.procedure("Shared","",{})
local request=operation(template,base.declaration)
local other=operation(template,fragment.declaration)
assert(not template.declaration)
assert(request.definitions[1].declaration==base.declaration)
assert(other.definitions[1].declaration==fragment.declaration)
local explicit=operation(fragment,base.declaration)
assert(explicit.definitions[1].declaration==fragment.declaration)
explicit.definitions[1]=part("Stamp")
C.rejects("foreign declaration",Session.open,arg[1],explicit)
