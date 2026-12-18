-- Adapt Quali's macOS companion launcher. Pass only the child endpoint
-- and placement to the same executable and reap only our own child.
local ffi = require("ffi")
local C = ffi.C
ffi.cdef[[
int _NSGetExecutablePath(char *, uint32_t *);
int posix_spawn(int *, const char *, void *const *, void *const *, char *const [], char *const []);
int posix_spawn_file_actions_init(void **);
int posix_spawn_file_actions_destroy(void **);
int posix_spawn_file_actions_adddup2(void **, int, int);
int posix_spawnattr_init(void **);
int posix_spawnattr_setflags(void **, short);
int posix_spawnattr_destroy(void **);
int waitpid(int, int *, int);
int kill(int, int);
int usleep(unsigned int);
]]
local Process = {}
local Channel = require("developer.connection.channel")

local function executable()
    local size = ffi.new("uint32_t[1]",4096)
    local path = ffi.new("char[4096]")
    if C._NSGetExecutablePath(path,size)==0 then return ffi.string(path) end
end

local function spawn(path,args,fd)
    local actions,attrs = ffi.new("void *[1]"),ffi.new("void *[1]")
    local dest = fd==3 and 4 or 3
    local values = {path,args.source,tostring(dest),args.placement}
    -- The companion has a separate environment. Accept the activating click
    -- in both windows without inheriting the game process's search paths.
    local env = ffi.new("char *[2]")
    env[0] = ffi.cast("char *","SDL_MOUSE_FOCUS_CLICKTHROUGH=1")
    local argv,pid = ffi.new("char *[5]"),ffi.new("int[1]")
    for i,s in ipairs(values) do argv[i-1] = ffi.cast("char *",s) end
    if C.posix_spawn_file_actions_init(actions)~=0 then return nil,"cannot prepare descriptors" end
    local status = C.posix_spawnattr_init(attrs)
    if status==0 then
        status = C.posix_spawnattr_setflags(attrs,0x4000)
        if status==0 then status = C.posix_spawn_file_actions_adddup2(actions,fd,dest) end
        if status==0 then status = C.posix_spawn(pid,path,actions,attrs,argv,env) end
        C.posix_spawnattr_destroy(attrs)
    end
    C.posix_spawn_file_actions_destroy(actions)
    if status~=0 then return nil,"companion launch failed ("..status..")" end
    return tonumber(pid[0])
end

function Process.start(args)
    if ffi.os~="OSX" then return nil,"developer window requires macOS" end
    local path = executable()
    if not path then return nil,"cannot locate executable" end
    local channel,child = Channel.pair()
    if not channel then return nil,child end
    local pid,reason = spawn(path,args,child)
    C.close(child)
    if not pid then channel:close(); return nil,reason end
    return {pid=pid,channel=channel}
end

function Process.running(child)
    if not child.pid then return false end
    local result = C.waitpid(child.pid,nil,1)
    if result==0 or (result<0 and ffi.errno()==4) then return true end
    child.pid = nil
    child.channel:close()
    return false
end

function Process.stop(child)
    child.channel:close()
    for _=1,30 do
        if not Process.running(child) then return end
        C.usleep(10000)
    end
    if Process.running(child) then
        C.kill(child.pid,9)
        while C.waitpid(child.pid,nil,0)<0 and ffi.errno()==4 do end
        child.pid = nil
    end
end

return Process
