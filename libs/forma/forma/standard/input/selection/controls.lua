-- Connect selection, focus and optional commands to the screen input
-- protocol. A confirmation temporarily restricts the active keys.
local Input = {}
Input.__index = Input

local function identity(value) return value end

function Input.new(selection,spec,context,commands)
    local self = setmetatable({
        context=context,selection=selection,spec=spec,commands=commands or {},
        value=spec.value or identity,choiceKey=spec.choiceKey or identity,
    },Input)
    self:sync()
    return self
end

function Input:clear()
    self.selection:clear()
    self.focus,self.preview,self.confirm = nil,nil,nil
    self.order,self.scopeKeys = nil,nil
end

function Input:sync()
    local publication = self.selection:publication()
    if self.decision==publication then return end
    self.decision = publication
    self:clear()
    self.selection:sync()
    self.guide = nil
    if self.decision and self.spec.index then
        self.guide = self.spec.index(self.context,self.selection)
    end
end

function Input:home()
    if self.selection.order then return self.choiceKey(self.selection.order[1]) end
    if self.confirm then return self.confirm end
    if self.spec.home then return self.spec.home(self.context) end
end

function Input:scope()
    local order = self.selection.order
    if order and order~=self.order then
        self.order,self.scopeKeys = order,{}
        for _,id in ipairs(order) do self.scopeKeys[self.choiceKey(id)] = true end
    end
    if order then return self.scopeKeys end
    if self.confirm then return self.confirmation end
end

function Input:enabled(key)
    local command = self.commands[key]
    return not command or not command.enabled or command.enabled()
end

function Input:point(key)
    self:sync()
    if not self.decision then return end
    local selection = self.selection
    local id = self.value(key,selection.choices or selection.order)
    if self.spec.focus then
        local inspect = selection.order and selection.selected or id
        self.focus = self.spec.focus(self.guide,inspect,selection.selected)
    end
    local preview = selection:point(id)
    self.preview = (self.spec.preview or identity)(preview)
end

function Input:grab(key)
    return not self.confirm and self.selection:grab(self.value(key))
end

function Input:canDrop(key)
    return self.selection:canDrop(self.value(key))
end

function Input:activate(key)
    if self.decision~=self.selection:publication() then return self:sync() end
    if not self.decision or (self.confirm and key~=self.confirm) then return end
    local ok,why,receipt,detail
    local command = self.commands[key]
    if command then
        if not self:enabled(key) then return end
        if command.confirm and not self.confirm then
            self:clear()
            self.confirm,self.confirmation = key,{[key]=true}
            return
        end
        ok,why,receipt,detail = command.run()
    elseif self.spec.control and self.spec.control(self,key) then
        return
    else
        local id = self.value(key,self.selection.choices or self.selection.order)
        if self.spec.focus then self.focus = self.spec.focus(self.guide,id) end
        self.preview = nil
        ok,why,receipt,detail = self.selection:activate(id)
    end
    self:sync()
    self.error = not ok and tostring(why) or nil
    return ok,why,receipt,detail
end

return Input
