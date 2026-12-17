-- Map editor commands to selection boundaries. Keep shortcuts portable by
-- letting the application supply its platform's primary modifier.
local Text=require("forma.standard.editing.text")
local function destination(self,k,mod,shift)
    local pos=self.caret
    if k=="left" or k=="right" then
        local d=k=="left" and -1 or 1
        if not shift and self.anchor~=pos then
            local a,b=self:range()
            return d<0 and a or b
        end
        return mod and Text.word(self.chars,pos,d) or pos+d
    end
    local lines=Text.lines(self.chars)
    local i,line=Text.locate(lines,pos)
    if k=="home" then return mod and 0 or line.first end
    if k=="end" then return mod and #self.chars or line.last end
    if k=="up" or k=="down" then
        local other=lines[i+(k=="up" and -1 or 1)]
        return other and math.min(other.last,other.first+pos-line.first) or pos
    end
end

local function shortcut(self,k,shift)
    if k=="a" then return self:select(0,#self.chars) end
    if k=="z" then
        if shift then return self:redo() end
        return self:undo()
    end
    if k=="y" then return self:redo() end
    local clip=self.clipboard
    if not clip then return false end
    if k=="v" and clip.read then return self:textinput(clip.read() or "") end
    if (k=="x" or k=="c") and clip.write and self.anchor~=self.caret then
        if clip.write(self:selected())==false then return false end
        if k=="x" then return self:replace("") end
        return true
    end
    return false
end

return function(Editor)
    function Editor:key(k,mod,shift)
        if self.composition then
            if k=="escape" then self:compose("") end
            return true
        end
        local pos=destination(self,k,mod,shift)
        if pos then return self:select(shift and self.anchor or pos,pos) end
        if k=="backspace" or k=="delete" then
            local a,b=self:range()
            if a==b then
                if k=="backspace" then a=mod and Text.word(self.chars,a,-1) or math.max(0,a-1)
                else b=mod and Text.word(self.chars,b,1) or math.min(#self.chars,b+1) end
            end
            return self:replace("",a,b)
        end
        if mod then return shortcut(self,k,shift) end
        if (k=="return" or k=="kpenter") and self.multiline then return self:textinput("\n") end
        return false
    end
end
