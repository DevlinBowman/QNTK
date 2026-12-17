-- Carry the same trusted checkpoint bytes through strings or bounded host transfers.
-- Keep Lua errors inside the callback and release its FFI slot before raising them.
local ffi=require("ffi")

local function transfer(s,kind,handle,n)
    local failed,failure
    local callback=ffi.cast(kind,function(_,buffer,size)
        local ok,why=pcall(handle,buffer,size)
        if not ok then failed,failure=true,why return 0 end
        return 1
    end)
    local observing=s.observing
    s.observing=true
    local success,result
    if n then success,result=pcall(s.lib.st_restore_stream,s.handle,n,callback,nil)
    else success,result=pcall(s.lib.st_save_stream,s.handle,callback,nil) end
    s.observing=observing
    callback:free()
    if failed then error(failure,3) end
    if not success then error(result,3) end
    return result
end
-- LuaJIT cannot call back into a trace that invoked the native transfer.
jit.off(transfer)

return function(Session,wrap,ok)
    function Session:save_to(write)
        local total=0
        local function emit(buffer,n)
            local accepted,why=write(ffi.string(buffer,n))
            assert(accepted,why or "checkpoint write failed")
            total=total+n
        end
        ok(self.lib,transfer(self,"st_sink",emit))
        return total
    end

    function Session:save()
        local parts={}
        self:save_to(function(bytes)
            parts[#parts+1]=bytes
            return true
        end)
        return #parts==1 and parts[1] or table.concat(parts)
    end

    function Session:restore_from(read,n)
        assert(not self.observing,"cannot restore during progress observation")
        assert(type(n)=="number" and n>=24 and n<=2^53-1 and n%1==0,"invalid checkpoint size")
        local function receive(buffer,count)
            local bytes,why=read(count)
            assert(type(bytes)=="string" and #bytes==count,why or "incomplete checkpoint")
            ffi.copy(buffer,bytes,count)
        end
        local restored=wrap(self.lib,transfer(self,"st_source",receive,n),self.signatures)
        return restored:watch_progress(self.progressObserver)
    end

    function Session:restore(bytes)
        assert(not self.observing,"cannot restore during progress observation")
        if #bytes>64*1024*1024 then
            local offset=0
            return self:restore_from(function(n)
                offset=offset+n
                return bytes:sub(offset-n+1,offset)
            end,#bytes)
        end
        local restored=wrap(self.lib,self.lib.st_restore(self.handle,bytes,#bytes),self.signatures)
        return restored:watch_progress(self.progressObserver)
    end

    function Session:replay(omit)
        if omit~=nil then
            assert(type(omit)=="number" and omit%1==0 and omit>=0 and omit<=2^53-1,"invalid replay revision")
        end
        return wrap(self.lib,self.lib.st_replay(self.handle,omit or 0),self.signatures)
    end
end
