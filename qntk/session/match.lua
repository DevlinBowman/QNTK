-- Coordinate one local match. Validate a replacement before publishing it
-- and recover the previous playable position if a checkpoint fails.
local Strata = require("lua.strata")
local Binding = require("qntk.session.binding")
local Storage = require("qntk.session.storage")
local Receipt = require("qntk.session.receipt")
local Match = {}
local public = {revision=true,decision=true,view=true,seat=true,routes=true,answers=true,request=true,result=true}

function Match:__index(key)
    if public[key] or key=="session" or key=="host" then
        local binding = rawget(self,"binding")
        if key=="session" and not binding then return rawget(self,"recovery") end
        if binding then
            if public[key] then return binding.page[key] end
            return binding[key]
        end
    elseif key=="canUndo" then
        return self.binding~=nil and self.previous~=nil
    else
        return Match[key]
    end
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
    local session,why,detail = Storage.resume(saved,game,open,prepare)
    if not session then
        if self.binding then self.binding.host:close() end
        return nil,why,detail
    end
    if not self.binding then prepare(session) end
    return self
end

local function install(match,binding)
    local old = match.binding
    match.binding = binding
    old.host:close()
end

local function unavailable(match,row)
    if not match.binding then return match.recovery and "recovery required" or "closed" end
    if match.result then return "finished" end
    if not Binding.accepts(match.binding.page,row) then return "stale choice" end
end

function Match:choices(row)
    local issue = unavailable(self,row)
    if issue then return nil,issue end
    return Binding.expand(self.binding.page,row)
end

function Match:preview(row)
    local issue = unavailable(self,row)
    if issue then return nil,issue end
    local projected,why = self.binding.page.player:preview(row)
    if not projected then return nil,why end
    return projected.view
end

local function finish(match,accepted)
    local page = Binding.read(match.binding,match.game)
    local receipt = Receipt.collect(match.binding,page,accepted)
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

local function rollback(match,previous,problem)
    local old = match.binding
    match.binding,match.recovery = nil,previous
    old.host:close()
    local restored,why = match:recover()
    if not restored then return nil,problem,why end
    return nil,problem
end

function Match:play(row)
    local issue = unavailable(self,row)
    if issue then return nil,issue end
    local previous = self.session:fork()
    local accepted,why = self.binding.page.player:submit(row)
    if not accepted then return nil,why end
    local completed,receipt,problem = pcall(finish,self,accepted)
    if not completed then return rollback(self,previous,receipt) end
    if not receipt then return rollback(self,previous,problem) end
    if self.game.undo then self.previous = previous end
    return true,nil,receipt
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
    return replace(self,fresh(self,self.game.rules))
end

-- Share the current public decision and local controls with a screen.
-- The trusted caller keeps the session, host, storage and close operation.
function Match:controls()
    if self.screenControls then return self.screenControls end
    local controls = {}
    for _,name in ipairs({"play","preview","choices","undo","restart"}) do
        controls[name] = function(_,...) return Match[name](self,...) end
    end
    self.screenControls = setmetatable(controls,{__index=function(_,key)
        if public[key] or key=="canUndo" then return self[key] end
    end})
    return self.screenControls
end

function Match:close()
    local old = self.binding
    self.binding,self.previous,self.recovery = nil,nil,nil
    if old then old.host:close() end
end

return Match
