-- Drive the real controls with detached fixture pages. Hover a shared
-- identity, scroll to an offscreen match and navigate the open ancestry.
return function(Panel)
    local sent = {}
    local page = Panel(480,function(request) sent[#sent+1]=request end)
    local options = {tab="trace",epoch=3,frames=true}
    page:receive {revision=5,inspect=options}
    local function update(hot)
        local live = {tab="trace",epoch=3,version=17,title="Trace",offset=0,total=20,
            tree={"Trace","1 · begin Move","11 · begin Transfer"},kinds={[2]="begin",[3]="begin"},
            branches={[3]=1},rows={},back=true,hot=hot}
        for i=1,20 do
            live.rows[i]={label="Object #"..i,link=true,group=i,value="Square "..i}
        end
        live.rows[2].group=1
        live.rows[4].value="promotion=0, source=4, target=19, enabled=true"
        page:receive {live=live}
        page:draw()
    end
    local function point(button)
        local box=assert(button.root:visible_bounds())
        return box.x+box.width/2,box.y+box.height/2
    end
    update()
    assert(page.rowButtons[4].root:bounds().height>page.rowButtons[1].root:bounds().height)
    page:track(point(page.rowButtons[1]))
    page:draw()
    page:track(point(page.rowButtons[1]))
    page:draw()
    assert(#sent==1 and sent[1].op=="hover" and sent[1].path==1 and sent[1].value==17)
    assert(page.branchButtons[3].root:property("selected"))
    assert(page.rowButtons[2].root:property("selected"))
    page:track()
    page:draw()
    assert(sent[2].path==0 and not page.rowButtons[2].root:property("selected"))
    update(20)
    page:track()
    page:draw()
    assert(page.rowButtons[20].root:visible_bounds() and page.list.root:property("offset")>0)
    update()
    page:track()
    assert(page.list.root:property("offset")==0)
    local x,y=point(page.branchButtons[2])
    assert(page.input:press(x,y))
    page.input:release(x,y)
    assert(sent[3].op=="branch" and sent[3].path==2 and sent[3].value==17)
end
