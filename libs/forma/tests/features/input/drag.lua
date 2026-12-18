-- Exercise explicit drag attachment, independent state, and cancellation
-- using both an ordinary button and a custom action region.
local F = require("forma")

local function mount(body,options)
    local ui = F.new()
    local root = ui:mount(body)
    ui:draw()
    local pointer = F.pointer(ui)
    pointer:refresh()
    return F.gesture(pointer,options),ui,root
end

local function plain()
    local Button = F.button {}
    local item = Button {id="plain",width=40,height=20}
    local drag = F.drag {capture="on_claim",threshold=4}
    local attached = F.attach(F.draggable(item,drag),"inspect","test")
    local gesture,ui,owner = mount(attached)
    assert(not item:describe().behaviors and owner:behavior("inspect")=="test")
    assert(owner:behavior("drag")==drag)
    gesture:press(10,15)
    assert(gesture:move(13,15)=="press" and not gesture:pose() and not gesture.claim)
    assert(gesture:move(14,15)=="drag" and gesture.claim)
    local pose = gesture:pose()
    assert(pose.x==14 and pose.y==15 and pose.u==.25 and pose.v==.75)
    assert(pose.scale==1 and pose.angle==0)
    local x,y,angle,sx,sy,ox,oy = pose:placement(40,20)
    assert(x==14 and y==15 and angle==0 and sx==1 and sy==1 and ox==10 and oy==15)
    local phase,_,_,released = gesture:release(16,15)
    assert(phase=="drop" and not gesture:pose())
    assert(released==pose and released.x==16 and released.y==15)
    gesture:press(10,15)
    assert(gesture:release(10,15)=="click")
    ui:unmount()
end

local function custom()
    local ends,latest = 0,nil
    local function present(pose)
        latest = pose
        if not pose then ends = ends+1 end
    end
    local function count(pose,sample,state)
        state.count = (state.count or 0)+1
        pose.x = pose.x+state.count
    end
    local steps = {count,count,function(pose) pose.x = pose.x*2 end}
    local recipe = F.drag {anchor="center",hold=.2,behaviors=steps,present=present}
    steps[1] = nil
    local Face = F.visual {width=50,height=30,draw=function(_,region)
        region("item",0,0,50,30,"action")
    end}
    local gesture,ui = mount(F.draggable(Face,recipe) {})
    gesture:press(2,3)
    assert(gesture:move(2,3,.2)=="hold")
    local pose = assert(gesture:pose())
    assert(pose==latest and pose.x==8 and pose.u==.5 and pose.v==.5)
    gesture:move(10,3)
    assert(gesture:pose()==latest and pose.x==28)
    gesture:cancel()
    assert(not latest and ends==1 and not gesture:cancel())
    gesture:press(2,3)
    gesture:move(2,3,.2)
    local nextPose = assert(gesture:pose())
    assert(nextPose==latest and nextPose.x==8)
    ui:unmount()
    assert(gesture:move(21,3)=="cancelled" and not latest and ends==2)
end

local function gates()
    local calls = 0
    local Button = F.button {drag=F.drag {behaviors={function() calls = calls+1 end}}}
    local item = Button {id="token",width=20,height=20}
    local gesture,ui = mount(item,{grab=function() return false end})
    gesture:press(2,3)
    gesture:move(12,3)
    assert(not gesture:pose() and calls==0)
    gesture:cancel()
    ui:unmount()
    gesture,ui = mount(item)
    gesture:press(2,3)
    assert(gesture:release(12,3)=="drop" and calls==1)
    ui:unmount()
end

return function()
    love = {graphics=require("tests.support.graphics.canvas")()}
    assert(not package.loaded["forma.prefabs.motion"])
    assert(not pcall(F.drag,{behaviors={[2]=function() end}}))
    assert(not pcall(F.drag,{anchor="invalid"}))
    plain()
    custom()
    gates()
end
