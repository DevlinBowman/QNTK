-- Two motions share one visit. Exercise explicit choice from the UI tree,
-- the catalog and recent plays, independent of alphabetical pick order.
local F = require("forma")
local motion = require("forma.prefabs.motion")
local Preview = require("inspector.host.preview")
local Session = require("inspector.host.session")

local function mounted()
    local cell = F.button {} {id="unit",width=80,height=80}
    cell = F.attach(cell,"capture",motion.bounce {})
    cell = F.attach(cell,"drop",motion.rebound {})
    local ui = F.new()
    local owner = ui:mount(cell)
    ui:draw()
    local latest,play
    local function mount(layout)
        layout.playback(nil,nil,nil,function(_,name)
            latest = name
            return {status=function() return "finished" end}
        end)
        return {layout=layout,ui=ui,viewport=function() return 0,0,1 end,hit=function() return "unit",owner end}
    end
    local screen,preview = Preview.mount(mount,{playback=function(_,_,_,bind) play=bind end})
    return ui,owner,play,Session.new(screen,nil,preview),function() return latest end
end

local function controls(Panel,session)
    local page
    page = Panel(480,function(request) page:receive(session:request(request)) end)
    local function refresh()
        local live = session.browser:draw(session,.3)
        if live then page:receive({live=live}) end
        page:draw()
    end
    local function choose(label)
        for i,row in ipairs(page.live.rows) do
            if row.label==label then
                local r = page.rowButtons[i].root:visible_bounds()
                local x,y = r.x+r.width/2,r.y+r.height/2
                assert(page.input:press(x,y))
                page.input:release(x,y)
                return refresh()
            end
        end
        error("Missing motion row "..label)
    end
    return page,refresh,choose
end

return function(Panel)
    local ui,owner,play,session,latest = mounted()
    local page,refresh,choose = controls(Panel,session)
    page:receive(session:pick(1,2))
    assert(not page.view.state and page.view.inspect.tab=="ui")
    refresh()
    choose("Drop")
    assert(page.view.state.name=="drop")
    page:send("tab","motions")
    refresh()
    choose("Capture")
    choose("unit")
    assert(page.view.state.name=="capture" and page.view.preview=="idle")
    play(owner,"capture",{})
    play(owner,"drop",{})
    page:receive(session:view())
    assert(page.view.preview=="ready")
    page:send("loop")
    session:update()
    assert(latest()=="capture")
    page:send("tab","motions")
    refresh()
    page:send("root")
    refresh()
    assert(page.live.rows[1].value:find("Drop"))
    choose("unit")
    assert(page.view.state.name=="drop" and page.view.preview=="ready")
    ui:unmount()
end
