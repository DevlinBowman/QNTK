-- Bind local human participants and publish one active decision at a time.
-- Retain Porta's original rows so a stale button cannot act on a later turn.
local Porta = require("porta")
local View = require("lua.standard").View
local Binding = {}

local function humans(count)
    assert(type(count)=="number" and count>=1 and count%1==0,"expected a positive player count")
    local players = {}
    for i=1,count do players[i] = Porta.human() end
    return players
end

-- Keep the live Porta page private. The public marker retires all screen
-- gestures together even across replacements with an identical revision.
function Binding.read(binding,game)
    local seat = 1
    if game.seat then seat = game.seat(binding.session) end
    local player = assert(binding.host:client(seat),"invalid active seat")
    local page = assert(player:page())
    local state = page.state
    local result
    if game.result then result = game.result(state.view,state.routes,state.request,page.answers) end
    return {player=player,issued=page,seat=seat,result=result}
end

-- The next participant may see a different history. Always supply the
-- submitting player's published state to the Strata evidence projection.
function Binding.receipt(binding,page,accepted)
    assert(page.issued.state.revision==accepted.revision,"unexpected receipt revision")
    if binding.evidence then
        local state = page.issued.state
        if binding.page.player~=page.player then
            state = assert(binding.page.player:decision()).state
        end
        accepted.evidence = binding.evidence(state,accepted.revision)
    end
    return accepted
end

function Binding.open(session,game)
    local surface = game.surface
    if type(surface)=="function" then surface = surface(session) end
    assert(surface,"supply a player surface")
    local evidence = View.receipts(surface)
    local opening,initialFailure = true,nil
    local function diagnostic(operation,problem)
        if opening and operation=="read" then initialFailure=problem end
        if game.diagnostic then game.diagnostic(operation,problem) end
    end
    local host = Porta.create {
        diagnostic=diagnostic,
        game={session=session,surface=surface},
        players=humans(game.players or 1),
    }
    local binding = {session=session,host=host,evidence=evidence}
    function binding:consequences(occurrence)
        return View.consequences(surface,self.page.issued.state,occurrence)
    end
    local ok,page = pcall(Binding.read,binding,game)
    opening=false
    if not ok then
        host:close()
        error(initialFailure or page,0)
    end
    binding.page = page
    return binding
end

return Binding
