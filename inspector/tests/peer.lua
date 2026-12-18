-- Echo one detached record through a child LuaJIT process, never a GUI.
assert(os.getenv("SDL_MOUSE_FOCUS_CLICKTHROUGH")=="1")
local Channel = require("inspector.connection.channel")
local peer = assert(Channel.open(tonumber(arg[1])))
local wait = require("ffi")
wait.cdef "int usleep(unsigned int);"
for _=1,500 do
    local batch = peer:poll()
    if not batch then return end
    if batch[1] then
        assert(peer:send {echo=batch[1].number})
        peer:close()
        return
    end
    wait.C.usleep(2000)
end
error("no host")
