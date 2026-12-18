-- Exercise partial host transfers on a real, paused match. Discard the
-- incomplete destination and restart from byte one on the same session.
local C=require("tests.contracts.check")

local function interrupted_write(s,bytes)
    local first
    local function write(chunk)
        if first then return nil,"storage full" end
        first=chunk
        return true
    end
    C.rejects("storage full",s.save_to,s,write)
    C.equal("partial checkpoint prefix",first==bytes:sub(1,#first) and #first<#bytes,true)
    C.unchanged("writer retry",s,bytes)
end

local function reader(bytes,stop)
    local offset=0
    return function(n)
        if offset==stop then return nil,"source disconnected" end
        offset=offset+n
        return bytes:sub(offset-n+1,offset)
    end
end

return function(s)
    local bytes=s:save()
    interrupted_write(s,bytes)
    -- The body has already been decoded. Withhold just the integrity footer.
    C.rejects("source disconnected",s.restore_from,s,reader(bytes,#bytes-8),#bytes)
    C.unchanged("reader isolation",s,bytes)
    local restored=s:restore_from(reader(bytes),#bytes)
    C.unchanged("reader retry",restored,bytes)
    return restored
end
