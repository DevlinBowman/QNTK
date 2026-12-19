-- Marshal callback-free setup records as native trees. Decode a fresh detached table on each host read.
local ffi=require("ffi")
local Symbol=require("lua.symbol")
local M={}

local function integer(n)
    assert(n%1==0 and n>=-2147483648 and n<2147483648,"expected int32")
    return n
end

local text=require("lua.native_text")

local function less(x,y)
    if type(x)==type(y) then return x<y end
    return type(x)=="number"
end

local function flatten(nodes,source,parent,depth)
    assert(depth<=64 and type(source)=="table" and getmetatable(source)==nil,"expected a plain finite record")
    local keys={}
    for key in pairs(source) do
        if type(key)=="number" then integer(key) else text(key) end
        keys[#keys+1]=key
    end
    table.sort(keys,less)
    for _,key in ipairs(keys) do
        local value=source[key]
        -- A declaration is an opaque leaf. Its stable ID can be inspected
        -- after setup without retaining a Lua handle or its behavior.
        if type(value)=="table" and Symbol.is(value) then value=value.id end
        local node={parent=parent}
        if type(key)=="number" then node.index=key else node.key=key end
        nodes[#nodes+1]=node
        assert(#nodes<=65536,"record too large")
        if type(value)=="table" then
            node.kind=ffi.C.ST_TABLE
            flatten(nodes,value,#nodes,depth+1)
        elseif type(value)=="boolean" then
            node.kind,node.value=ffi.C.ST_BOOLEAN,value and 1 or 0
        elseif type(value)=="number" then
            node.kind,node.value=ffi.C.ST_INTEGER,integer(value)
        else
            node.kind,node.text=ffi.C.ST_TEXT,text(value)
        end
    end
end

function M.encode(value)
    local nodes={}
    flatten(nodes,value,0,1)
    local buffer=ffi.new("st_node[?]",math.max(1,#nodes))
    for i,node in ipairs(nodes) do buffer[i-1]=node end
    return buffer,#nodes
end

function M.define(lib,game,collections,ok)
    for name,records in pairs(collections or {}) do
        for key,value in pairs(records) do
            ok(lib,lib.st_define_record(game,text(name),text(key),M.encode(value)))
        end
    end
end

local function decode(buffer,n)
    local parents={[0]={}}
    for i=1,n do
        local node=buffer[i-1]
        local key=node.key~=nil and ffi.string(node.key) or node.index
        local value=node.value
        if node.kind==ffi.C.ST_TABLE then value={} parents[i]=value
        elseif node.kind==ffi.C.ST_BOOLEAN then value=value~=0
        elseif node.kind==ffi.C.ST_TEXT then value=ffi.string(node.text) end
        parents[node.parent][key]=value
    end
    return parents[0]
end

function M.install(Session,ok)
    -- The record catalog is immutable across forks and restores.
    function Session:has_record(name,key)
        local reader=self.signatures
        reader.recordKeys=reader.recordKeys or {}
        if not reader.recordKeys[name] then
            local keys={}
            for _,id in ipairs(self:record_keys(name)) do keys[id]=true end
            reader.recordKeys[name]=keys
        end
        return reader.recordKeys[name][key]==true
    end

    function Session:record(name,key)
        local out,n=ffi.new("const st_node *[1]"),ffi.new("uint32_t[1]")
        ok(self.lib,self.lib.st_record(self.handle,text(name),text(key),out,n))
        return decode(out[0],n[0])
    end

    function Session:record_keys(name)
        local n,keys=ffi.new("uint32_t[1]"),{}
        ok(self.lib,self.lib.st_record_keys(self.handle,text(name),nil,0,n))
        if n[0]==0 then return keys end
        local out=ffi.new("const char *[?]",n[0])
        ok(self.lib,self.lib.st_record_keys(self.handle,name,out,n[0],n))
        for i=1,n[0] do keys[i]=ffi.string(out[i-1]) end
        return keys
    end
end

return M
