-- Own the companion's navigation and overlay switches. Snapshots
-- follow completed draws so input regions and geometry refer to one frame.
local Runtime = require("inspector.inspection.runtime")
local Layout = require("inspector.inspection.layout")
local overlay = require("inspector.inspection.overlay")
local Cursor = require("inspector.inspection.cursor")
local Rows = require("inspector.inspection.rows")
local Tree = require("inspector.inspection.tree")
local Focus = require("inspector.inspection.focus")
local Motions = require("inspector.inspection.motions")
local Browser = {}
Browser.__index = Browser
local moves = {root=true,back=true,history=true,forward=true,browse=true,branch=true}

function Browser.new(screen,preview,source)
    local cursors = {motions=Cursor.new(),motion=Cursor.new(),ui=Cursor.new(),runtime=Cursor.new(),
        strata=Cursor.new(),trace=Cursor.new()}
    return setmetatable({screen=screen,preview=preview,source=source,tab="motions",
        cursors=cursors,epoch=0,delay=0},Browser)
end

function Browser:reset()
    self.epoch,self.delay = self.epoch+1,0
    self.rows,self.links,self.highlight = nil,nil,nil
    self.steps,self.targets,self.remote,self.point = nil,nil,nil,nil
end

function Browser:select(owner)
    local ui = Cursor.new()
    ui.node = owner and owner:explain_bounds().path
    self.cursors.ui = ui
    if self.source and owner then
        self.cursors.strata = Cursor.new()
        local ok,id = pcall(owner.property,owner,"entity")
        if ok and type(id)=="number" and id>0 then
            self.cursors.strata.path = {"Objects",id}
        end
    end
    self:reset()
end

function Browser:options()
    return {tab=self.tab,epoch=self.epoch,hits=self.hits,frames=self.frames}
end

local function decision(self)
    local match = self.screen.layout.match
    return match and match.decision
end

function Browser:hover(request)
    if request.epoch~=self.epoch or request.value~=self.version then return end
    self.remote = self.frames and self.targets and self.targets[request.path] or nil
end

function Browser:scroll(request)
    if self.epoch~=request.epoch or not self.rows or not self.rows.report.capacity then return end
    local start = request.path
    if type(start)~="number" or start%1~=0 then return end
    self.cursors[self.tab].offset = Rows.clamp(start,self.rows.count)
    self.delay = 0
end

function Browser:navigate(request)
    local op = request.op
    if self.rows and self.epoch==request.epoch and type(request.scroll)=="number" then
        self.cursors[self.tab].scroll = math.max(0,request.scroll)
    end
    if op=="tab" and self.cursors[request.path] then
        self.tab = request.path
    elseif op=="hits" or op=="frames" then
        self[op] = not self[op]
        if op=="frames" then self.remote,self.delay=nil,0 end
        return true
    elseif moves[op] then
        if not self.rows then return true end
        local link
        if op=="browse" or op=="branch" then
            local links = op=="branch" and self.steps or self.links
            link = links[request.path]
            if op=="branch" and request.path==#links and #links>1 then link=links[#links-1] end
            if not link or request.value~=self.version or decision(self)~=self.decision then
                self:reset()
                return true
            end
            if link.region then return true,link.region,link.name end
            if link.edit then
                self.source.configuration:apply(link)
                self:reset()
                return true
            end
        end
        Cursor.move(self,op,link)
    else return false end
    self:reset()
    return true
end

