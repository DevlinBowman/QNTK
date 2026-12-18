-- Show complete commands or narrow the very same issued routes by target.
-- Responses and interrupts retain their original participant capabilities.
local Q = require("qntk")
local Input = {}
Input.__index = Input

function Input.new(match)
    return setmetatable({match=match,shots=Q.selection(match,{command="Fire",keys={"target","cost"}})},Input)
end

function Input:clear()
    self.shots:clear()
    self.preview,self.issue = nil,nil
end

local function label(row)
    if row.decline then return "Take the hit" end
    if row.value then return row.value==1 and "Brace · prevent 1" or "Divert to escort" end
    if row.name=="Shield" then return "Spend shield · prevent 1" end
    if row.name=="Fire" then return "Fire at "..row.data.target.." · "..row.data.cost.." energy" end
    return row.name
end

function Input:items()
    self.shots:sync()
    local m,items = self.match,{}
    local function add(key,text,row,step)
        items[#items+1]={key=key,text=text,row=row,step=step}
    end
    if m.result then
        add("restart","Play again")
    elseif self.grouped and self.shots.selected then
        for _,price in ipairs(self.shots.sources[self.shots.selected].order) do
            local row = self.shots.targets[price].direct
            add(row.route,label(row),row,price)
        end
        add("back","Back")
    else
        local seen = {}
        for _,row in ipairs(m.routes) do
            if self.grouped and row.name=="Fire" then
                local target = row.data.target
                if not seen[target] then add(target,"Fire at "..target,nil,target) end
                seen[target] = true
            else add(row.route,label(row),row) end
        end
        for i,row in ipairs(m.answers or {}) do add("reply"..i,label(row),row) end
        if not m.request then add("mode",self.grouped and "List all shots" or "Group by target") end
    end
    return items
end

function Input:point(key)
    self.preview = nil
    for _,item in ipairs(self:items()) do
        if item.key==key and item.row then self.preview=self.match:preview(item.row) end
    end
end

function Input:activate(key)
    self.preview,self.issue = nil,nil
    if key=="back" then return self:clear() end
    if key=="mode" then self.grouped=not self.grouped return self:clear() end
    for _,item in ipairs(self:items()) do
        if key==item.key then
            local ok,why
            if item.step then ok,why=self.shots:activate(item.step)
            elseif item.row then ok,why=self.match:play(item.row)
            else ok,why=self.match:restart() end
            if not ok then self.issue=why end
            return ok,why
        end
    end
end

return Input
