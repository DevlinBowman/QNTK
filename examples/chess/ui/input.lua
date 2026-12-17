-- Point, inspect and submit using the same Forma keys and Porta routes.
-- Selection and previews are temporary. Only a click can submit a move.
local Guide = require("ui.guide")
local Input = {}
Input.__index = Input

function Input.new(match)
    return setmetatable({match=match,guide=Guide.index(match),targets={},
        mobility=true,danger=true},Input)
end

function Input:clear()
    self.selected,self.promotion,self.confirm = nil,nil,nil
    self.focus,self.preview,self.hover = nil,nil,nil
    self.targets = {}
end

function Input:finish(ok,problem)
    self:clear()
    self.guide = Guide.index(self.match)
    self.error = not ok and tostring(problem) or nil
end

function Input:select(id)
    local previous = self.selected
    self:clear()
    if previous==id then return end
    self.focus = self.guide.pieces[id]
    if self.focus and self.focus.moves>0 then
        self.selected = id
        self.targets = self.focus.targets
    end
end

local function square(key)
    if key then return tonumber(key:match("^s(%d+)$")) end
end

function Input:point(key)
    if key==self.hover then return end
    self.hover,self.preview = key,nil
    local id = square(key)
    local choices = self.targets[id]
    local route = choices and choices[0]
    if self.promotion then route = self.promotion[tonumber(key)] end
    self.focus = self.guide.pieces[id] or self.guide.pieces[self.selected]
    if route then self.preview = Guide.preview(self.match,route) end
end

function Input:activate(key)
    if key=="mobility" or key=="danger" then
        self[key] = not self[key]
    elseif key=="new" then
        if self.confirm then return self:finish(self.match:restart()) end
        self:clear()
        self.confirm = true
    elseif key=="undo" and self.match.canUndo then
        self:finish(self.match:undo())
    elseif self.promotion and self.promotion[tonumber(key)] then
        self:finish(self.match:play(self.promotion[tonumber(key)]))
    elseif self.promotion then
        self:clear()
    else
        local id = square(key)
        local choices = self.targets[id]
        if not choices then return self:select(id) end
        if choices[0] then return self:finish(self.match:play(choices[0])) end
        self.promotion = choices
        self.preview = nil
    end
end
return Input