-- A row number cannot authorize a click after a new decision or layout
-- has replaced its destination between frames.
local function sameLinks(before,after)
    if not before then return false end
    for i in pairs(before) do if not after[i] then return false end end
    for i,link in pairs(after) do
        local prior = before[i]
        if not prior or prior.key~=link.key or prior.path~=link.path or prior.object~=link.object then return false end
        if prior.edit~=link.edit or prior.setting~=link.setting or prior.value~=link.value then return false end
        if prior.entity~=link.entity or prior.name~=link.name or prior.tab~=link.tab then return false end
        if prior.route and not link.route then return false end
        if link.route and (not prior.route or #prior.route~=#link.route) then return false end
        for j,key in ipairs(link.route or {}) do if key~=prior.route[j] then return false end end
        if link.region and (not prior.region or link.region.owner~=prior.region.owner
            or link.region.key~=prior.region.key) then return false end
    end
    return true
end

local function read(self,cursor,report,regions,hover)
    if self.tab=="motions" then
        return Motions.read(regions,cursor,self.preview,hover)
    elseif self.tab=="runtime" then
        return Runtime(self.screen,cursor.path,cursor.offset,self.preview)
    elseif self.tab=="ui" then
        local rows,node = Layout.inspect(report,regions,cursor.node,cursor.offset,hover)
        cursor.node,cursor.parent,self.highlight = node.path,node.parent,node.bounds
        return rows
    elseif self.source then
        local ok,rows = pcall(self.source.read,self.source,self.tab,cursor,report,hover)
        if ok then return rows end
        local issue = Rows.new("Inspection unavailable",0)
        if tostring(rows):find("st_entities",1,true) then
            issue:add("Engine out of date","Run qntk build and restart")
        else
            issue:add("Read failed",tostring(rows))
        end
        return issue
    end
    return Rows.new("No Strata session",0)
end

function Browser:sample(report,regions,hover)
    local cursor = self.cursors[self.tab]
    self.rows = read(self,cursor,report,regions,hover)
    local start = Rows.clamp(cursor.offset,self.rows.count)
    if start~=cursor.offset then
        cursor.offset = start
        self.rows = read(self,cursor,report,regions,hover)
    end
    local page,links = self.rows:publish()
    local steps = Tree.build(self.tab,cursor,self.rows,report)
    local current = decision(self)
    if current~=self.decision or self.start~=page.offset or not sameLinks(self.links,links)
        or not sameLinks(self.steps,steps) then
        self.start=page.offset
        self.remote=nil
        self.version=(self.version or 0)+1
        self.decision=current
    end
    self.steps,self.links,page.version = steps,links,self.version
    self.targets = Focus.publish(page,links,steps,hover)
    page.epoch,page.tab = self.epoch,self.tab
    page.scroll = cursor.scroll
    page.back = #steps>1
    page.history,page.forward = #cursor.past>0,#cursor.future>0
    return page
end

local function paint(self,session,regions,report,hover,box)
    local selected
    if self.tab=="ui" then selected = self.highlight
    elseif session.owner and session.owner:alive() then selected = session.owner:visible_bounds() end
    local boxes
    if self.frames then
        local target = decision(self)==self.decision and self.remote or nil
        boxes = Focus.boxes(report,target,hover)
    end
    overlay(self.screen,self.hits and regions,self.frames and report.nodes,selected,
        session.picking and box,boxes)
end

function Browser:draw(session,dt)
    self.delay = math.max(0,self.delay-dt)
    local ui,layout = self.screen.ui,self.tab=="ui"
    local objects = self.tab=="strata" and self.cursors.strata.path[1]=="Objects"
    local report = (self.frames or (self.delay==0 and (layout or objects or self.tab=="trace"))) and ui:inspect()
    local hover,box
    if self.frames or session.picking then hover,box=Focus.pointer(self.screen,self.frames and report) end
    local path = hover and hover.path
    local changed = path~=self.point
    self.point = path
    local sample = (self.delay==0 or changed) and self.tab~="motion"
    local regions = (self.hits or (sample and (layout or self.tab=="motions"))) and ui:regions("action") or {}
    local page
    if sample then
        page = self:sample(report,regions,hover)
        self.delay = .2
    elseif changed and self.tab=="motion" then
        page = {epoch=self.epoch,tab=self.tab,caption=Focus.describe(hover)}
    end
    if self.hits or self.frames or layout or session.picking then
        paint(self,session,regions,report,hover,box)
    end
    return page
end

return Browser
