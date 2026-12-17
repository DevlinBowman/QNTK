-- Coordinate one local match. Validate a replacement before publishing it
-- and recover the previous playable position if a checkpoint fails.
local Strata = require("lua.strata")
local Binding = require("qntk.session.binding")
local Storage = require("qntk.session.storage")
local Match = {}
local public = {view=true,seat=true,routes=true,answers=true,request=true,result=true}

function Match:__index(key)
    if public[key] or key=="session" or key=="host" then
        local binding = rawget(self,"binding")
        if binding then return binding[key] end
    elseif key=="canUndo" then
        return self.previous~=nil
    else
        return Match[key]
    end
end

local function fresh(match,initial)
    return Strata.open(match.library,match.game.rules(initial))
end

function Match.open(game,options,library)
    local saved = Storage.open(game.save,options)
    local self = setmetatable({game=game,saved=saved,library=library},Match)
    local session,why = Storage.resume(saved,fresh(self,options.initial))
    if not session then return nil,why end
    self.binding = Binding.open(session,game)
    return self
end

local function install(match,binding)
    local old = match.binding
    match.binding = binding
    old.host:close()
end

local function unavailable(match,row)
    if not match.binding then return "closed" end
    if match.result then return "finished" end
    if not match.binding.current[row] then return "stale choice" end
end

function Match:preview(row)
    local issue = unavailable(self,row)
    if issue then return nil,issue end
    local projected,why = self.binding.player:preview(row)
    if not projected then return nil,why end
    return projected.view
end

local function finish(match)
    local ok,issue = pcall(Binding.read,match.binding,match.game)
    if not ok then return nil,issue end
    return Storage.write(match.saved,match.session)
end

function Match:play(row)
    local issue = unavailable(self,row)
    if issue then return nil,issue end
    local previous = self.session:fork()
    local accepted,why = self.binding.player:submit(row)
    if not accepted then return nil,why end
    local ready,problem = finish(self)
    if not ready then
        install(self,Binding.open(previous,self.game))
        return nil,problem
    end
    if self.game.undo then self.previous = previous end
    return true
end

local function replace(match,session)
    local candidate = Binding.open(session,match.game)
    local written,issue = Storage.write(match.saved,session)
    if not written then
        candidate.host:close()
        return nil,issue
    end
    match.previous = nil
    install(match,candidate)
    return true
end

function Match:undo()
    if not self.binding then return nil,"closed" end
    if not self.previous then return nil,"unavailable" end
    return replace(self,self.previous)
end

function Match:restart()
    if not self.binding then return nil,"closed" end
    return replace(self,fresh(self))
end

-- Share the current public decision and local controls with a screen.
-- The trusted caller keeps the session, host, storage and close operation.
function Match:controls()
    local controls = {}
    for _,name in ipairs({"play","preview","undo","restart"}) do
        controls[name] = function(_,...) return Match[name](self,...) end
    end
    return setmetatable(controls,{__index=function(_,key)
        if public[key] or key=="canUndo" then return self[key] end
    end})
end

function Match:close()
    local old = self.binding
    self.binding,self.previous = nil,nil
    if old then old.host:close() end
end

return Match
