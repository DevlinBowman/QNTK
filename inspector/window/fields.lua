-- Present the host's parameter contracts through Forma widgets. The
-- slider is a convenient range, while the number field allows finer input.
local F = require("forma")
local Theme = require("inspector.window.theme")
local Fields = {}

local function bounds(rule)
    local step = rule.unit=="s" and .001 or rule.unit=="units" and .1 or .01
    local low = rule.min or math.min(0,rule.value)
    local high = rule.max or math.max(1,rule.value*2,rule.default*3)
    if rule.exclusiveMin then low=low+step end
    if rule.exclusiveMax then high=high-step end
    return low,high,step
end

local function sorted(map)
    local keys = {}
    for key in pairs(map) do keys[#keys+1]=key end
    table.sort(keys)
    return keys
end

local function title(key)
    return (key:gsub("_"," "):gsub("^%l",string.upper))
end

local function controls(page,path,rule)
    local low,high,step = bounds(rule)
    local number = page.kit:numberfield {
        id="value:"..path,width=74,height=28,value=rule.value,limit=12,color=page.ink,
        min=rule.min,max=rule.max,
        changed=function(_,field)
            if page.input:focused()==field then
                page.status:set("text","Draft · Press Return to apply the number.")
            end
        end,
        submit=function(value) page:send("set",path,value) end,
    }
    local slider = page.kit:slider {
        id="slider:"..path,width=page.width-268,height=28,min=low,max=high,step=step,value=rule.value,
        changed=function(value)
            number.editor:select(0,#number.editor:value())
            number.editor:replace(("%.6g"):format(value))
            page:send("set",path,value,true)
        end,
    }
    local reset = page.kit:button {
        id="reset:"..path,label="Reset",draw=Theme.action,width=54,height=28,
        clicked=function() page:send("reset",path) end,
    }
    return slider,number,reset
end

local function addField(page,rows,key,path,rule)
    local slider,number,reset = controls(page,path,rule)
    local label = title(key)
    if rule.unit and rule.unit~="units" then label = label.." ("..rule.unit..")" end
    local name = F.text {text=label,font=page.font,color=page.ink,width=102,wrap="none",overflow="ellipsis"}
    rows[#rows+1] = F.flex {width=page.width-14,height=28,tracks={102,page.width-268,74,54},gap=8,align="center",name,slider.body,number.body,reset.body}
    local index = #rows
    page.bindings[index] = function(row)
        slider:bind(row:child(2))
        number:bind(row:child(3))
        reset:bind(row:child(4))
    end
end

local function append(page,rows,node,path)
    for _,key in ipairs(sorted(node.fields)) do
        local id = path=="" and key or path.."."..key
        addField(page,rows,key,id,node.fields[key])
    end
    for _,key in ipairs(sorted(node.children)) do
        local id = path=="" and key or path.."."..key
        local closed = page.closed[id]
        local button = page.kit:button {
            id="group:"..id,draw=Theme.action,label=(closed and "+   " or "−   ")..title(key),color=page.accent,
            height=28,width=page.width-14,clicked=function()
                page.closed[id] = not closed
                page.redraw = true
            end,
        }
        rows[#rows+1] = button.body
        page.bindings[#rows] = function(row) button:bind(row) end
        if not closed then append(page,rows,node.children[key],id) end
    end
end

function Fields.body(page)
    local rows = {gap=5}
    page.bindings = {}
    if page.view.state then append(page,rows,page.view.state.tree,"") end
    if #rows==0 then
        rows[1] = F.text {font=page.font,color=page.ink,width=page.width-26,
            text="Option-click an object in the game to inspect its motion. Or choose Pick, then click an object."}
    end
    return F.column(rows)
end

return Fields
