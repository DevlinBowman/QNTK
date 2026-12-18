-- Publish staged records by same-directory rename on local POSIX filesystems.
-- Each logical key has one stable advisory lock, released by close or process exit.
local ffi = require("ffi")
local Issue = require("memoria.issue")
assert(jit.os == "OSX" or jit.os == "Linux", "Use a storage backend for this platform")
ffi.cdef[[
    int fileno(void *stream);
    int fsync(int fd);
    int flock(int fd, int operation);
]]
local Files = {}
Files.__index = Files
local busy = jit.os == "OSX" and 35 or 11
local exclusiveNonblocking = 2 + 4

local function io_check(value, reason)
    if not value then Issue.raise("io", reason or "File operation failed") end
    return value
end

local function with_file(path, mode, optional, use)
    local file, reason, errno = io.open(path, mode)
    if optional and not file and errno == 2 then return nil end
    io_check(file, reason)
    local ok, result, info = pcall(use, file)
    local closed, failure = file:close()
    if not ok then error(result, 0) end
    io_check(closed, failure)
    return result, info
end

local function sync(file)
    if ffi.C.fsync(ffi.C.fileno(file)) ~= 0 then
        Issue.raise("io", "Could not sync file descriptor, errno " .. ffi.errno())
    end
end

function Files:locked(key, operation)
    return with_file(self.root .. key .. ".lock", "ab", false, function(file)
        if ffi.C.flock(ffi.C.fileno(file), exclusiveNonblocking) ~= 0 then
            if ffi.errno() == busy then Issue.raise("busy", "Another operation holds this record") end
            Issue.raise("io", "Could not lock record, errno " .. ffi.errno())
        end
        return operation()
    end)
end

function Files:read(name, visit)
    return with_file(self.root .. name, "rb", true, function(file)
        local size = io_check(file:seek("end"))
        local position = size
        local function read(offset, n)
            if n == 0 then return "" end
            if position ~= offset then io_check(file:seek("set", offset)) end
            local bytes = io_check(file:read(n))
            if #bytes ~= n then Issue.raise("io", "Short file read") end
            position = offset + n
            return bytes
        end
        return visit(read, size)
    end)
end

function Files:write(name, produce)
    return with_file(self.root .. name, "wb", false, function(file)
        local info = produce(function(bytes) io_check(file:write(bytes)) end)
        io_check(file:flush())
        sync(file)
        return info
    end)
end

function Files:publish(stage, target)
    io_check(os.rename(self.root .. stage, self.root .. target))
    with_file(self.root, "rb", false, sync)
    return true
end

function Files:discard(stage)
    local removed, reason, errno = os.remove(self.root .. stage)
    if not removed and errno ~= 2 then Issue.raise("io", reason) end
end

return function(location)
    assert(type(location) == "string" and #location > 0 and not location:find("%z"),
        "Supply an existing storage directory")
    return setmetatable({ root = location .. "/" }, Files)
end
