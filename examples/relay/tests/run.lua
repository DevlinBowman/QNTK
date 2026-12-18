-- Exercise the same match through both presentations, including a suspended
-- response, an interrupt and a saved game reopened by the other participant.
local Q = require("qntk")
local game = require("game")
local Input = require("ui.input")
local function open(store)
    return assert(Q.match(game,{backend=store or Q.memoria.memory()}))
end

local function fire(grouped)
    local store = Q.memoria.memory()
    local m = open(store)
    local u = m:controls()
    local input = Input.new(u)
    local before = m.session:save()
    assert(#u.routes==7 and not m.session:submit(1,"Fire",{1,3}))
    assert(not m.session:submit(1,"Fire",{2,4}) and not m.session:submit(2,"Charge",{}))
    assert(not m.session:submit(2,"Shield",{}))
    if grouped then
        input:activate("mode")
        assert(input:activate("Core"))
    end
    local item = input:items()[3]
    assert(item.row==u.routes[3])
    input:point(item.key)
    assert(input.preview.incoming.cost==3 and input.preview.board[1].energy==0)
    assert(m.session:save()==before and input:activate(item.key))
    assert(u.seat==2 and u.request and not u:play(item.row))
    assert(not m.host:client(1):decision().state.request)
    local shield,old = u.routes[1],u.answers[2]
    assert(shield.name=="Shield" and u:play(shield))
    assert(#u.routes==0 and not u:play(old) and u.view.reserve==0)
    assert(m.host:client(1):view().reserve==1 and m.session:project(1,2,"shields")==nil)
    local pending=m.session:save()
    m:close()
    local resumed=open(store)
    assert(resumed.session:save()==pending)
    return resumed
end

local function divert(grouped)
    local m = fire(grouped)
    local u = m:controls()
    assert(u.request and u.view.reserve==0 and u.seat==2 and not u:play({value=2}))
    local answer = u.answers[2]
    local preview = assert(u:preview(answer))
    assert(preview.board[2].escort==0 and u.view.board[2].escort==2)
    assert(u:play(answer) and u.seat==2 and not u.request)
    local hit = u.view.hits[1]
    assert(hit.target=="Escort" and hit.applied==2 and hit.cost==3)
    assert(u.view.board[1].energy==1 and u.view.board[2].core==5)
    assert(#u.view.losses==1 and u.view.rewards[1].gain==1)
    local causes = hit.evidence.causes
    assert(#causes==2 and #u:consequences(causes[2].occurrence).rewards==1)
    assert(u:play(u.routes[#u.routes]) and u.view.board[2].energy==5)
    assert(u.view.reserve==1 and #u.routes==2 and u.routes[1].data.cost==1)
    local saved = m.session:save()
    assert(m.session:replay():save()==saved)
    m:close()
    return saved
end
assert(divert(true)==divert(false))

local function finish()
    local m = open()
    local u = m:controls()
    local function play(name,cost)
        for _,row in ipairs(u.routes) do
            if row.name==name and (not cost or row.data.cost==cost) then return u:play(row) end
        end
    end
    assert(play("Fire",1) and u:play(u.answers[1]))
    assert(u.view.hits[1].applied==0 and #u.view.losses==0)
    assert(play("Fire",3) and u:play(u.answers[3]))
    assert(play("Charge") and play("Charge"))
    assert(play("Charge") and play("Fire",2) and u:play(u.answers[3]))
    assert(u.result=="Player 2 wins" and #u.routes==0)
    assert(u:restart() and not u.result and #u.view.hits==0)
    m:close()
end
finish()

love = {}
local g = require("tests.support.graphics.surfaces")()
function g.getDimensions() return 640,500 end
local m = open()
local screen = Q.screen(require("ui.screen")(m:controls()))
local function click(row)
    screen:draw()
    local y = 45+row*47
    screen:pointer("mouse","mouse",1,"press",355,y)
    screen:pointer("mouse","mouse",1,"release",355,y)
end
click(8)
click(1)
click(3)
assert(m.request and m.seat==2)
click(1)
click(3)
assert(m.view.hits[1].applied==2)
screen:close()
m:close()
print("Relay payments, private interrupts, resume, consequences, both layouts and victory passed")
