-- Give text fields one measured projection for caret placement, IME
-- preedit, selection paint and pointer hit testing.
local Text=require("forma.standard.editing.text")
local Editor=require("forma.standard.editing.model")
local function prefix(model,line,index)
    return model.font:getWidth(table.concat(model.chars,"",line.first+1,index))
end

local function projection(editor)
    local chars=editor.chars
    local a,b=editor:range()
    local caret,ime=editor.caret,editor.composition
    if ime then
        local combined={}
        for i=1,a do combined[i]=chars[i] end
        for _,c in ipairs(ime.chars) do combined[#combined+1]=c end
        for i=b+1,#chars do combined[#combined+1]=chars[i] end
        chars=combined
        a=a+math.min(#ime.chars,math.max(0,ime.start))
        b=math.min(#chars,a+math.max(0,ime.length))
        caret=b
    end
    return {chars=chars,lines=Text.lines(chars),caret=caret,a=a,b=b,preedit=ime~=nil}
end

local function position(model,font,w,h)
    local i,line=Text.locate(model.lines,model.caret)
    model.font,model.step=font,font:getHeight()
    model.cx,model.cy=prefix(model,line,model.caret),(i-1)*model.step
    model.dx=math.max(0,model.cx-w+2,math.min(model.dx or 0,model.cx))
    model.dy=math.max(0,model.cy+model.step-h,math.min(model.dy or 0,model.cy))
end

local function paintLine(g,c,m,line,y)
    local first,last=math.max(m.a,line.first),math.min(m.b,line.last)
    if last>first then
        local x=prefix(m,line,first)
        g.setColor(.28,.5,.88,.65)
        g.rectangle("fill",x-m.dx,y,prefix(m,line,last)-x,m.step)
    end
    local ink=c.color or {1,1,1,1}
    g.setColor(ink[1],ink[2],ink[3],ink[4])
    g.print(line.text,-m.dx,y)
end

local function draw(c,region,m,borrow)
    local g=love.graphics
    local font=c.font or g.getFont()
    if c.font and m.asset then font=borrow(c.font):get() end
    g.setFont(font)
    local pad=c.padding
    g.translate(pad,pad)
    position(m,font,c.width-2*pad,c.height-2*pad)
    if #m.chars==0 then
        g.setColor(.7,.7,.7,1)
        g.print(c.placeholder,0,0)
    end
    for i,line in ipairs(m.lines) do
        local y=(i-1)*m.step-m.dy
        if y+m.step>0 and y<c.height then paintLine(g,c,m,line,y) end
    end
    if c.focused then
        g.setColor(1,1,1,1)
        g.rectangle("fill",m.cx-m.dx,m.cy-m.dy,m.preedit and 2 or 1,m.step)
    end
    if c.id~="" and not c.disabled then region(c.id,0,0,c.width,c.height,"action") end
end

local function hit(m,x,y)
    local row=math.max(1,math.min(#m.lines,math.floor((y+m.dy)/m.step)+1))
    local line=m.lines[row]
    local last=0
    for i=line.first+1,line.last do
        local width=prefix(m,line,i)
        if x+m.dx < (last+width)/2 then return i-1 end
        last=width
    end
    return line.last
end

return function(F)
    local seal,read=F.record("editor projection")
    local function render(c,region,_,borrow)
        local m=read(c.state) or projection(Editor.new())
        m.asset=c.font and F.is_asset(c.font,"font")
        draw(c,region,m,borrow)
    end
    local Field=F.layout {
        properties={id="",disabled=false,hovered=false,select_on_hover=false,placeholder="",font=F.font,
            color=F.color,state=F.property{type="editor projection",default=false,
                check=function(value) return value==false or read(value) end}},
        measure=function(m) return m.width or 180,m.height or 28 end,
        arrange=function(a) a:clip() end,draw=render,
    }
    F.textfield=require("forma.authoring.definition").action(Field,function(owner,key)
        return not owner:property("disabled") and owner:property("id")==key
    end)
    F.textarea=F.textfield:extend {height=120}
    function F.editor(options)
        local model=Editor.new(options)
        function model:sync()
            if self.field and self.field:alive() then
                local old=self.view
                self.view=projection(self)
                if old then self.view.dx,self.view.dy=old.dx,old.dy end
                self.field:set("state",seal(self.view))
            end
        end
        function model:bind(field)
            self.field=field
            self:sync()
            return self
        end
        function model:pointer(x,y,extend)
            if not self.view or not self.view.font or self.composition then return false end
            local pad=self.field:property("padding")
            local pos=hit(self.view,x-pad,y-pad)
            return self:select(extend and self.anchor or pos,pos)
        end
        return model
    end
end
