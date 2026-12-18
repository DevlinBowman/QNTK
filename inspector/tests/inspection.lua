-- Drive public navigation through the real host channel. Record only
-- the overlay strokes so the fixture checks the game's viewport transform.
local function outlines()
    local g = love.graphics
    local rect,stats = g.rectangle,{count=0}
    function g.rectangle(mode,x,y,w,h)
        if mode=="fill" then return rect(mode,x,y,w,h) end
        assert(mode=="line")
        stats.count = stats.count+1
        stats.x,stats.y = g.transformPoint(x,y)
    end
    function stats:restore() g.rectangle=rect end
    return stats
end

local function field(page,name)
    for i,row in ipairs(page.rows) do
        if row.label==name then return row.value,i end
    end
    error("Missing "..name)
end

local function navigate(peer,state)
    return function(op,path,value)
        assert(peer:send {op=op,path=path,value=value,revision=state.revision})
        love.update(.01)
        state = assert(peer:poll()[1])
        love.draw()
        local frame = peer:poll()[1]
        -- A full journal can span multiple nonblocking socket reads.
        for _=1,8 do
            if frame or #peer.input==0 then break end
            love.update(0)
            frame = peer:poll()[1]
        end
        assert(not state.message,state.message)
        return frame and frame.live,state
    end
end

local function geometry(screen,go,lines)
    local page = go("tab","ui")
    assert(field(page,"label")=="Square e2" and field(page,"id")=="s15")
    assert(lines.x==364 and lines.y==516)
    local group = go("back")
    assert(group.total>64 and #group.rows==group.total)
    local _,index = field(group,"Square e8")
    local square = go("browse",index,group.version)
    assert(field(square,"label")=="Square e8")
    assert(go("root").title:find("root"))
    go("tab","motion")
    lines.count=0
    go("hits")
    assert(lines.count==#screen.ui:regions("action")+1)
    lines.count=0
    go("frames")
    assert(lines.count==#screen.ui:regions("action")+#screen.ui:inspect().nodes+1)
    go("hits")
    go("frames")
end

local function liveRun(go)
    go("tab","runtime")
    local root = go("root")
    local _,index = field(root,"Motion")
    local motion = go("browse",index,root.version)
    assert(field(motion,"name")=="rejected_drop" and field(motion,"status")=="playing")
    local _,nodes = field(motion,"nodes")
    local plan = go("browse",nodes,motion.version)
    assert(plan.total>0)
    go("tab","motion")
end

return function(screen,match,peer,state,playing)
    local decision,before = match.decision,match.session:save()
    local go = navigate(peer,state)
    if playing=='strata' then return require('inspector.tests.strata')(go,field,match) end
    local lines = outlines()
    assert(state.label=="Square e2")
    if playing then liveRun(go); lines:restore(); return end
    geometry(screen,go,lines)
    require("inspector.tests.focus")(go,field,peer,state,lines)
    local root = go("tab","runtime")
    assert(tonumber(field(root,"routes"):match("%d+"))==#match.routes)
    assert(field(root,"revision")==tostring(match.revision))
    local _,view = field(root,"view")
    local data = go("browse",view,root.version)
    assert(field(data,"turn")==tostring(match.view.turn))
    local _,board = field(data,"board")
    local squares = go("browse",board,data.version)
    assert(field(squares,"15")==tostring(match.view.board[15]))
    love.update(.25)
    love.draw()
    assert(peer:poll()[1].live.title==squares.title)
    go("tab","motion")
    love.keypressed("f2")
    assert(peer:poll()[1].picking)
    love.keypressed("escape")
    assert(not peer:poll()[1].picking)
    assert(match.session:save()==before and match.decision==decision)
    lines:restore()
    print("Inspector passed: scoped label, UI hierarchy, both overlays and live participant publication")
end
