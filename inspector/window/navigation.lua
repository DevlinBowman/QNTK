-- Keep inspection navigation above the scroll region. Use Forma controls
-- throughout so keyboard traversal and pointer capture share the same order.
local F = require("forma")
local Theme = require("inspector.window.theme")
local Motions = require("inspector.inspection.motions")
local Navigation = {}

local function action(page,op,text,width,disabled,selected)
    return page.kit:button {id=op,label=text,width=width,height=30,disabled=disabled or false,
        value=selected,draw=Theme.action,font=page.small,
        color=disabled and Theme.faint or (op=="save" or selected) and page.accent or page.ink,
        clicked=function() page:send(op) end}
end

local function row(widgets,gap,heading)
    local parts = {gap=gap}
    if heading then parts[1]=heading end
    for _,widget in ipairs(widgets) do parts[#parts+1]=widget.body end
    local function bind(root)
        for i,widget in ipairs(widgets) do widget:bind(root:child(i+(heading and 1 or 0))) end
    end
    return {body=F.row(parts),bind=bind}
end

function Navigation.header(page)
    local view = page.view
    local playing = view.preview=="waiting" or view.preview=="looping"
    local motion = view.inspect.tab=="motion"
    local width = page.width-246
    local widgets = {
        action(page,"hits","Hitboxes",80,false,view.inspect.hits),
        action(page,"frames","Layout",68,false,view.inspect.frames),
    }
    if motion then
        widgets[3] = page.kit:button {id="motions",label="Browse",width=78,height=30,
            draw=Theme.action,font=page.small,color=page.accent,
            clicked=function() page:send("tab","motions") end}
    elseif playing then
        widgets[3] = action(page,"loop",view.preview=="waiting" and "Disarm" or "Stop",78,false,true)
    end
    if widgets[3] then width=width-86 end
    widgets[#widgets+1] = action(page,"pick",view.picking and "Cancel" or "Pick",74,false,view.picking)
    local heading = F.text {font=page.heading,color=page.ink,width=width,
        text=width>=160 and "QNTK   /   Dev" or "QNTK"}
    return row(widgets,8,heading)
end

function Navigation.selection(page,title)
    local view = page.view
    local state = view.state
    local name = state and Motions.title(state.name).."  ·  "..state.tree.kind or ""
    local labels = {waiting="Disarm",idle="Arm loop",ready="Loop replay",looping="Stop loop"}
    local playing = view.preview=="waiting" or view.preview=="looping"
    local button = action(page,"loop",labels[view.preview] or "Loop",110,not view.preview,playing)
    local attachment = F.text {font=page.font,color=Theme.mint,width=page.width-120,
        wrap="none",overflow="ellipsis",text=name}
    return row({button},10,F.column {gap=3,title,attachment})
end

function Navigation.bar(page)
    local tab = page.view.inspect.tab
    local tabs = page.kit:segmented {
        id="tab",draw=Theme.tab,width=math.floor((page.width-12)/5),height=30,gap=3,value=tab=="motions" and "motion" or tab,
        items={{id="motion",label="Motion"},{id="ui",label="UI"},{id="runtime",label="Runtime"},
            {id="strata",label="Strata"},{id="trace",label="Trace"}},
        changed=function(tab) page:send("tab",tab) end,
    }
    return row({tabs},0)
end

function Navigation.controls(page)
    if page.view.inspect.tab=="motion" then
        local disabled = not page.view.state
        local width = math.floor((page.width-20)/3)
        return row({action(page,"reset","Reset all",width,disabled),
            action(page,"load","Load preset",width,disabled),
            action(page,"save","Save preset",width,disabled)},10)
    end
    local live = page.live or {}
    local width = math.floor((page.width-18)/4)
    return row({action(page,"history","Back",width,not live.history),
        action(page,"forward","Forward",width,not live.forward),
        action(page,"back","Up",width,not live.back),
        action(page,"root","Root",width,not live.back)},6)
end

return Navigation
