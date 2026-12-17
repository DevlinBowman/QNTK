-- Bind a route selection to the screen input protocol. Every device
-- uses the same current decision, focus scope and preview.
local Input = {}
Input.__index = Input

local function identity(value) return value end

function Input.new(selection,spec)
    local self = setmetatable({
        match=selection.match,selection=selection,spec=spec,
        value=spec.value or identity,choiceKey=spec.choiceKey or identity,
    },Input)
    if spec.restart then self.confirmation = {[spec.restart]=true} end
    self:sync()
    return self
end

function Input:clear()
    self.selection:clear()
    self.focus,self.preview,self.confirm = nil,nil,nil
    self.order,self.scopeKeys = nil,nil
end

function Input:sync()
    if self.decision==self.match.decision then return end
    self.decision = self.match.decision
    self:clear()
    self.selection:sync()
    self.guide = nil
    if self.decision and self.spec.index then
        self.guide = self.spec.index(self.match,self.selection)
    end
end

function Input:home()
    if self.selection.order then return self.choiceKey(self.selection.order[1]) end
    if self.confirm then return self.spec.restart end
    if self.spec.home then return self.spec.home(self.match) end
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
    return not self.spec.undo or key~=self.spec.undo or self.match.canUndo
end

function Input:point(key)
    self:sync()
    if not self.decision then return end
    local selection = self.selection
    local id = self.value(key,selection.choices)
    if self.spec.focus then
        local inspect = selection.choices and selection.selected or id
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
    if self.decision~=self.match.decision then return self:sync() end
    if not self.decision or (self.confirm and key~=self.spec.restart) then return end
    local ok,why,receipt
    if self.spec.restart and key==self.spec.restart then
        if not self.confirm then
            self:clear()
            self.confirm = true
            return
        end
        ok,why = self.match:restart()
    elseif self.spec.undo and key==self.spec.undo then
        ok,why = self.match:undo()
    elseif self.spec.control and self.spec.control(self,key) then
        return
    else
        local id = self.value(key,self.selection.choices)
        if self.spec.focus then self.focus = self.spec.focus(self.guide,id) end
        self.preview = nil
        ok,why,receipt = self.selection:activate(id)
    end
    self:sync()
    self.error = not ok and tostring(why) or nil
    return ok,why,receipt
end

return Input
