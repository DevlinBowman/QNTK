-- Compile one ordered substitution for execution and the action's pure
-- decision query. Only the winning branch evaluates its replacement value.
local a=require("lua.author")
local D=require("lua.standard.definition")
local insert=require("lua.standard.rulebook.precedence")
local Symbol=require("lua.symbol")

return function(book,target,parameter,contributions)
    local out=D.compose(book)
    local action=Symbol.name(target,"Action")
    if Symbol.is(target) then
        Symbol.resolve(Symbol.programs(out.definitions),target)
    end
    if next(contributions) then require("lua.standard.targets.requirements").requireProposal(out,action) end
    local key=action..".redirect."..parameter
    local index,ordered=#out.rules+1,{}
    local projection,preview
    for _,definition in ipairs(out.definitions) do
        if definition.decisionFor==action then projection=definition.name end
    end
    for i,rule in ipairs(out.rules) do
        if rule.name==key..".preview" then
            assert(rule.redirects and rule.on==projection,"closed projection "..rule.name)
            preview=i
        end
        if rule.name==key then
            index=i
            target=rule.observes or target
            for j,item in ipairs(assert(rule.redirects,"closed rule "..key)) do ordered[j]=item end
        end
    end
    for name,spec in pairs(contributions) do
        assert(spec.where~=nil and spec.value~=nil,"missing redirect condition or value")
        insert(ordered,{name=name,priority=spec.priority,where=spec.where,value=spec.value})
    end
    local body={a.let("selected",false)}
    for _,item in ipairs(ordered) do
        body[#body+1]=a.when(a.negate(a.var("selected")),{
            a.when(item.where,{a.amend(parameter,item.value),a.assign("selected",true)}),
        })
    end
    local rule=D.rule("before",key,target,body)
    rule.redirects=ordered
    out.rules[index]=rule
    if projection then
        local read=D.rule("before",key..".preview",projection,body)
        read.redirects=ordered
        out.rules[preview or #out.rules+1]=read
    end
    return out
end
