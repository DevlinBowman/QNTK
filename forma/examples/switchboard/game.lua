-- A standalone puzzle uses ordinary Forma toggles as switches. Changing
-- one flips its horizontal neighbors. The game alone decides the win condition.
return function(F,font)
    local ui,kit=F.new(),F.controls {font=font}
    local switches,buttons={},{}
    local status=kit:badge {text="Turn on all five switches"}
    local function toggle(i)
        local button=switches[i]
        if button then
            button.value=not button.value
            button.root:set("selected",button.value)
        end
    end
    local function move(i)
        toggle(i-1)
        toggle(i+1)
        for _,button in ipairs(switches) do
            if not button.value then
                status:show("Turn on all five switches")
                return
            end
        end
        status:show("All five are lit!")
    end
    for i=1,5 do
        local button=kit:toggle {id="switch"..i,label=tostring(i),changed=function() move(i) end}
        buttons[i],switches[i]=button.body,button
    end
    local row=F.flex {width=360,tracks={F.fr(1),F.fr(1),F.fr(1),F.fr(1),F.fr(1)},gap=4,children=buttons}
    local name=kit:textfield {id="name",width=360,placeholder="Player name",limit=24}
    local root=ui:mount(F.column {gap=12,padding=14,name.body,row,status.body})
    name:bind(root:child(1))
    for i,button in ipairs(switches) do button:bind(root:child(2):child(i)) end
    status:bind(root:child(3))
    return ui,kit:input(ui),name,switches
end
