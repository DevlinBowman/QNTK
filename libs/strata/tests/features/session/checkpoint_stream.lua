-- A suspended command must retain its complete journal, queue and list handles across a multi-block save.
local S=require("lua.strata")
local a=require("lua.author")
local D=require("lua.standard.definition")
local entities={}
for i=1,4096 do entities[i]={id=i} end
local s=S.open(arg[1],{entities=entities,fields={{"items","list",0}},definitions={
    D.procedure("Job","",{}),
    D.command("Play","n:int",{
        a.set(a.actor(),"items",a.entities()),
        a.times(a.arg("n"),{a.discard(a.entities())}),
        a.queue(a.actor(),"Job"),a.let("n",a.prompt("amount",a.actor(),1,3)),
    }),
    D.query("Size","","int",a.queued()),
}})
local function restore(bytes)
    local offset=0
    return s:restore_from(function(n)
        offset=offset+n
        return bytes:sub(offset-n+1,offset)
    end,#bytes)
end
local initial=s:save()
assert(restore(initial):save()==initial)
assert(not pcall(restore,initial:sub(1,-2)..string.char((initial:byte(-1)+1)%256)))
assert(not pcall(s.restore_from,s,function() return "" end,#initial))
assert(not pcall(s.save_to,s,function() error("full") end))
assert(not pcall(s.save_to,s,function() return false end))
assert(s:save()==initial)
assert(s:submit(1,"Play",{2048}))
local list=s:get(1,"items")
local q=s:pending(1)
local bytes=s:save()
assert(#bytes>64*1024*1024)
local branch=s:restore(bytes)
assert(branch:pending(1).id==q.id and branch:query(1,"Size",{})==1)
assert(branch:get(1,"items")==list and branch:items(list)[4096]==4096)
local offset=0
local n=branch:save_to(function(chunk)
    assert(#chunk<=65536 and bytes:sub(offset+1,offset+#chunk)==chunk)
    offset=offset+#chunk
    return true
end)
assert(n==#bytes and offset==n)
assert(branch:answer(1,q,2) and s:pending(1).id==q.id)
assert(branch:replay():revision()==branch:revision())
