-- Reconcile visible choice rows by stable option ID. Filtering and tree
-- expansion affect membership, never the selected domain values.
local function collect(items,parents,depth)
    for _,item in ipairs(items) do
        assert(type(item.id)=="string" and item.id~="" and not parents[item.id],"duplicate or missing option id")
        local row={item=item,depth=depth}
        parents[item.id]=row
        if item.children then collect(item.children,parents,depth+1) end
    end
end

local function visible(w,items,out)
    for _,item in ipairs(items) do
        if item.label:lower():find(w.query,1,true) then out[#out+1]=item.id end
        if item.children and w.opened[item.id] then visible(w,item.children,out) end
    end
    return out
end

local function selected(w,id)
    if w.kind=="multiselect" then return w.value[id] or false end
    return w.value==id
end

local function refresh(w,F)
    local order={}
    local ids=w.open and visible(w,w.options.items,{}) or {}
    for i,id in ipairs(ids) do
        order[i]=w.list:item(id) and id or F.key(id,w.rows[id].button.body)
    end
    w.list:reconcile(order)
    for _,id in ipairs(ids) do
        local visit,button=w.list:item(id),w.rows[id].button
        if button.root~=visit then button:bind(visit) end
        button.value=selected(w,id)
        visit:set("selected",button.value)
    end
end

local function choose(w,id)
    local row=w.rows[id]
    if not row or row.item.disabled then return false end
    if row.item.children then
        w.opened[id]=not w.opened[id]
        w:refresh()
        return true
    end
    local value=id
    if w.kind=="multiselect" then
        value={}
        for key,on in pairs(w.value) do if on then value[key]=true end end
        value[id]=not value[id] or nil
    end
    w.value=value
    if w.header then
        w.open=false
        if w.header.editor then
            local editor=w.header.editor
            editor:select(0,#editor.chars)
            w.selecting=true
            editor:textinput(row.item.label)
            w.selecting=false
        else w.header.root:child(1):set("text",row.item.label) end
    end
    w:refresh()
    return w:publish(value)
end

local function header(kit,w,o)
    local initial=w.rows[o.value]
    if w.kind=="combobox" then
        return kit:textfield {id=o.id,width=o.width,placeholder=o.label,
            value=initial and initial.item.label or "",changed=function(text)
                if w.selecting then return end
                w.query,w.open=text:lower(),true
                w:refresh()
            end,submit=function()
                local first=visible(w,o.items,{})[1]
                if first then choose(w,first) end
            end}
    end
    return kit:button {id=o.id,width=o.width,label=initial and initial.item.label or o.label,
        clicked=function() w.open=not w.open w:refresh() end}
end

local function build(F,kit,kind,o)
    local w=kit:widget(kind,o)
    w.query,w.rows,w.opened="",{},{}
    if kind=="multiselect" then w.value=o.value or {} end
    collect(o.items,w.rows,0)
    local horizontal=kind=="segmented"
    local style=kind=="radio" and "radio" or kind=="multiselect" and "checkbox" or "button"
    for id,row in pairs(w.rows) do
        local item=row.item
        local button=kit[style](kit,{id=o.id.."/"..id,disabled=item.disabled,draw=o.draw,
            label=string.rep("  ",row.depth)..item.label,width=o.width,height=o.height})
        function button:activate() return choose(w,id) end
        row.button=button
    end
    if kind=="dropdown" or kind=="combobox" then w.header=header(kit,w,o) end
    w.open=not w.header
    local list=(horizontal and F.row or F.column){keyed=true,gap=o.gap or 0}
    w.body=w.header and F.column {w.header.body,list} or list
    function w:refresh() refresh(self,F) end
    function w:choose(id) return choose(self,id) end
    function w:connect(root)
        self.list=root
        if self.header then
            self.header:bind(root:child(1))
            self.list=root:child(2)
        end
        self:refresh()
    end
    return w
end

return function(F,kit)
    for _,kind in ipairs({"dropdown","combobox","radiogroup","listbox","multiselect","segmented","tree"}) do
        kit[kind]=function(_,o) return build(F,kit,kind=="radiogroup" and "radio" or kind,o) end
    end
end
