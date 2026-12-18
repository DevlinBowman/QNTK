-- Reconcile live rows under one scroll container. Keep counters, the
-- open ancestry and the user's scroll capture stable across range changes.
local F = require("forma")
local Tree = require("developer.window.tree")
local Theme = require("developer.window.theme")
local Scroll = require("developer.window.scroll")
local Report = {}

local function label(page,text,width,color)
    return F.text {font=page.font,text=text,width=width,wrap="none",overflow="ellipsis",color=color}
end

local function display(value)
    return (value:gsub(" → ","  ›  "))
end

local function contentFor(page,row,width)
    local name = math.floor(width*.51)
    local value = width-name-8
    local text = display(row.value)
    local title = (row.link and "›  " or "  ")..row.label
    local color = row.link and Theme.kind(row.kind) or Theme.muted
    if row.link and (page.font:getWidth(title)>name or page.font:getWidth(text)>value) then
        local detail = F.text {font=page.small,text=text,width=width,wrap="none",
            color=Theme.muted,overflow="ellipsis"}
        return F.column {gap=2,label(page,title,width,color),detail},Scroll.pitch
    end
    local height = page.live.capacity and Scroll.pitch or (row.link and 30 or 26)
    local body = F.flex {width=width,height=height-(row.link and 4 or 0),tracks={name,value},gap=8,align="center",
        label(page,title,name,color),label(page,text,value,page.ink)}
    return body,height
end

local function bindRow(page,index,row)
    local width = page.width-30-page.depth*page.step
    local content,height = contentFor(page,row,width)
    local button
    if row.link then
        button = page.kit:button {id="browse:"..index,width=width+16,height=height,content=content,draw=Theme.row,
            clicked=function() page:send("browse",index,page.live.version) end}
    end
    page.rowButtons[index]=button
    local function bind(visit)
        if page.depth>0 then visit=visit:child(2) end
        if button then
            button:bind(visit)
            visit = visit:child(1)
        end
        page.values[index] = visit:child(2)
    end
    local last = page.live.offset+index==page.live.total
    return Tree.wrap(page,button and button.body or content,page.depth,height,last),bind
end

function Report.body(page)
    if page.live and page.live.total>0 then return F.column {keyed=true} end
    local text = page.live and "No entries" or "Reading the next frame…"
    return F.column {label(page,text,page.width-22,page.ink)}
end

function Report.populate(page)
    page.values,page.rowButtons = {},{}
    if not page.live or page.live.total==0 then return end
    Scroll.populate(page,function(row,index) return bindRow(page,index,row) end)
end

function Report.status(live)
    if live and live.caption then return live.caption end
    if not live then return "Waiting for a frame" end
    local where = live.total..(live.total==1 and " item" or " items")
    local revision = live.revision and "Revision "..live.revision or "Live"
    if live.tab=="motions" then return "Choose a motion and target, or pick in the game." end
    return revision.."   ·   "..where.."   ·   Read only"
end

local function compatible(old,new)
    if not old or old.epoch~=new.epoch or old.title~=new.title then return false end
    if (old.total==0)~=(new.total==0) then return false end
    if old.back~=new.back or old.history~=new.history or old.forward~=new.forward then return false end
    if #old.tree~=#new.tree then return false end
    for i,name in ipairs(new.tree) do if old.tree[i]~=name then return false end end
    return true
end

local function sameRows(old,new)
    if old.offset~=new.offset or old.total~=new.total then return false end
    for i,row in ipairs(new.rows) do
        local previous = old.rows[i]
        if not previous or previous.link~=row.link or previous.label~=row.label then return false end
        if row.link and row.value~=previous.value then return false end
    end
    return true
end

function Report.receive(page,live)
    local options = page.view.inspect
    if live.epoch~=options.epoch or live.tab~=options.tab then return end
    local old = page.live
    page.live = live
    if not old then page.restore=live.scroll end
    if page.redraw or not compatible(old,live) then page.redraw=true; return end
    if not page.view.picking and Report.status(old)~=Report.status(live) then
        page.status:set("text",Report.status(live))
    end
    if not sameRows(old,live) then return Report.populate(page) end
    for i,row in ipairs(live.rows) do
        if old.rows[i].value~=row.value then page.values[i]:set("text",display(row.value)) end
    end
end

return Report
