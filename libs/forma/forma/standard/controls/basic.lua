-- Build action, binary and bounded numeric controls from the standard
-- button contract. Slider input and keyboard increments use one quantizer.
local function quantizer(o)
    local low,high,step=o.min or 0,o.max or 1,o.step or .01
    assert(high>low and step>0,"invalid slider range")
    return function(value)
        local n=low+math.floor((value-low)/step+.5)*step
        n=math.max(low,math.min(high,n))
        return n,(n-low)/(high-low)
    end,low,high,step
end

local function slider(kit,o)
    local normalize,low,high,step=quantizer(o)
    local value,fraction=normalize(o.value or low)
    local body=kit.theme.face("slider",o){id=assert(o.id),width=o.width or 160,height=o.height or 28,
        fraction=fraction,disabled=o.disabled}
    local w=kit:widget("slider",o,body)
    w.value=value
    function w:set(nextValue)
        local n,ratio=normalize(nextValue)
        if n==self.value then return true end
        self.root:set("fraction",ratio)
        return self:publish(n)
    end
    function w:press(x)
        return self:set(low+(high-low)*x/math.max(1,self.root:bounds().width))
    end
    w.move=w.press
    function w:key(key)
        if key=="left" or key=="right" then return self:set(self.value+(key=="left" and -step or step)) end
        if key=="home" or key=="end" then return self:set(key=="home" and low or high) end
    end
    return w
end

local function action(kit,o,kind)
    local binary=kind=="checkbox" or kind=="toggle"
    local face=kit.theme.face(kind,o)
    local content=o.content or kit.theme.label(o.label,o)
    local body=face {id=assert(o.id),width=o.width,height=o.height,disabled=o.disabled,
        selected=o.value or false,content}
    local w=kit:widget(kind,o,body)
    w.value=not not o.value
    function w:set(value)
        assert(type(value)=="boolean")
        self.root:set("selected",value)
        return self:publish(value)
    end
    function w:activate()
        if binary then return self:set(not self.value) end
        if o.clicked then o.clicked(self) end
        return true
    end
    return w
end

return function(F,kit)
    for _,kind in ipairs({"button","iconbutton","checkbox","toggle","radio"}) do
        kit[kind]=function(_,o) return action(kit,o,kind) end
    end
    function kit:slider(o) return slider(self,o) end
    function kit:colorpicker(o)
        local rgb,channels,rows={},{},{}
        local picker=self:widget("colorpicker",o)
        for i=1,3 do
            rgb[i]=o.value and o.value[i] or 0
            channels[i]=self:slider {id=o.id.."/"..({"red","green","blue"})[i],width=o.width,
                value=rgb[i],step=1/255,changed=function(n)
                    rgb[i]=n
                    picker.root:child(1):set("color",rgb)
                    picker:publish({rgb[1],rgb[2],rgb[3]})
                end}
            rows[i+1]=channels[i].body
        end
        rows[1]=F.panel {width=o.width or 160,height=16,color=rgb,F.row{}}
        picker.body=F.column {gap=2,children=rows}
        function picker:connect(root)
            for i,v in ipairs(channels) do v:bind(root:child(i+1)) end
        end
        return picker
    end
end
