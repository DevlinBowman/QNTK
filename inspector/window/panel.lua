-- Mount the inspector independently of game resources. Keep active
-- sliders mounted while the host acknowledges their live changes.
local F = require("forma")
local Motions = require("inspector.inspection.motions")
local Fields = require("inspector.window.fields")
local Navigation = require("inspector.window.navigation")
local Report = require("inspector.window.report")
local Scroll = require("inspector.window.scroll")
local Tree = require("inspector.window.tree")
local Focus = require("inspector.window.focus")
local Theme = require("inspector.window.theme")
local Panel = {track=Focus.track}
Panel.__index = Panel
local ink,accent,muted = Theme.ink,Theme.mint,Theme.muted

local function label(font,text,color,width)
    return F.text {text=text,font=font,color=color,width=width,wrap="none",overflow="ellipsis"}
end

local function status(view,live)
    if view.picking then return "Click a target in the game. Esc cancels." end
    if view.message then return view.message end
    if view.inspect.tab~="motion" then return Report.status(live) end
    if view.applied then
        local change = ("%s = %.6g"):format(view.applied.path,view.applied.value)
        local when = view.preview=="looping" and "next loop" or "next play"
        return "Applied · "..change.." · "..when
    end
    if view.preview=="waiting" then return "Trigger "..Motions.title(view.state.name).." on "..view.label.." to loop." end
    if view.preview=="ready" then return "Loop replay repeats this target’s last play." end
    if view.preview=="looping" then return "Looping · Slider changes apply on the next pass." end
    if view.preview=="idle" then return "Sliders apply on drag. Arm loop waits for the first play." end
    if view.state then return "Sliders apply on drag. Type a value and press Return." end
    return "Waiting for a target"
end

function Panel:send(op,path,value,drag)
    self.serial = self.serial+1
    self.drag = drag
    if op=="set" then self.status:set("text","Applying…") end
    local scroll = self.live and (self.beforeHover or self.list.root:property("offset"))
    self.transmit {op=op,path=path,value=value,revision=self.view.revision,serial=self.serial,
        epoch=self.view.inspect.epoch,scroll=scroll}
end

local function title(page)
    local view = page.view
    if view.inspect.tab~="motion" then return page.live and page.live.title or "Live inspection" end
    if view.state then
        return (view.label or view.key).." only  ·  This session"
    end
    return view.label and (view.label.."  ·  No attached motion") or "No selection"
end

local function mount(page,offset)
    local view = page.view
    local header,bar,controls = Navigation.header(page),Navigation.bar(page),Navigation.controls(page)
    local motion = view.inspect.tab=="motion"
    local tree = not motion and Tree.body(page)
    local content = motion and Fields.body(page) or Report.body(page)
    local list = page.kit:scroll {id="fields",width=page.width,height=page.height-(motion and 255 or 212+tree.height),content=content}
    local location = tree or Navigation.selection(page,label(page.small,title(page),muted,page.width-120))
    local info = label(page.font,status(view,page.live),view.state and accent or muted,page.width)
    local parts = {gap=12,padding=18,header.body,bar.body}
    if not motion then parts[#parts+1]=controls.body end
    parts[#parts+1]=location.body
    parts[#parts+1]=list.body
    if motion then parts[#parts+1]=controls.body end
    parts[#parts+1]=info
    local root = page.ui:mount(F.column(parts))
    header.bind(root:child(1))
    bar.bind(root:child(2))
    controls.bind(root:child(motion and 5 or 3))
    location.bind(root:child(motion and 3 or 4))
    list:bind(root:child(motion and 4 or 5))
    page.list=list
    if motion then
        for i,bind in pairs(page.bindings) do bind(list.root:child(1):child(i)) end
    else
        Report.populate(page)
    end
    page.actions = {header,bar,controls,location}
    page.revealed,page.hover=nil,nil
    page.input = page.kit:input(page.ui)
    page.status = root:child(6)
    page.title = motion and root:child(3):child(1):child(1) or root:child(4)
    if offset then list.controller:to(offset) end
end

function Panel:resize(width,height)
    self.width,self.height = width-36,height
    self.redraw = true
end

function Panel:receive(view)
    if view.live and view.live.tab=="motion" then
        if view.live.epoch==self.view.inspect.epoch and not self.view.picking then
            self.status:set("text",view.live.caption or status(self.view))
        end
        return
    end
    if view.live then return Report.receive(self,view.live) end
    if view.revision==self.view.revision and view.serial then
        if view.serial<self.serial then return end
        if self.drag and view.applied and self.view.preview==view.preview then
            self.view=view
            self.status:set("text",status(view))
            return
        end
    end
    self.reselect = view.revision~=self.view.revision or view.inspect.epoch~=self.view.inspect.epoch
    if self.reselect then self.live,self.sent,self.beforeHover=nil,nil,nil end
    self.view,self.redraw = view,true
end

function Panel:draw()
    if self.redraw then
        self.input:cancel()
        local offset = not self.reselect and self.list.root:property("offset")
        mount(self,self.restore or offset)
        self.restore=nil
        self.redraw,self.reselect = false,false
    end
    Focus.paint(self,self.hover or (self.live and self.live.hot))
    Scroll.follow(self)
    self.ui:draw()
    self.input.nav:indicator {color=accent,width=1}
end

return function(height,transmit,width)
    local font = love.graphics.newFont(14)
    local kit = F.controls {font=font,color=ink,accent=accent,
        background=Theme.surface,hover=Theme.hot}
    function kit.theme.label(text,options)
        return F.text {font=options.font or font,text=text or "",color=options.color or ink,
            width=options.width-12,align="center",wrap="none",overflow="ellipsis"}
    end
    local page = setmetatable({ui=F.new(),view={inspect={tab="motion"}},serial=0,kit=kit,height=height,width=(width or 448)-36,
        font=font,heading=love.graphics.newFont(18),small=love.graphics.newFont(13),ink=ink,accent=accent,
        closed={},transmit=transmit},Panel)
    mount(page)
    return page
end
