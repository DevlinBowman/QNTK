-- Bind local human participants and publish one active decision at a time.
-- Retain Porta's original rows so a stale button cannot act on a later turn.
local Porta = require("porta")
local Binding = {}

local function humans(count)
    assert(type(count)=="number" and count>=1 and count%1==0,"expected a positive player count")
    local players = {}
    for i=1,count do players[i] = Porta.human() end
    return players
end

function Binding.read(binding,game)
    local seat = 1
    if game.seat then seat = game.seat(binding.session) end
    local player = assert(binding.host:client(seat),"invalid active seat")
    local decision = assert(player:decision())
    local state = decision.state
    local result
    if game.result then result = game.result(state.view,state.routes,state.request,decision.answers) end
    local routes = result and {} or state.routes
    local answers = not result and decision.answers or {}
    local current = {}
    for _,row in ipairs(routes) do current[row] = true end
    for _,row in ipairs(answers) do current[row] = true end
    binding.player,binding.current = player,current
    binding.seat,binding.view,binding.result = seat,state.view,result
    binding.routes,binding.answers,binding.request = routes,answers,state.request
end

function Binding.open(session,game)
    local surface = game.surface
    if type(surface)=="function" then surface = surface(session) end
    local host = Porta.create {
        game={session=session,surface=assert(surface,"supply a player surface")},
        players=humans(game.players or 1),
    }
    local binding = {session=session,host=host}
    local ok,issue = pcall(Binding.read,binding,game)
    if not ok then
        host:close()
        error(issue,0)
    end
    return binding
end

return Binding
