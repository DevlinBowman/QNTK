-- Own accepted edits and reversible selection snapshots. Clipboard and
-- validation are injected by the host and never consulted during painting.
local Text=require("forma.standard.editing.text")
local Editor={}
Editor.__index=Editor

local function clean(text,multi)
    text=text:gsub("\r\n?","\n")
    if not multi then text=text:gsub("\n"," ") end
    return text
end

function Editor.new(spec)
    local s=spec or {}
    local chars=assert(Text.split(clean(s.text or "",s.multiline)),"invalid UTF-8")
    local limit=s.limit or math.huge
    assert(limit>=#chars and (limit==math.huge or limit%1==0),"invalid character limit")
    return setmetatable({chars=chars,caret=#chars,anchor=#chars,multiline=s.multiline,
        validate=s.validate,clipboard=s.clipboard,limit=limit,past={},future={},
        changed=s.changed,history=s.history or 100},Editor)
end

function Editor:value() return table.concat(self.chars) end

function Editor:range()
    return math.min(self.caret,self.anchor),math.max(self.caret,self.anchor)
end

function Editor:selected()
    local a,b=self:range()
    return table.concat(self.chars,"",a+1,b)
end

local function publish(self,edit)
    self.composition=nil
    if self.sync then self:sync() end
    if edit and self.changed then self.changed(self:value()) end
    return true
end

function Editor:select(anchor,caret)
    local function limit(n) return math.min(#self.chars,math.max(0,math.floor(n))) end
    self.anchor,self.caret=limit(anchor),limit(caret or anchor)
    return publish(self)
end

local function snapshot(self)
    return {chars=self.chars,anchor=self.anchor,caret=self.caret}
end

local function restore(self,source,target)
    if #source==0 then return false end
    target[#target+1]=snapshot(self)
    local s=table.remove(source)
    self.chars,self.caret,self.anchor=s.chars,s.caret,s.anchor
    return publish(self,true)
end
function Editor:undo() return restore(self,self.past,self.future) end
function Editor:redo() return restore(self,self.future,self.past) end

function Editor:replace(text,a,b)
    if not a then a,b=self:range() end
    local insert=Text.split(clean(text,self.multiline))
    if not insert then return false end
    local count=math.min(#insert,self.limit-#self.chars+b-a)
    if count==0 and a==b then return false end
    local nextChars={}
    for i=1,a do nextChars[i]=self.chars[i] end
    for i=1,count do nextChars[a+i]=insert[i] end
    for i=b+1,#self.chars do nextChars[#nextChars+1]=self.chars[i] end
    if self.validate and not self.validate(table.concat(nextChars)) then return false end
    self.past[#self.past+1]=snapshot(self)
    if #self.past>self.history then table.remove(self.past,1) end
    self.future={}
    self.chars,self.caret,self.anchor=nextChars,a+count,a+count
    return publish(self,true)
end

function Editor:textinput(text)
    if self.composition then self:compose("") end
    return self:replace(text)
end

function Editor:compose(text,start,length)
    local chars=Text.split(text)
    if not chars then return false end
    self.composition=#chars>0 and {chars=chars,start=start or 0,length=length or 0} or nil
    if self.sync then self:sync() end
    return true
end

require("forma.standard.editing.keys")(Editor)
return Editor
