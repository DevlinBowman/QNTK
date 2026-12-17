-- Retain pane contents while resizing. Drag deltas are relative to the
-- grip's current location, including changes since the previous frame.
local function clamp(value,low,high)
    return math.max(low,math.min(high,value))
end

local function panes(F,kit,o,window)
    local gripSize=o.grip or 10
    local grip=kit.theme.face("grip",o) {id=o.id}
    local function measure(m)
        local w,h=m.width,m.height
        local boundary=clamp(m.props.divider,0,math.max(0,w-gripSize))
        if window then
            m:measure(1,w,h,nil,"both")
            m:measure(2,gripSize,gripSize,nil,"both")
        else
            m:measure(1,boundary,h,nil,"both")
            m:measure(2,math.max(0,w-boundary-gripSize),h,nil,"both")
            m:measure(3,gripSize,h,nil,"both")
        end
        return w,h,{boundary=boundary}
    end
    local Frame=F.layout {properties={divider=0},measure=measure,
        arrange=function(a,p)
            a:clip()
            a:place(1,0,0)
            if window then a:place(2,a.width-gripSize,a.height-gripSize)
            else
                a:place(2,p.boundary+gripSize,0)
                a:place(3,p.boundary,0)
            end
        end}
    local width,height=o.width or 320,o.height or 200
    local children=window and {assert(o.content),grip} or {assert(o.first),assert(o.second),grip}
    local widget=kit:widget(window and "window" or "splitpane",o,
        Frame {width=width,height=height,divider=o.value or width/2,children=children})
    function widget:connect(root) self:register(root:child(#children)) end
    function widget:press(x,y) self.x,self.y=x,y end
    function widget:move(x,y)
        local dx,dy=x-self.x,y-self.y
        local box=self.root:bounds()
        if window then
            local w=clamp(box.width+dx,o.min_width or 48,o.max_width or math.huge)
            local h=clamp(box.height+dy,o.min_height or 32,o.max_height or math.huge)
            self.root:set("width",w)
            self.root:set("height",h)
            return self:publish({width=w,height=h})
        end
        local left=self.root:measurement().boundary
        local nextValue=clamp(left+dx,o.minimum or 0,box.width-gripSize-(o.minimum or 0))
        self.root:set("divider",nextValue)
        return self:publish(nextValue)
    end
    return widget
end
return panes
