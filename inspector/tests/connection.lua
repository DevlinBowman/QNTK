-- Check bounded framing and the exact child lifecycle without booting LÖVE.
local Channel = require("inspector.connection.channel")
local left,fd = Channel.pair()
local right = assert(Channel.open(fd))
assert(left:send {op="set",value=0,blob=string.rep("a",20000)})
assert(left:send {op="reset"})
local messages = {}
for _=1,5 do
    for _,message in ipairs(assert(right:poll())) do messages[#messages+1]=message end
    assert(left:flush())
end
assert(#messages==2 and messages[1].value==0 and messages[2].op=="reset")
assert(not left:send {unsupported=function() end})
local stalled
for _=1,100 do
    if not left:send {blob=string.rep("b",16384)} then stalled=true; break end
end
assert(stalled,"non-reading peer must have bounded backlog")
left:close()
for _=1,100 do if not right:poll() then break end end
assert(not right:poll())
right:close()

local ffi = require("ffi")
if ffi.os=="OSX" then
    local Process = require("inspector.connection.process")
    local child = assert(Process.start {source="inspector/tests/peer.lua",placement="headless"})
    assert(child.channel:send {number=42})
    local echo
    for _=1,500 do
        local batch = child.channel:poll()
        if not batch or batch[1] then echo=batch and batch[1]; break end
        ffi.C.usleep(2000)
    end
    Process.stop(child)
    assert(echo and echo.echo==42 and not Process.running(child))
end
print("Companion transport passed: framing, disconnect and headless process cleanup")
