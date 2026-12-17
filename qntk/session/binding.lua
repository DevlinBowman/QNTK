-- Bind local human participants and publish one active decision at a time.
-- Retain Porta's original rows so a stale button cannot act on a later turn.
local Porta = require("porta")
local Data = require("porta.data")
local Receipt = require("qntk.session.receipt")
local Binding = {}

local function humans(count)
    assert(type(count)=="number" and count>=1 and count%1==0,"expected a positive player count")
    local players = {}
    for i=1,count do players[i] = Porta.human() end
    return players
end

-- A slot or displayed label cannot identify an operation. Keep the public
-- row as the capability and check its submit fields against the publication.
local function published(row)
    return {route=row.route,answer=row.answer,value=row.value,decline=row.decline,
        more=row.more,name=row.name,data=row.data,preview=row.preview}
end

local function remember(current,rows)
    for _,row in ipairs(rows) do
        current[row] = Data.copy(published(row))
    end
end

function Binding.accepts(page,row)
    local issued = page.current[row]
    return issued and Data.same(issued,published(row))
end

-- Only the owning participant may issue child rows. They expire with
-- the same publication, even if the parent is still visible elsewhere.
function Binding.expand(page,row)
    if not page.current[row].more then return nil,"unavailable" end
    local branch,why = page.player:choices(row)
    if not branch then return nil,why end
    remember(page.current,branch.routes)
    return branch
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
    local current = setmetatable({},{__mode="k"})
    remember(current,routes)
    remember(current,answers)
    return {
        decision={},revision=state.revision,player=player,current=current,seat=seat,view=state.view,
        result=result,routes=routes,answers=answers,request=state.request,
    }
end

function Binding.open(session,game)
    local surface = game.surface
    if type(surface)=="function" then surface = surface(session) end
    local receiptFields = Receipt.fields(assert(surface,"supply a player surface"))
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
    local binding = {session=session,host=host,receiptFields=receiptFields}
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
