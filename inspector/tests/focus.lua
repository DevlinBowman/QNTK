-- Exercise linked inspection over the actual host channel. The pointer
-- here is a Lua fixture and never touches a desktop input device.
local function browse(go,page,index)
    return go("browse",index,page.version)
end

local function pointer(peer,state,lines)
    local mouse,has = love.mouse,love.window.hasMouseFocus
    local x,y
    love.mouse={getPosition=function() return x,y end}
    love.window.hasMouseFocus=function() return x~=nil end
    local function frame(u,v)
        x,y=u,v
        love.update(.01)
        love.draw()
        local message = peer:poll()[1]
        return message and message.live
    end
    local function highlight(page,group)
        assert(peer:send {op="hover",epoch=page.epoch,value=page.version,path=group,revision=state.revision})
        lines.count=0
        assert(not frame())
        return lines.count
    end
    local function restore()
        love.mouse,love.window.hasMouseFocus=mouse,has
    end
    return frame,highlight,restore
end

local function checkLinks(go,field,list)
    local _,index = field(list,"Object #3")
    local object = browse(go,list,index)
    assert(object.tree[3]:find("Square a1"))
    local _,ui = field(object,"UI")
    local visit = browse(go,object,ui)
    assert(visit.tab=="ui" and field(visit,"entity")=="3")
    local origin = go("history")
    assert(origin.tab=="strata" and origin.title==object.title)
    local again = go("forward")
    assert(again.tab=="ui")
    local _,entity = field(again,"entity")
    local linked = browse(go,again,entity)
    assert(linked.title==object.title and linked.tab=="strata")
    local parent = go("branch",2,linked.version)
    assert(#parent.tree==2 and parent.tree[2]=="Objects")
end

return function(go,field,peer,state,lines)
    local frame,highlight,restore = pointer(peer,state,lines)
    go("tab","strata")
    go("frames")
    local list = go("back")
    local _,index = field(list,"Object #3")
    local group = assert(list.rows[index].group)
    local baseline = highlight(list,0)
    assert(highlight(list,group)==baseline+1)
    assert(lines.x==44 and lines.y==596)
    assert(highlight(list,0)==baseline)
    local other = frame(404,76)
    local label,row = field(other,"Object #63")
    assert(label=="Square e8" and other.hot==other.rows[row].group and other.offset==0 and row==63)
    assert(other.caption:find("Square e8"))
    local back = frame()
    assert(back.offset==0 and not back.hot and not back.caption)
    assert(highlight({epoch=list.epoch,version=list.version-1},group)==baseline)
    checkLinks(go,field,back)
    local root = go("tab","strata")
    local _,picked = field(root,"Object #15")
    browse(go,root,picked)
    go("frames")
    go("tab","motion")
    restore()
end
