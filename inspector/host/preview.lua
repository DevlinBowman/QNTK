-- Retain recent presentations inside the game process. Repeat only
-- the motion binding, never the input, selection or command that caused it.
local inputs = require("forma.prefabs.inputs")
local Preview = {}
local recentLimit = 16
Preview.__index = Preview

function Preview:stop()
    self.enabled = false
    local replay = self.replay
    self.replay = nil
    if replay and replay:status()=="playing" then replay:settle() end
end

function Preview:select(owner,name)
    self:stop()
    self.owner,self.name = owner,name
end

function Preview:find(owner,name)
    for _,item in ipairs(self.recent) do
        if item.owner==owner and item.name==name then return item end
    end
end

function Preview:mode()
    if not self.owner then return end
    if self:find(self.owner,self.name) then return self.enabled and "looping" or "ready" end
    return self.enabled and "waiting" or "idle"
end

function Preview:toggle()
    if self.enabled then self:stop() else self.enabled=true end
end

local function current(item,match)
    if item.decision~=(match and match.decision) or not item.owner:alive() then return false end
    if item.use.target and not item.use.target:alive() then return false end
    return item.run:status()~="cancelled"
end

function Preview:advance()
    for i=#self.recent,1,-1 do
        local item = self.recent[i]
        if not current(item,self.match) then
            if self.owner==item.owner and self.name==item.name then self:stop() end
            table.remove(self.recent,i)
        end
    end
    if self.last and not current(self.last,self.match) then self.last=nil end
    if not self.enabled then return end
    local item = self:find(self.owner,self.name)
    if not item then return end
    local status = item.run:status()
    if status~="finished" and status~="settled" then return end
    local ok,run = pcall(item.play,item.owner,item.name,item.use,item.present)
    if not ok or not run then
        self:stop()
        return "Could not replay this motion. Trigger it again."
    end
    item.run,self.replay,self.last = run,run,item
end

-- Project the latest run from Forma's report. Omit the live owner,
-- target handles and authored callbacks from the public display data.
function Preview:report()
    local item = self.last
    if not item or not current(item,self.match) then return end
    local run = item.run:explain()
    local data = {name=item.name,id=run.id,status=run.status,nodes={}}
    for _,node in ipairs(run.nodes) do
        data.nodes[node.order] = {kind=node.kind,clock=node.clock,elapsed=node.elapsed,
            pending=node.pending,blocked=node.blocked,pose=node.pose}
    end
    return data
end

local function capture(self,play)
    return function(owner,name,use,present)
        if self.replay then self:stop() end
        local run = play(owner,name,use,present)
        if run then
            for i,prior in ipairs(self.recent) do
                if prior.owner==owner and prior.name==name then table.remove(self.recent,i); break end
            end
            self.last = {owner=owner,name=name,use=inputs.merge(use),present=present,run=run,
                play=play,decision=self.match and self.match.decision}
            table.insert(self.recent,1,self.last)
            self.recent[recentLimit+1] = nil
        end
        return run
    end
end

function Preview.mount(mount,layout,profile)
    local bind = layout.playback
    if not bind then return mount(layout,profile) end
    local self = setmetatable({match=layout.match,recent={}},Preview)
    local function playback(root,player,viewport,play)
        return bind(root,player,viewport,capture(self,play))
    end
    local hosted = setmetatable({playback=playback},{__index=layout})
    return mount(hosted,profile),self
end

return Preview
