-- Coordinate one local match. Validate a replacement before publishing it
-- and recover the previous playable position if a checkpoint fails.
local Strata = require("lua.strata")
local Binding = require("qntk.session.binding")
local Storage = require("qntk.session.storage")
local Match = {}
local Porta = require("porta")

function Match:__index(key)
    if Match[key] then return Match[key] end
    local binding = rawget(self,"binding")
    if key=="session" then return binding and binding.session or rawget(self,"recovery") end
    if key=="host" then return binding and binding.host end
    local controls = rawget(self,"screenControls")
    if controls then return controls[key] end
end

local function fresh(match,rules,initial)
    return Strata.open(match.library,rules(initial))
end

function Match.open(game,options,library)
    local saved = Storage.open(game.save,options)
    local self = setmetatable({game=game,saved=saved,library=library},Match)
    local function open(rules) return fresh(self,rules,options.initial) end
    local function prepare(session)
        self.binding = Binding.open(session,game)
        return true
    end
    local session,why,detail,issue = Storage.resume(saved,game,open,prepare)
    if not session then
        if self.binding then self.binding.host:close() end
        return nil,why,detail,issue
    end
    if not self.binding then prepare(session) end
    self.screenControls = self:controls()
    return self
end

local function install(match,binding)
    local old = match.binding
    match.binding = binding
    old.host:close()
end

local function finish(match,accepted)
    local page = Binding.read(match.binding,match.game)
    local receipt = Binding.receipt(match.binding,page,accepted)
    local saved,issue = Storage.write(match.saved,match.session)
    if not saved then return nil,issue end
    match.binding.page = page
    return receipt
end

-- Restore authority before invoking any more game callbacks. If even the
-- original page cannot be built, retire all controls and keep the fork.
function Match:recover()
    if not self.recovery then return nil,"unavailable" end
    local ok,binding = pcall(Binding.open,self.recovery,self.game)
    if not ok then return nil,binding end
    self.binding,self.recovery = binding,nil
    return true
end

local function rollback(match,previous,problem,issue)
    local old = match.binding
    match.binding,match.recovery = nil,previous
    old.host:close()
    local restored,why = match:recover()
    if not restored then return nil,problem,why,issue end
    return nil,problem,nil,issue
end

local function submit(self,send)
    local previous = self.session:fork()
    local accepted,why = send()
    if not accepted then return nil,why end
    local completed,receipt,problem = pcall(finish,self,accepted)
    if not completed then return rollback(self,previous,receipt) end
    if not receipt then return rollback(self,previous,problem.code,problem) end
    if self.game.undo then self.previous = previous end
    return true,nil,receipt
end

local function replace(match,session)
    local candidate = Binding.open(session,match.game)
    local written,issue = Storage.write(match.saved,session)
    if not written then
        candidate.host:close()
        return nil,issue.code,nil,issue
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
    return replace(self,fresh(self,self.game.rules))
end

-- Share the current public decision and local controls with a screen.
-- The trusted caller keeps the session, host, storage and close operation.
function Match:controls()
    if self.screenControls then return self.screenControls end
    local function read()
        local binding = rawget(self,"binding")
        if not binding then
            return nil,rawget(self,"recovery") and "recovery required" or "closed"
        end
        local page = binding.page
        return page.issued,page.result and "finished" or nil
    end
    local participant = Porta.controls(read,function(send) return submit(self,send) end)
    local function history(method)
        return function(_,...)
            local binding = rawget(self,"binding")
            if not binding then return nil,"unavailable" end
            return binding:history(method,...)
        end
    end
    local controls = {
        undo=function() return self:undo() end,
        restart=function() return self:restart() end,
        consequences=history("consequences"),
        packetMembers=history("packetMembers"),
    }
    return setmetatable(controls,{__index=function(_,key)
        local binding = rawget(self,"binding")
        if key=="canUndo" then return binding~=nil and rawget(self,"previous")~=nil end
        if key=="seat" or key=="result" then return binding and binding.page[key] end
        return participant[key]
    end})
end

function Match:close()
    local old = self.binding
    self.binding,self.previous,self.recovery = nil,nil,nil
    if old then old.host:close() end
end

return Match
