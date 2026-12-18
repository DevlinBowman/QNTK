-- Index ordered paths through one publication. Each terminal keeps the
-- original item for preview and activation, regardless of path depth.
local Selection = {}
Selection.__index = Selection

local function node()
    return {targets={},order={},count=0}
end

local function extend(parent,key)
    assert(type(key)=="string" or type(key)=="number","expected a string or number selection ID")
    assert(not parent.direct,"selection path extends a complete selection")
    local child = parent.targets[key]
    if not child then
        child = node()
        parent.targets[key] = child
        parent.order[#parent.order+1] = key
    end
    parent.count = parent.count+1
    return child
end

local function checkPath(path)
    local count = 0
    for key in pairs(path) do
        assert(type(key)=="number" and key>=1 and key%1==0,"expected ordered selection keys")
        count = count+1
    end
    assert(count>0 and count==#path,"expected a nonempty dense selection path")
end

-- The original two-key picker skips a final alternative when there is
-- only one. An explicit path keeps every step, including a sole option.
local function index(root,item,first,...)
    if first==nil then return end
    local compact = type(first)~="table"
    local path = compact and {first,...} or first
    if compact then assert(path[2]~=nil,"missing selection target")
    else checkPath(path) end
    local current = root
    for i=1,#path do
        if compact and i>=3 then current.optional=true end
        current = extend(current,path[i])
        current.sample = current.sample or item
        current.depth = i
    end
    assert(not current.direct and current.count==0,"ambiguous selection: supply a distinct choice ID")
    current.direct,current.count = item,1
end

local function finalize(branch)
    for _,key in ipairs(branch.order) do
        local child = branch.targets[key]
        child = finalize(child)
        branch.targets[key] = child
        if child.direct then
            branch.choices = branch.choices or {}
            branch.choices[key] = child.direct
        end
    end
    if branch.optional and #branch.order==1 then return branch.targets[branch.order[1]] end
    return branch
end

function Selection:clear()
    self.selected,self.choices,self.order,self.preview,self.hover = nil,nil,nil,nil,nil
    self.targets,self.path,self.cursor = {},{},nil
end

function Selection:publication()
    return self.spec.publication()
end

function Selection:sync()
    local publication = self:publication()
    if self.decision==publication then return false end
    local root = node()
    if publication then
        for _,item in ipairs(self.spec.items()) do
            index(root,item,self.spec.locate(item))
        end
        finalize(root)
    end
    self:clear()
    self.decision,self.sources = publication,root.targets
    return true
end

function Selection.new(spec)
    local self = setmetatable({spec=spec,sources={}},Selection)
    self:clear()
    self:sync()
    return self
end

function Selection:count(id)
    self:sync()
    local source = self.sources[id]
    return source and (source.direct and 1 or source.count) or 0
end

function Selection:point(id)
    self:sync()
    if id==self.hover then return self.preview end
    self.hover,self.preview = id,nil
    local target = (self.cursor or self.sources)[id]
    local row = target and target.direct
    if row and self.spec.preview then
        local view,reason = self.spec.preview(row)
        if not view then return nil,reason end
        self.preview = {row=row,view=view}
    end
    return self.preview
end

function Selection:grab(id)
    if self:sync() or self.order then return false end
    local source = self.sources[id]
    if not source or source.direct then return false end
    if self.selected~=id then self:activate(id) end
    return true
end

function Selection:canDrop(id)
    return not self:sync() and self.targets[id]~=nil
end

function Selection:activate(id)
    if self:sync() or not self.decision then return nil,"stale choice" end
    local nextStep = self.cursor and self.cursor[id]
    if not nextStep then
        if self.order then return nil,"unavailable" end
        local previous = self.selected
        self:clear()
        if id==previous then return true end
        nextStep = self.sources[id]
        if not nextStep then return true end
    end
    if nextStep.direct then
        local ok,reason,receipt,detail = self.spec.activate(nextStep.direct)
        self:sync()
        return ok,reason,receipt,detail
    end
    self.path[#self.path+1] = id
    self.cursor = nextStep.targets
    if #self.path==1 then self.selected,self.targets = id,self.cursor end
    if #self.path>=2 then
        self.choices,self.order = nextStep.choices,nextStep.order
    end
    self.hover,self.preview = nil,nil
    return true
end

return Selection
