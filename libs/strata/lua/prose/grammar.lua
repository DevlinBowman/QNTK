-- Compile typed slots and literal words into a bounded grammar. Keep token spans
-- on complete readings and use the same forms for interpolation.
local Grammar={}
local limits={bytes=2048,tokens=96,steps=30000,depth=48}
local function tokens(text)
    local out={}
    local split=text:gsub("([.:])%s+"," %1 "):gsub("([,;])"," %1 ")
    for piece in split:gmatch("%S+") do
        out[#out+1]=piece
    end
    return out
end

function Grammar.literalKey(text)
    return table.concat(tokens(text:lower())," ")
end

function Grammar.add(grammar,kind,name,form,types)
    local slots,parts={},tokens(form)
    assert(#parts>0,"empty form")
    for index,word in ipairs(parts) do
        local key,expected=word:match("^{([%w_.]+):([%w_.]+)}$")
        key=key or word:match("^{([%w_.]+)}$")
        if key then
            assert(not slots[key],"duplicate slot "..key)
            if types then assert(types[key],"unknown parameter "..name.."."..key) end
            local target=types and types[key] or expected
            assert(target and (not expected or expected==target),"invalid slot "..name.."."..key)
            slots[key]=target
            parts[index]={key=key,kind=target}
        else
            assert(not word:find("[{}]"),"invalid form "..form)
        end
    end
    local rule={name=name,kind=kind,form=form,slots=slots,parts=parts}
    grammar[kind]=grammar[kind] or {}
    table.insert(grammar[kind],rule)
    return rule
end

-- Reject cycles that consume no input. Right recursion can express ordered chains.
function Grammar.validate(grammar)
    local visiting,done={},{}
    local function visit(kind)
        if done[kind] then return end
        assert(not visiting[kind],"left recursion in "..kind)
        visiting[kind]=true
        for _,rule in ipairs(grammar[kind] or {}) do
            if type(rule.parts[1])=="table" then visit(rule.parts[1].kind) end
        end
        visiting[kind]=nil
        done[kind]=true
    end
    for kind in pairs(grammar) do visit(kind) end
end

local function charge(state)
    state.budget=state.budget-1
    if state.budget<0 then error(state.limit,0) end
end

local function extend(state,rule,index,pos,args,first)
    charge(state)
    local part=rule.parts[index]
    if not part then
        local copy={}
        for key,v in pairs(args) do copy[key]=v end
        return {{name=rule.name,kind=rule.kind,slots=copy,first=first,last=pos-1,
            form=rule.kind=="Action" and rule.form or nil}}
    end
    state.farthest=math.max(state.farthest,pos)
    if type(part)=="string" then
        if part:lower()~=state.words[pos] then return {} end
        return extend(state,rule,index+1,pos+1,args,first)
    end
    local results={}
    for _,child in ipairs(state:read(part.kind,pos)) do
        args[part.key]=child
        for _,match in ipairs(extend(state,rule,index+1,child.last+1,args,first)) do
            results[#results+1]=match
        end
    end
    return results
end

local function read(state,kind,pos)
    local key=kind.." "..pos
    if state.memo[key] then return state.memo[key] end
    state.depth=state.depth+1
    if state.depth>limits.depth then error(state.limit,0) end
    local results={}
    local word=state.words[pos]
    if kind=="int" and word and word:match("^%-?%d+$") and tonumber(word)>=-2147483648 and tonumber(word)<=2147483647 then
        results[1]={kind=kind,name=word,number=tonumber(word),first=pos,last=pos,slots={}}
    end
    for _,rule in ipairs(state.grammar[kind] or {}) do
        for _,node in ipairs(extend(state,rule,1,pos,{},pos)) do results[#results+1]=node end
    end
    state.depth=state.depth-1
    state.memo[key]=results
    return results
end

-- Report the conflicting role even when it is buried in a longer construction.
local function difference(left,right,words)
    if left.kind~=right.kind or left.name~=right.name then
        local phrase=table.concat(words," ",left.first,left.last)
        local names={left.name,right.name}
        table.sort(names)
        return ("%s '%s' could mean %s or %s"):format(left.kind,phrase,names[1],names[2])
    end
    local keys={}
    for key in pairs(left.slots) do keys[#keys+1]=key end
    table.sort(keys)
    for _,key in ipairs(keys) do
        local other=right.slots[key]
        if not other then return "different readings of "..left.name.."."..key end
        local reason=difference(left.slots[key],other,words)
        if reason then return reason end
    end
end

function Grammar.parse(grammar,root,text)
    if type(text)~="string" or #text>limits.bytes then return nil,"invalid or oversized input" end
    local words=tokens(text:lower():gsub("%.%s*$",""))
    if #words==0 or #words>limits.tokens then return nil,"empty or oversized sentence" end
    local s={grammar=grammar,words=words,read=read,depth=0,memo={},budget=limits.steps,limit={},farthest=1}
    local ok,results=pcall(read,s,root,1)
    if not ok then
        if results==s.limit then return nil,"grammar search limit reached" end
        error(results,0)
    end
    local found
    for _,node in ipairs(results) do
        if node.last==#words then
            if found then
                local why=difference(found,node,words) or "multiple complete readings"
                return nil,"ambiguous "..root.." — "..why
            end
            found=node
        end
    end
    if found then return found end
    return nil,("unsupported %s near token %d (%s)"):format(root,s.farthest,words[s.farthest] or "end")
end

local function fits(rule,node)
    if rule.name~=node.name then return false end
    for key,child in pairs(node.slots) do
        if rule.slots[key]~=child.kind then return false end
    end
    for key in pairs(rule.slots) do if not node.slots[key] then return false end end
    return true
end

function Grammar.render(grammar,node)
    if node.number then return tostring(node.number) end
    for _,rule in ipairs(grammar[node.kind] or {}) do
        if (not node.form or rule.form==node.form) and fits(rule,node) then
            local words={}
            for i,p in ipairs(rule.parts) do
                words[i]=type(p)=="string" and p or Grammar.render(grammar,node.slots[p.key])
            end
            return (table.concat(words," "):gsub(" ([,;:.])","%1"))
        end
    end
    error("missing form for "..node.name)
end
return Grammar
