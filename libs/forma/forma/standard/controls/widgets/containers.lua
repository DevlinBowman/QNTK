-- Assemble replaceable pages and overlay content with standard keyed
-- layouts. Only the input router controls focus and dismissal.
local function pages(F,kit,o)
    local tabs=kit:widget("tabs",o)
    local byId={}
    for _,item in ipairs(o.items) do byId[item.id]=item end
    tabs.value=o.value or o.items[1].id
    local function show(id)
        local slot=tabs.root:child(2)
        local page=assert(byId[id])
        if slot:item(id) then return end
        slot:reconcile {F.key(id,page.content)}
        if page.bind then page.bind(slot:item(id)) end
    end
    local bar=kit:segmented {id=o.id,items=o.items,value=tabs.value,changed=function(id)
        show(id)
        tabs:publish(id)
    end}
    tabs.body=F.column {bar.body,F.column {keyed=true}}
    function tabs:connect(root)
        bar:bind(root:child(1))
        show(self.value)
    end
    function tabs:choose(id) return bar:choose(id) end
    return tabs
end

local function accordion(F,kit,o)
    local headers,rows={},{}
    local w=kit:widget("accordion",o)
    function w:choose(id)
        local active=self.value~=id and id or nil
        for i,item in ipairs(o.items) do
            local slot=self.root:child(2*i)
            local open=active==item.id
            headers[i]:set(open)
            if open and not slot:item(item.id) then
                slot:reconcile {F.key(item.id,item.content)}
                if item.bind then item.bind(slot:item(item.id)) end
            elseif not open then slot:reconcile {} end
        end
        return self:publish(active)
    end
    for i,item in ipairs(o.items) do
        headers[i]=kit:button {id=o.id.."/"..item.id,label=item.label,clicked=function() w:choose(item.id) end}
        rows[2*i-1],rows[2*i]=headers[i].body,F.column {keyed=true}
    end
    w.body=F.column {children=rows}
    function w:connect(root)
        for i,b in ipairs(headers) do b:bind(root:child(2*i-1)) end
        if self.value then
            local initial=self.value
            self.value=nil
            self:choose(initial)
        end
    end
    return w
end

local function overlay(F,kit,o,modal)
    local Overlay=F.layout {
        properties={x=0,y=0},
        measure=function(m)
            local w,h=m:measure(1,m.width,m.height)
            m:measure(2,m.width or w,m.height or h)
            return w,h
        end,
        arrange=function(a)
            local w,h=a:size(2)
            local x=modal and (a.width-w)/2 or a.props.x
            local y=modal and (a.height-h)/2 or a.props.y
            a:clip()
            a:place(1,0,0)
            a:place(2,math.max(0,math.min(a.width-w,x)),math.max(0,math.min(a.height-h,y)))
        end}
    local w=kit:widget(modal and "modal" or "popover",o,
        Overlay {width=o.width,height=o.height,x=o.x,y=o.y,o.base,F.column {keyed=true}})
    function w:show(input)
        if self.visible then return end
        local slot=self.root:child(2)
        slot:reconcile {F.key("content",o.content)}
        local content=slot:item("content")
        if o.bind then o.bind(content) end
        self.visible=true
        if modal then
            self.input=assert(input,"modal requires kit input")
            input:push(self,content)
        end
        return content
    end
    function w:hide()
        if not self.visible then return end
        if modal then self.input:pop(self) end
        self.root:child(2):reconcile {}
        self.visible=false
    end
    return w
end

return function(F,kit)
    local panes=require("forma.standard.controls.widgets.panes")
    function kit:tabs(o) return pages(F,self,o) end
    function kit:accordion(o) return accordion(F,self,o) end
    function kit:window(o) return panes(F,self,o,true) end
    function kit:splitpane(o) return panes(F,self,o,false) end
    function kit:popover(o) return overlay(F,self,o,false) end
    function kit:modal(o) return overlay(F,self,o,true) end
    function kit:panel(o)
        return self:widget("panel",o,F.panel {width=o.width,height=o.height,radius=o.radius,
            padding=o.padding,color=o.color or self.theme.base,o.content})
    end
    function kit:scroll(o)
        local w=self:widget("scroll",o,F.scroll {id=o.id,width=o.width,height=o.height,
            axis=o.axis,scrollbar=o.scrollbar,o.content})
        function w:connect(root)
            self:register(root)
            self.controller=F.scroller(root,o)
        end
        return w
    end
end
