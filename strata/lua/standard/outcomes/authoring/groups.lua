-- Match frozen public outcomes by their declared subject or a selected
-- scalar tuple. Each input contributes its own rows, never a product of pairs.
local sequence=require("lua.sequence")
local a=require("lua.author")
local M={}
local Plan,Group={},{}
Plan.__index,Group.__index=Plan,Group

local function subject(row) return row:role("subject") end
local function quantity(row) return row:role("quantity") end

function M.new(rows,options,row)
    local by=options and options.by or subject
    return setmetatable({sources={{rows=rows,by=by}},row=row},Plan)
end

function Plan:join(rows,options)
    options=options or {}
    for k in pairs(options) do
        assert(k=="by" or k=="rightBy" or k=="mode","unknown join option "..k)
    end
    local mode=options.mode or "intersection"
    assert(mode=="intersection" or mode=="difference" or mode=="left","unknown join mode")
    local sources={unpack(self.sources)}
    sources[#sources+1]={rows=rows,by=options.rightBy or options.by or sources[1].by,mode=mode}
    return setmetatable({sources=sources,row=self.row},Plan)
end

-- Only request numerical evidence when the composition needs a sum.
-- Count-only groups work with any public occurrence.
function Group:sum(select)
    if not select and self.total then return self.total end
    local name=self.prefix..".sum."..(#self.reductions+1)
    local total=a.var(name)
    self.reductions[#self.reductions+1]=a.let(name,0)
    self.reductions[#self.reductions+1]=self.rows:each(name..".row",function(item)
        return {a.assign(name,a.add(total,(select or quantity)(item)))}
    end)
    if not select then self.total=total end
    return total
end

function Group:count() return self.rows:count() end

local function groups(sources,keys,first,steps,reductions)
    local result,include={},true
    for i,s in ipairs(sources) do
        local matching=a.group_members(sources[1].prefix,first.position,s.prefix)
        local bind,rows=s.rows:bind(s.prefix..".matched",matching)
        steps[#steps+1]=bind
        result[i]=setmetatable({prefix=s.prefix,rows=rows,reductions=reductions,
            first=i==1 and first or nil,keys=keys},Group)
        if s.mode=="intersection" then include=a.both(include,a.lt(0,rows:count())) end
        if s.mode=="difference" then include=a.both(include,a.eq(0,rows:count())) end
    end
    return result,include
end

local function visit(plan,prefix,sources,build)
    local anchor=sources[1]
    local first=plan.row(anchor.rows.event,prefix)
    local keys={}
    for i=1,anchor.width do keys[i]=a.group_key(anchor.prefix,first.position,i) end
    local match,reductions={},{}
    local columns,include=groups(sources,keys,first,match,reductions)
    local body,why=build(unpack(columns))
    if not body then return nil,why or "missing group response" end
    for _,step in ipairs(sequence(body,"program steps")) do reductions[#reductions+1]=step end
    match[#match+1]=a.when(include,reductions)
    return a.each(a.group_heads(anchor.prefix),prefix,match)
end

function Plan:each(key,build)
    local sources,steps={},{}
    for i,s in ipairs(self.sources) do
        local prefix=key..".source."..i
        local item=prefix..".item"
        local columns={s.by(self.row(s.rows.event,item))}
        assert(#columns>0 and (i==1 or #columns==sources[1].width),"incompatible outcome keys")
        steps[#steps+1]=a.index_events(prefix,s.rows.items,item,columns)
        sources[i]={prefix=prefix,rows=s.rows,width=#columns,mode=s.mode}
    end
    local loop,why=visit(self,key,sources,build)
    if not loop then return nil,why end
    steps[#steps+1]=loop
    return a.when(true,steps)
end

return M
