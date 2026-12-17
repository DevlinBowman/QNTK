-- Route nested wheel remainder, thumb capture and one-finger scrolling
-- through published scroll regions and the current modal boundary.
local function eligible(router,b)
    return b.owner:alive() and (not router.nav.filter or router.nav.filter(b))
end

local function controller(router,b)
    local widget=router.owners[b.owner]
    if widget and eligible(router,b) then return widget.controller end
end

local function at(router,channel,x,y)
    channel:refresh()
    local _,_,b=channel:pick(x,y)
    if b then return controller(router,b) end
end

local function axis(scroll,x,y)
    local box=scroll.root:bounds("presented")
    local p=scroll.root:measurement()
    if p.vertical then return (y-box.y)*p.view/math.max(1,box.height) end
    return (x-box.x)*p.view/math.max(1,box.width)
end

local function capture(router,scroll,x,y,thumb)
    local claim=router.ui:capture("pointer",scroll.root)
    scroll:press(axis(scroll,x,y),thumb)
    router.scrolling={claim=claim,scroll=scroll}
end

local function swipe(router,x,y,dt)
    local state=router.scrolling
    if state.claim:status()~="held" then return router:cancel() end
    state.scroll:move(axis(state.scroll,x,y),dt)
    return true
end

local function pointer(Router)
    function Router:wheel(x,y,delta)
        self.viewports:refresh()
        local child
        for _,b in ipairs(self.viewports.items) do
            local scroll=controller(self,b)
            if scroll and x>=b.x and y>=b.y and x<b.x+b.width and y<b.y+b.height
                and (not child or b.owner:contains(child)) then
                child=b.owner
                delta=scroll:wheel(delta)
                if math.abs(delta)<1e-9 then return 0 end
            end
        end
        return delta
    end

    function Router:thumb(x,y)
        local scroll=at(self,self.thumbs,x,y)
        if scroll then capture(self,scroll,x,y,true) return true end
    end

    function Router:pan(x,y,dt) return swipe(self,x,y,dt) end
    function Router:end_scroll(cancel)
        local state=self.scrolling
        if not state then return end
        state.scroll:release(cancel)
        if cancel then state.claim:cancel() else state.claim:release() end
        self.scrolling=nil
        return true
    end

end

local function keyboard(Router)
    function Router:scroll_key(key)
        if key~="pageup" and key~="pagedown" and key~="home" and key~="end" then return end
        local _,focus=self:focused()
        local owner=focus and focus.owner or self.ui:focused()
        if not owner then return end
        for _,b in ipairs(self.viewports.items) do
            local scroll=controller(self,b)
            if scroll and b.owner:contains(owner) then
                scroll:key(key)
                return true
            end
        end
    end
end

return function(Router)
    pointer(Router)
    keyboard(Router)
    function Router:touchpressed(id,x,y)
        if self.finger then return false end
        self:cancel()
        local scroll=at(self,self.viewports,x,y)
        if not scroll then return false end
        self.finger={id=id,x=x,y=y,scroll=scroll}
        return true
    end

    function Router:touchmoved(id,x,y,dt)
        local f=self.finger
        if not f or f.id~=id or not f.scroll.root:alive() then return false end
        if not self.scrolling and (x-f.x)^2+(y-f.y)^2>=64 then capture(self,f.scroll,f.x,f.y,false) end
        if self.scrolling then return swipe(self,x,y,dt) end
        return true
    end

    function Router:touchreleased(id,x,y)
        if not self.finger or self.finger.id~=id then return false end
        local ok=self:touchmoved(id,x,y)
        self.finger=nil
        if self:end_scroll(not ok) then return true end
        if ok and self:press(x,y) then return self:release(x,y) end
        return false
    end
end
