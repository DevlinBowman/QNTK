-- Rebuild an opt-in game's opening in isolation. Only the game factory
-- validates a proposed edit, and no trial has access to a checkpoint.
local Rows = require("inspector.inspection.rows")
local decisions = require("inspector.strata.decisions")
local Configuration = {}
Configuration.__index = Configuration

local function copy(values)
    local result = {}
    for key,value in pairs(values) do result[key]=value end
    return result
end

function Configuration.new(open,game,library)
    local config = game.configuration
    if not config then return end
    local function build(values)
        local trial = setmetatable({save=false},{__index=game})
        return assert(open(trial,{library=library,initial=copy(values)}))
    end
    return setmetatable({build=build,fields=config.declaration:describe().inputs,
        defaults=copy(config.defaults),values=copy(config.defaults)},Configuration)
end

function Configuration:close()
    if self.trial then self.trial:close() end
    self.trial = nil
end

function Configuration:apply(link)
    local values = copy(self.values)
    if link.setting then
        assert(self.fields[link.setting],"unknown configuration field")
        values[link.setting] = link.value
    elseif not link.reopen then values = copy(self.defaults) end
    local ok,trial = pcall(self.build,values)
    if not ok then self.issue=tostring(trial) return end
    self:close()
    self.values,self.trial,self.issue = values,trial,nil
end

local function field(rows,key,info,value,default)
    rows:add(key,tostring(value).." · "..info.role.." · default "..default)
    local function option(name,nextValue)
        if value~=nextValue then
            rows:add(name.." "..key,tostring(nextValue),{edit=true,setting=key,value=nextValue})
        end
    end
    if info.kind=="integer" then
        if value>info.minimum then option("Decrease",value-1) end
        if value<info.maximum then option("Increase",value+1) end
    elseif info.kind=="oneOf" then
        for _,choice in ipairs(info.choices) do option("Choose",choice) end
    end
end

function Configuration:read(path,offset)
    if path[2]=="Opening" then
        if not self.trial then self:apply({reopen=true}) end
        if self.trial then return decisions(self.trial:controls(),path,offset,3) end
    end
    local rows = Rows.new("Configuration / Isolated opening",offset)
    if self.issue then rows:add("Rejected",self.issue) end
    for _,key in ipairs(Rows.keys(self.fields)) do
        if self.values[key]~=nil then field(rows,key,self.fields[key],self.values[key],self.defaults[key]) end
    end
    rows:add("Opening","Inspect trial decisions",{key="Opening"})
    rows:add("Reset","Restore game defaults",{edit=true})
    return rows
end

return Configuration
