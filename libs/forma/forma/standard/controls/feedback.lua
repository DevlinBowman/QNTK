-- Keep transient feedback out of focus order. Hosts advance time and
-- decide which contextual signal or message the player should see.
local function timer(F,kit,kind,o)
    local hover=kind=="tooltip" or kind=="contexthint"
    local w=kit:widget(kind,o,F.column {keyed=true})
    local label=kit.theme.label(o.text or "",o)
    local panel=F.panel {padding=o.padding or 6,color=o.background or kit.theme.base,
        radius=o.radius or 0,width=o.width,label}
    function w:hide()
        self.elapsed,self.visible,self.pending=0,false,false
        self.root:reconcile {}
    end
    function w:show(text)
        self.elapsed,self.visible,self.pending=0,true,false
        if not self.root:item("message") then self.root:reconcile {F.key("message",panel)} end
        self.root:item("message"):child(1):set("text",text or o.text or "")
    end
    function w:point(over)
        if not over then return self:hide() end
        if not self.visible and not self.pending then self.pending,self.elapsed=true,0 end
    end
    function w:advance(dt)
        if self.pending then
            self.elapsed=self.elapsed+dt
            if self.elapsed>=(o.delay or .4) then self:show() end
        elseif self.visible and (o.duration or kind=="toast") then
            self.elapsed=self.elapsed+dt
            if self.elapsed>=(o.duration or 3) then self:hide() end
        end
    end
    function w:connect()
        if not hover and o.text and o.text~="" then self:show() end
    end
    return w
end

local function spinner(F,kit,o)
    local ink=o.color or kit.theme.accent
    local Ring=F.visual {properties={phase=0},draw=function(c)
        local g=love.graphics
        for i=0,7 do
            local angle=c.phase+i*math.pi/4
            local x,y=c.width*(.5+.36*math.cos(angle)),c.height*(.5+.36*math.sin(angle))
            g.setColor(ink[1],ink[2],ink[3],(i+1)/8)
            g.rectangle("fill",x-1,y-1,2,2)
        end
    end}
    local w=kit:widget("spinner",o,Ring {width=o.size or 24,height=o.size or 24})
    function w:advance(dt)
        if not o.reduced_motion then self.root:set("phase",(self.root:property("phase")+dt*5)%(2*math.pi)) end
    end
    return w
end

return function(F,kit)
    for _,kind in ipairs({"tooltip","contexthint","toast","notification","validation","badge"}) do
        kit[kind]=function(self,o) return timer(F,self,kind,o) end
    end
    function kit:spinner(o) return spinner(F,self,o or {}) end
    function kit:progress(o)
        local w=self:widget("progress",o,F.meter {width=o.width,height=o.height,value=o.value or 0})
        function w:set(value)
            self.root:set("value",value)
            return self:publish(value)
        end
        return w
    end
end
