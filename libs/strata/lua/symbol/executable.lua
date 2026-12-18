-- Retain the compiler's ordered instructions with the published assembly.
-- Intern repeated operands locally so checking a book needs no second syntax tree.
local a=require("lua.author")
local S=require("lua.symbol")
local difference=require("lua.symbol.difference")
local M={}

-- Prefix-free codes keep adjacent fields distinct. Zero means absent and
-- one is reserved for a value first encountered after publication.
local function code(n)
    if n<128 then return string.char(n) end
    return string.char(128+n%128)..code(math.floor(n/128))
end

local function operand(index,value)
    if value==nil then return "\0" end
    local known=index.codes[value]
    if known then return known end
    if index.sealed then return "\1" end
    index.count=index.count+1
    local key=code(index.count)
    index.codes[value]=key
    return key
end

-- Keep nominal references and application links before lowering replaces
-- them with native names and caller-local ordinals.
local function origin(index,t)
    local use=t.sourceUse
    if not (use or t.applicationSite or t.programOwner or t.applicationInput or t.applicationFields or t.constant or t.boundaries) then return "\0" end
    local result="\1"..operand(index,t.programOwner)..operand(index,t.applicationInput)
        ..operand(index,t.constant)..operand(index,t.property)
    if use then
        result=result.."\1"..operand(index,use.owner)..operand(index,use.index)
            ..operand(index,use.argument)..operand(index,use.site)..operand(index,use.role)
    else result=result.."\0" end
    if t.applicationSite then
        result=result.."\1"..operand(index,t.applicationSite.owner)..operand(index,t.applicationSite.site)
    else result=result.."\0" end
    if t.applicationFields then
        for _,ref in ipairs(t.applicationFields) do
            result=result..operand(index,ref.owner)..operand(index,ref.index)
        end
    end
    result=result.."\0"
    for _,key in ipairs(t.boundaries or {}) do result=result..operand(index,key) end
    return result.."\0"
end

local function stream(index,item,compact,inspect)
    local body=a.body(item,compact)
    if not body then return end
    local parts,alternate,linked={},false,false
    a.instructions(body,compact,function(token)
        if inspect then inspect(token,compact) end
        if token.reduction then alternate=true end
        if token.sourceUse or token.applicationInput then linked=true end
        parts[#parts+1]=operand(index,token.op)..operand(index,token.name)
            ..operand(index,token.member)..operand(index,token.value)
            ..operand(index,token.undertaking)..origin(index,token)
    end)
    return table.concat(parts),alternate,linked
end

local function executable(index,item,inspect)
    local body,alternate,linked=stream(index,item,false,inspect)
    local compact
    if alternate or item.reduction then compact=stream(index,item,true,inspect) end
    return {kind=item.kind,owner=item.declaration,params=item.params,result=item.result,
        admission=item.admission,intervention=item.intervention,
        scope=item.scope,exported=item.exported,resolution=S.snapshot(item.resolution),
        body=body,compact=compact,linked=linked}
end

function M.new(routes)
    return {codes={},count=1,definitions={},rules={},routes=S.snapshot(routes or {})}
end

function M.record(index,item,inspect,order)
    local row=executable(index,item,inspect)
    if order then
        index.rules[item.name]={on=item.on,phase=item.phase,observes=item.observes,order=order,program=row}
    else
        index.definitions[item.name]={item=item,program=row}
    end
    return row.compact~=nil
end

-- Object identity only avoids unnecessary reindexing. Admission always
-- checks the instruction stream, even when the original table is reused.
function M.replaced(index,book)
    for _,item in ipairs(book.definitions) do
        local entry=index.definitions[item.name]
        if not entry or entry.item~=item then return true end
    end
    return false
end

local function compare(index,item,row,checked)
    local path=difference(executable(index,item),row)
    if not path then return end
    if checked then
        local valid,source=checked(item)
        if valid and source and source.name==item.name then return compare(index,source,row,checked) end
    end
    local why=row.linked and "invalid call site in " or "changed program "
    error(why..item.name..path,0)
end

local function rules(index,items)
    local order,seen=0,{}
    for _,item in ipairs(items) do
        local row=index.rules[item.name]
        if row then
            order=order+1
            assert(row.order==order and item.phase==row.phase and item.on==row.on
                and item.observes==row.observes,"invalid rule observation for "..item.name)
            compare(index,item,row.program)
            seen[item.name]=true
        end
    end
    for name in pairs(index.rules) do assert(seen[name],"missing published rule "..name) end
end

local function routes(index,items)
    local families={}
    for _,route in ipairs(items) do
        local family=families[route.family] or {}
        families[route.family]=family
        family[route.key]=route.definition
    end
    for _,route in ipairs(index.routes) do
        local family=families[route.family]
        assert(family and family[route.key]==route.definition,"changed route for "..route.definition)
    end
end

function M.check(index,book,checked)
    local seen={}
    for _,item in ipairs(book.definitions) do
        local entry=index.definitions[item.name]
        if entry then
            compare(index,item,entry.program,checked)
            seen[item.name]=true
        end
    end
    for name in pairs(index.definitions) do assert(seen[name],"missing published program "..name) end
    rules(index,book.rules or {})
    routes(index,book.routes or {})
end

return M
