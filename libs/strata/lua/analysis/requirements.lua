-- Identify impossible checks using literal predicates and opposite tests of the same
-- input or field. Never infer impossibility from initial values or an empty target pool.
local function constants(book,programs)
    local values={}
    for _,d in ipairs(book.definitions) do
        if d.kind=="query" then
            local code=programs[d.name][1].tokens
            if #code==2 and code[1].op=="bool" then values[d.name]=code[1].value==1 end
        end
    end
    return values
end

local function predicate(code,values,last)
    -- A void query may have requirement metadata but no expression.
    -- An admitted negation, on the other hand, always consumes an operand.
    if not code[last] then return end
    local negated=code[last].op=="not"
    if negated then last=last-1 end
    local result=code[last]
    if result.op=="bool" then return (result.value==1)~=negated end
    if result.op=="call" and values[result.name]~=nil then return values[result.name]~=negated end
    local first=code[1]
    if first.op~="arg" and first.op~="actor" and first.op~="ref" then return end
    local key=first.op.."/"..tostring(first.name or first.value)
    if last==1 and first.op=="arg" then return nil,key,negated end
    if last==2 and result.op=="get" then return nil,key.."/"..result.name,negated end
end

local function check(d,code,values,seen,warn)
    local source=d.source
    local value,key,negated=predicate(code,values,#code-1)
    local action=source.action
    local checks=seen[action] or {}
    seen[action]=checks
    local prior=checks[key]
    local issue={operation=d.name,action=action,requirement=source.requirement,parameter=source.parameter,
        code="logic.impossible_requirement"}
    if value==false then
        issue.message=action.." cannot pass requirement '"..source.requirement.."'. Its predicate always returns false."
        issue.hint="Check the predicate and any placeholder concept definitions."
    elseif prior and prior.negated~=negated then
        issue.conflict=prior.name
        issue.message=action.." requires opposite values for '"..prior.name.."' and '"..source.requirement.."'."
        issue.hint="Check the negation or whether the two checks should use different subjects."
    else
        if key then checks[key]={name=source.requirement,negated=negated} end
        return
    end
    warn(issue)
end

local function guards(d,code,values,warn)
    local depth=0
    for index,token in ipairs(code) do
        if token.steps then depth=depth+1 end
        if token.op=="end" then depth=depth-1 end
        if depth==0 and (token.op=="require" or token.op=="available")
            and predicate(code,values,index-1)==false then
            warn{operation=d.name,requirement=token.name,parameter=token.member,instruction=index,
                code="logic.impossible_requirement",
                message="Ability "..d.name.." always fails this check when it reaches it.",
                hint="Check the guard and the definition of its predicate."}
        end
    end
end

return function(book,programs,warn)
    local values,seen=constants(book,programs),{}
    for _,d in ipairs(book.definitions) do
        if d.kind=="ability" then
            guards(d,programs[d.name][1].tokens,values,warn)
        elseif d.kind=="query" and type(d.source)=="table" and d.source.requirement then
            check(d,programs[d.name][1].tokens,values,seen,warn)
        end
    end
end
