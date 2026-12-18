-- Frame bounded, detached data over an inherited local socket. Neither
-- LÖVE loop waits for the other process or opens a listening port.
local ffi = require("ffi")
local data = require("inspector.connection.data")
ffi.cdef[[
int fcntl(int,int,...);
int socketpair(int, int, int, int *);
int setsockopt(int, int, int, const void *, unsigned int);
long send(int, const void *, unsigned long, int);
long recv(int, void *, unsigned long, int);
int close(int);
]]
local bit = require("bit")
local C = ffi.C
local mac = ffi.os=="OSX"
local flags = mac and 0x80 or 0x4040 -- DONTWAIT, plus NOSIGNAL on Linux
local again = mac and 35 or 11
local limits = {max_bytes=65536,max_depth=18,max_entries=4096}
local Channel = {}
Channel.__index = Channel

function Channel.open(fd)
    local flags = C.fcntl(fd,3)
    if flags<0 or C.fcntl(fd,4,ffi.new("int",bit.bor(flags,mac and 4 or 2048)))<0 then
        C.close(fd)
        return nil,"cannot set nonblocking mode"
    end
    if mac then
        local enabled = ffi.new("int[1]",1)
        if C.setsockopt(fd,0xffff,0x1022,enabled,4)~=0 then
            C.close(fd)
            return nil,"cannot configure local socket"
        end
    end
    return setmetatable({fd=fd,buffer=ffi.new("char[16384]"),input="",output=""},Channel)
end

function Channel.pair()
    local pair = ffi.new("int[2]")
    if C.socketpair(1,1,0,pair)~=0 then return nil,"cannot create local socket" end
    local parent,issue = Channel.open(pair[0])
    if not parent then C.close(pair[1]); return nil,issue end
    return parent,pair[1]
end

function Channel:close()
    if self.fd then C.close(self.fd); self.fd=nil end
end

function Channel:send(record)
    local bytes,why = data.encode(record,limits)
    if not bytes then return nil,why end
    if #self.output>limits.max_bytes*2 then return nil,"companion is not responding" end
    self.output = self.output..("%08x"):format(#bytes)..bytes
    return self:flush()
end

function Channel:flush()
    if #self.output==0 then return true end
    local n = tonumber(C.send(self.fd,self.output,#self.output,flags))
    if n<0 and (ffi.errno()==again or ffi.errno()==4) then return true end
    if n<=0 then return nil,"companion disconnected" end
    self.output = self.output:sub(n+1)
    return true
end

local function parse(self)
    local records = {}
    while #self.input>=8 do
        local header = self.input:sub(1,8)
        local size = tonumber(header,16)
        if header:find("[^0-9a-f]") or not size or size<1 or size>limits.max_bytes then
            return nil,"invalid companion frame"
        end
        if #self.input<size+8 then break end
        local record = data.decode(self.input:sub(9,8+size),limits)
        if type(record)~="table" then return nil,"invalid companion record" end
        records[#records+1] = record
        self.input = self.input:sub(9+size)
    end
    return records
end

function Channel:poll()
    if not self.fd or not self:flush() then return nil,"disconnected" end
    local n = tonumber(C.recv(self.fd,self.buffer,16384,mac and flags or 0x40))
    if n<0 and (ffi.errno()==again or ffi.errno()==4) then return {} end
    if n<=0 then return nil,"disconnected" end
    self.input = self.input..ffi.string(self.buffer,n)
    return parse(self)
end

return Channel
