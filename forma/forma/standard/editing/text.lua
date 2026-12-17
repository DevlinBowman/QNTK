-- Decode Unicode scalar boundaries identically on LuaJIT and Lua. All
-- editor offsets are zero-based code point boundaries, never byte offsets.
local Text = {}
function Text.split(s)
    local out,i={},1
    while i<=#s do
        local b=s:byte(i)
        local n=b<128 and 1 or b>=194 and b<=223 and 2 or b>=224 and b<=239 and 3
            or b>=240 and b<=244 and 4
        if not n or i+n-1>#s then return nil end
        for j=i+1,i+n-1 do
            local part=s:byte(j)
            if part<128 or part>191 then return nil end
        end
        local second=s:byte(i+1)
        if b==224 and second<160 or b==237 and second>=160
            or b==240 and second<144 or b==244 and second>=144 then return nil end
        out[#out+1]=s:sub(i,i+n-1)
        i=i+n
    end
    return out
end

function Text.lines(chars)
    local lines,start={},0
    for i=1,#chars+1 do
        if chars[i]=="\n" or i>#chars then
            lines[#lines+1]={ first=start,last=i-1,text=table.concat(chars,"",start+1,i-1) }
            start=i
        end
    end
    return lines
end

function Text.locate(lines,offset)
    for i,line in ipairs(lines) do
        if offset<=line.last then return i,line end
    end
end

function Text.word(chars,k,direction)
    if direction<0 then
        while k>0 and chars[k]:match("%s") do k=k-1 end
        while k>0 and not chars[k]:match("%s") do k=k-1 end
    else
        while k<#chars and not chars[k+1]:match("%s") do k=k+1 end
        while k<#chars and chars[k+1]:match("%s") do k=k+1 end
    end
    return k
end
return Text
