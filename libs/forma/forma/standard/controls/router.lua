-- Translate host events once for all controls, including capture outside a
-- slider and exclusive editing. Modal filters share Forma's focus stack.
local same = require("forma.standard.input.pointer.hover").same
local gamepadKey = require("forma.standard.input.gamepad")
local Router={}
Router.__index=Router

local function localPoint(owner,x,y)
    local box=owner:bounds("presented")
    local size=owner:bounds()
    return (x-box.x)*size.width/box.width,(y-box.y)*size.height/box.height
end

function Router:focused()
    local b=self.nav:resolve()
    return b and self.owners[b.owner],b
end

function Router:cancel()
    self.finger=nil
    self:end_scroll(true)
    if self.claim then
        self.claim:cancel()
        self.claim,self.source=nil,nil
    end
end

function Router:push(dialog,content)
    self:cancel()
    self.dialogs[#self.dialogs+1]=dialog
    self.nav:modal(function(b) return content:alive() and content:contains(b.owner) end)
end

function Router:pop(dialog)
    assert(self.dialogs[#self.dialogs]==dialog,"close the top modal first")
    self:cancel()
    table.remove(self.dialogs)
    self.nav:modal(nil)
end

function Router:press(x,y)
    self:cancel()
    self.viewports:refresh()
    if self:thumb(x,y) then return true end
    self.pointer:refresh()
    local _,owner,b=self.nav:pick(x,y)
    self.nav:focus(b)
    local widget=owner and self.owners[owner]
    if not widget then return false end
    self.claim,self.source=self.ui:capture("pointer",owner),b
    if widget.press then widget:press(localPoint(owner,x,y)) end
    return true
end

function Router:move(x,y)
    if self.scrolling then return self:pan(x,y) end
    self.pointer:refresh()
    local _,owner=self.nav:pick(x,y)
    self.pointer:hover(owner)
    if self.claim then
        if self.claim:status()~="held" or not self.pointer:eligible(self.source) then return self:cancel() end
        local from=self.source.owner
        local widget=self.owners[from]
        if widget and widget.move then widget:move(localPoint(from,x,y)) end
    end
end

function Router:release(x,y)
    if self.scrolling then
        self:pan(x,y)
        return self:end_scroll(false)
    end
    if not self.claim then return false end
    self:move(x,y)
    if not self.claim then return false end
    local b=self.source
    self.claim:release()
    self.claim,self.source=nil,nil
    local _,owner,target=self.nav:pick(x,y)
    local widget=self.owners[b.owner]
    if same(target,b) and widget and widget.activate then return widget:activate() end
    return true
end

function Router:key(key,mod,shift)
    self.viewports:refresh()
    local widget=self:focused()
    if widget and widget.key and widget:key(key,mod,shift) then return true end
    if self:scroll_key(key) then return true end
    if key=="return" or key=="space" or key=="kpenter" then
        if widget and widget.activate then return widget:activate() end
        return false
    end
    if key=="escape" and #self.dialogs>0 then
        self.dialogs[#self.dialogs]:hide()
        return true
    end
    if key=="a" or key=="b" then return false end
    return self.nav:key(key,shift)
end

function Router:gamepad(key)
    local k=gamepadKey(key)
    if k then return self:key(k) end
end

function Router:textinput(text)
    local widget=self:focused()
    if widget and widget.editor then return widget.editor:textinput(text) end
end

function Router:textedited(text,start,length)
    local widget=self:focused()
    if widget and widget.editor then return widget.editor:compose(text,start,length) end
end

function Router:semantics()
    return self.nav:describe(function(key,owner)
        local widget=self.owners[owner]
        if widget then
            return {role=widget.kind,label=widget.options.label or key,value=widget.value,
                description=widget.options.description}
        end
    end)
end

require("forma.standard.controls.scrolling")(Router)
return function(F,ui,owners)
    local pointer=F.pointer(ui)
    return setmetatable({pointer=pointer,thumbs=F.pointer(ui,"scrollbar"),viewports=F.pointer(ui,"scroll"),
        nav=F.navigation(pointer),dialogs={},ui=ui,owners=owners},Router)
end
