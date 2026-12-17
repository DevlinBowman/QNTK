-- Index one public decision by game-defined source, target and optional
-- choice IDs. Only the original Porta row can be previewed or submitted.
local Selection = {}
Selection.__index = Selection

local function identity(key)
    assert(type(key)=="string" or type(key)=="number","expected a string or number selection ID")
    return key
end

local function index(sources,fields,row)
    if fields.command and row.name~=fields.command then return end
    local data = row.data
    if fields.include and not fields.include(data) then return end
    local from,to = identity(data[fields.source]),identity(data[fields.target])
    local source = sources[from] or {targets={},count=0}
    local target = source.targets[to] or {choices={},order={},count=0}
    local key = fields.choice and identity(data[fields.choice]) or 1
    assert(not target.choices[key],"ambiguous selection: supply a distinct choice ID")
    target.choices[key] = row
    target.count = target.count+1
    target.order[target.count] = key
    target.direct = target.count==1 and row or nil
    source.targets[to] = target
    source.count = source.count+1
    sources[from] = source
end

function Selection:clear()
    self.selected,self.choices,self.order,self.preview,self.hover = nil,nil,nil,nil,nil
    self.targets = {}
end

function Selection:sync()
    if self.decision==self.match.decision then return false end
    local sources = {}
    for _,row in ipairs(self.match.routes or {}) do index(sources,self.fields,row) end
    self:clear()
    self.decision,self.sources = self.match.decision,sources
    return true
end

function Selection.new(match,fields)
    local self = setmetatable({match=match,fields=fields,sources={}},Selection)
    self:clear()
    self:sync()
    return self
end

function Selection:count(id)
    self:sync()
    local source = self.sources[id]
    return source and source.count or 0
end

function Selection:point(id)
    self:sync()
    if id==self.hover then return self.preview end
    self.hover,self.preview = id,nil
    local target = self.targets[id]
    local row
    if self.choices then row = self.choices[id]
    elseif target then row = target.direct end
    if row and row.preview~=false then
        local view,reason = self.match:preview(row)
        if not view then return nil,reason end
        self.preview = {row=row,view=view}
    end
    return self.preview
end

local function submit(selection,row)
    local ok,reason,receipt = selection.match:play(row)
    selection:sync()
    return ok,reason,receipt
end

function Selection:grab(id)
    if self:sync() or self.choices or not self.sources[id] then return false end
    if self.selected~=id then self:activate(id) end
    return true
end

function Selection:canDrop(id)
    return not self:sync() and self.targets[id]~=nil
end

function Selection:activate(id)
    if self:sync() or not self.decision then return nil,"stale choice" end
    if self.choices then
        local row = self.choices[id]
        if not row then return nil,"unavailable" end
        return submit(self,row)
    end
    local target = self.targets[id]
    if target then
        if target.direct then return submit(self,target.direct) end
        self.choices,self.order = target.choices,target.order
        self.hover,self.preview = nil,nil
        return true
    end
    local previous = self.selected
    self:clear()
    local source = self.sources[id]
    if source and id~=previous then self.selected,self.targets = id,source.targets end
    return true
end

return Selection
