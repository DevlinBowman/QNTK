-- Bind the editor to single-line, multiline and numeric controls. Numeric
-- draft syntax stays editable until a valid value can be submitted.
local function numeric(s)
    return s:match("^%-?%d*%.?%d*$")~=nil
end

return function(F,kit)
    local function field(o,kind)
        local multi,number=kind=="textarea",kind=="numberfield"
        local face=multi and F.textarea or F.textfield
        local w=kit:widget(kind,o,face {id=assert(o.id),font=o.font or kit.theme.font,width=o.width,height=o.height,
            padding=o.padding or 4,placeholder=o.placeholder,color=o.color,disabled=o.disabled})
        w.editor=F.editor {multiline=multi,clipboard=o.clipboard,text=tostring(o.value or ""),limit=o.limit,
            validate=function(s) return (not number or numeric(s)) and (not o.validate or o.validate(s)) end,
            changed=function(s)
                if not number then return w:publish(s) end
                local n=tonumber(s)
                if n and n>=(o.min or -math.huge) and n<=(o.max or math.huge) then w:publish(n) end
            end}
        function w:connect(visit)
            self:register(visit)
            self.editor:bind(visit)
        end
        function w:press(x,y) self.editor:pointer(x,y) end
        function w:move(x,y) self.editor:pointer(x,y,true) end
        function w:key(k,mod,shift)
            if self.editor:key(k,mod,shift) then return true end
            if k=="return" or k=="kpenter" then
                if number and tonumber(self.editor:value())~=self.value then
                    self.editor:select(0,#self.editor.chars)
                    self.editor:replace(tostring(self.value or ""))
                end
                if o.submit then o.submit(self.value) end
                return true
            end
        end
        return w
    end
    for _,name in ipairs({"textfield","textarea","numberfield"}) do
        kit[name]=function(_,o) return field(o,name) end
    end
end
