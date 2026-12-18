-- Fail the transfer at the host boundary and then retry on the same
-- session. Cover the last byte of a block and the checksum crossing it.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local function open()
    return require("lua.strata").open(arg[1],{entities={{id=1}},definitions={
        D.fact("A",""),D.fact("BB",""),
        D.command("Fill","n:int longer:int",{
            a.times(a.arg("n"),{a.emit("A")}),a.times(a.arg("longer"),{a.emit("BB")}),
        }),
    }})
end
local s=open()
local before=s:save()
local function rejected(reason,fn,...)
    local ok,why=pcall(fn,s,...)
    assert(not ok and why:find(reason,1,true),tostring(why))
    C.unchanged("transfer failure isolation",s,before)
end
for _,n in ipairs({23,24.5,2^53,math.huge}) do
    rejected("invalid checkpoint size",s.restore_from,function() error("unexpected callback") end,n)
end
rejected("reader stopped",s.restore_from,function() return nil,"reader stopped" end,#before)
rejected("writer stopped",s.save_to,function() return false,"writer stopped" end)
rejected("incomplete checkpoint",s.restore_from,function(n) return string.rep("x",n+1) end,#before)
for _,payload in ipairs({false,{reason="cancelled"}}) do
    local ok,why=pcall(s.save_to,s,function() error(payload,0) end)
    C.equal("callback refused",ok,false)
    C.equal("callback error retained",why,payload)
    C.unchanged("callback cleanup",s,before)
end
local success,reason=pcall(s.restore_from,s,function() error(nil,0) end,#before)
C.equal("nil reader refusal",success,false)
C.equal("nil reader cause",reason,nil)
C.unchanged("reader cleanup",s,before)
C.recover(s)
local function fill(n,longer)
    local game=s:fork()
    assert(game:submit(1,"Fill",{n,longer}))
    return game:save()
end
-- Each BB costs one byte more than A. Measure the fixed overhead from
-- actual controls so this does not depend on a version-specific row size.
local block=65536
local fixed=#fill(0,0)
local width=#fill(1,0)-fixed
-- A valid input name appears first in the input log. Corrupt its byte
-- count while still supplying the original number of bytes to the reader.
local data=fill(1,0)
local start=assert(data:find("Fill",1,true))
assert(data:byte(start-8)==4)
local truncated=data:sub(1,start-9)..string.rep("\255",8)..data:sub(start)
local cursor=0
rejected("truncated text",s.restore_from,function(n)
    cursor=cursor+n
    return truncated:sub(cursor-n+1,cursor)
end,#truncated)
-- A streamed checkpoint can exceed the allocation cap. Reject a single
-- oversized string while the declared stream still has room for it.
local oversized=data:sub(1,start-9)..string.char(1,0,0,4,0,0,0,0)..data:sub(start)
local reads=0
rejected("truncated text",s.restore_from,function(n)
    reads=reads+1
    return oversized..string.rep("\0",n-#oversized)
end,2^27)
C.equal("reject length before fetching payload",reads,1)
for size=block-1,block+1 do
    local rows=math.floor((size-fixed)/width)
    local extra=size-fixed-rows*width
    local data=fill(rows-extra,extra)
    C.equal("boundary bytes",#data,size)
    local offset=0
    local restored=s:restore_from(function(n)
        offset=offset+n
        return data:sub(offset-n+1,offset)
    end,size)
    C.equal("consumed all bytes",offset,size)
    local chunks={}
    local total=restored:save_to(function(bytes)
        chunks[#chunks+1]=bytes
        return true
    end)
    C.equal("exact transfer",total,size)
    C.equal("no empty tail",#chunks,math.ceil(size/block))
    C.equal("exact content",table.concat(chunks),data)
    C.recover(restored)
end
