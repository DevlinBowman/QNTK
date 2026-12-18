-- Drive the real scrollbar through a long host-side list. A change of
-- transport range must keep the mounted scroll thumb and history intact.
local Browser = require("developer.inspection.browser")

local function send(browser,panel,request)
    if request.op=="scroll" then return browser:scroll(request) end
    assert(browser:navigate(request))
    panel:receive {revision=1,inspect=browser:options()}
end

local function frame(browser,panel)
    local live = browser:sample()
    panel:receive {live=live}
    panel:draw()
    return live
end

local function dragToEnd(browser,panel)
    local list = panel.list
    local thumb
    for _,region in ipairs(panel.ui:regions("scrollbar")) do
        if region.owner==list.root then thumb=region end
    end
    local x,y = thumb.x+thumb.width/2,thumb.y+thumb.height/2
    assert(panel.input:press(x,y))
    panel.input:move(x,y+100)
    panel:draw()
    local middle = frame(browser,panel)
    assert(middle.offset>0 and panel.list==list and panel.input.scrolling)
    panel.input:move(x,y+1000)
    panel:draw()
    local last = frame(browser,panel)
    assert(last.offset+#last.rows==last.total and last.rows[#last.rows].label=="1000")
    assert(panel.rowButtons[#last.rows].root:visible_bounds())
    panel.input:release(x,y+1000)
    return last
end

return function(Panel)
    local items = {}
    for i=1,1000 do items[i]={row=i} end
    local browser = Browser.new({ui={stats=function() return items end},layout={}})
    local panel
    panel = Panel(720,function(request) send(browser,panel,request) end)
    send(browser,panel,{op="tab",path="runtime"})
    local root = frame(browser,panel)
    panel:send("browse",1,root.version)
    local list = frame(browser,panel)
    assert(list.total==1000 and #list.rows<list.total)
    assert(panel.status:property("text")=="Live   ·   1000 items   ·   Read only")
    for _,r in ipairs(panel.ui:regions("action")) do
        assert(r.key~="previous" and r.key~="next")
    end
    local bounds=panel.list.root:visible_bounds()
    panel.input:wheel(bounds.x+20,bounds.y+30,-28)
    panel:draw()
    assert(panel.list.root:property("offset")>20*46)
    local last = dragToEnd(browser,panel)
    browser:scroll {epoch=last.epoch-1,path=0}
    assert(browser:sample().offset==last.offset)
    local offset = panel.list.root:property("offset")
    panel:send("browse",#last.rows,last.version)
    assert(frame(browser,panel).rows[1].value=="1000")
    panel:send("history")
    frame(browser,panel)
    assert(panel.list.root:property("offset")==offset)
    panel.list.controller:key("home")
    panel:draw()
    assert(frame(browser,panel).rows[1].label=="1")
    print("Continuous scrolling passed: wheel, thumb capture, last row, stale request and Back")
end
