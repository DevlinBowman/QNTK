-- Resolve picks against the current UI and keep edits bound to the
-- selected visit. The remote panel can only act on this selection.
local Motion = require("developer.motion")
local Browser = require("developer.inspection.browser")
local Motions = require("developer.inspection.motions")
local Session = {}
Session.__index = Session

function Session.new(screen,preset,preview,source)
    local cache = {}
    return setmetatable({screen=screen,preset=preset,preview=preview,revision=0,cache=cache,
        browser=Browser.new(screen,preview,source)},Session)
end

function Session:clearSelection()
    if self.preview then self.preview:select(nil,nil) end
    self.owner,self.editor,self.key,self.label = nil,nil,nil,nil
    self.browser:select(nil)
    if self.browser.tab=="motion" then self.browser.tab="motions" end
    self.revision = self.revision+1
end

function Session:view(message)
    local state = self.editor and self.editor:inspect()
    if (self.editor and not state) or (self.owner and not self.owner:alive()) then
        self:clearSelection()
        message = "Target changed. Pick again."
    end
    self.previewMode = self.preview and self.preview:mode()
    return {revision=self.revision,key=self.key,state=state,message=message,picking=self.picking,
        preview=self.previewMode,inspect=self.browser:options(),label=self.label}
end

function Session:update()
    if self.owner and not self.owner:alive() then return self:view() end
    if self.editor and not self.editor:current() then return self:view() end
    if not self.preview then return end
    local issue = self.preview:advance()
    if issue or self.previewMode~=self.preview:mode() then return self:view(issue) end
end

function Session:stopPreview()
    if self.preview then self.preview:stop() end
end

local function selectEditor(self,owner,name)
    local entries = self.cache[owner] or {}
    local existing = entries[name]
    if existing and existing:current() then return existing end
    local editor = Motion.open(owner,name)
    if editor then
        entries[name] = editor
        self.cache[owner] = entries
    end
    return editor
end

function Session:togglePick()
    self.picking = not self.picking
    return self:view()
end

function Session:pick(x,y)
    self.picking = false
    local key,owner = self.screen:hit(x,y,"action")
    if not owner then
        local u,v = self.screen:localPoint(x,y)
        local nodes = self.screen.ui:inspect(u,v).nodes
        if not nodes[1] then return self:view("Outside the layout. Pick another object.") end
        self:clearSelection()
        self.browser.tab,self.browser.cursors.ui.node = "ui",nodes[#nodes].path
        return self:view()
    end
    self:select(key,owner)
    local tab = self.browser.tab
    if tab=="motion" or tab=="motions" then
        self.browser.tab = self.editor and "motion" or "ui"
    elseif tab=="runtime" then self.browser.tab="ui" end
    return self:view()
end

function Session:select(key,owner,name)
    -- Retain the original recipe across re-selection even if Forma collects
    -- an unreferenced handle. Retire entries with their mounted visits.
    for visit in pairs(self.cache) do
        if not visit:alive() then self.cache[visit]=nil end
    end
    if not name then
        local choices = Motion.names(owner)
        if #choices==1 then name=choices[1] end
    end
    self.owner,self.editor,self.key = owner,name and selectEditor(self,owner,name),key
    self.label = Motions.label(owner,key)
    self.browser:select(owner)
    if self.preview then
        self.preview:select(self.editor and owner,self.editor and self.editor:inspect().name)
    end
    self.revision = self.revision+1
end

local function edit(self,request)
    if request.op=="loop" and self.preview then
        self.preview:toggle()
        return true
    end
    if request.op=="set" then return self.editor:set(request.path,request.value) end
    if request.op=="reset" then return self.editor:reset(request.path) end
    if request.op=="save" or request.op=="load" then return self.preset(request.op,self.editor) end
    return nil,"Unknown operation"
end

function Session:request(request)
    if request.revision~=self.revision then return self:view("Selection changed") end
    if request.op=="pick" then return self:togglePick() end
    if request.op=="tab" and request.path=="motion" and not self.editor then request.path="motions" end
    local handled,region,name = self.browser:navigate(request)
    if region and region.owner:alive() and region.owner:accepts_action(region.key) then
        self:select(region.key,region.owner,name)
        if self.editor then self.browser.tab="motion" end
    end
    if handled then return self:view() end
    if not self.editor or not self.editor:inspect() then return self:view("Pick an object") end
    local safe,ok,reason = pcall(edit,self,request)
    if not safe or not ok then return self:view(tostring(safe and reason or ok)) end
    local status = {save="Preset saved",load="Preset loaded",reset="Reset to original"}
    local view = self:view(status[request.op])
    if request.op=="set" and view.state then
        view.applied = {path=request.path,value=view.state.overrides[request.path]}
    end
    return view
end

return Session
