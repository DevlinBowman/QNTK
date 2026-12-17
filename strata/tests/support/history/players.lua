-- Mirror every player message across fresh endpoints with disjoint reference
-- namespaces. Only translate the endpoint prefix, including in keyed data.
local host=require("app.match")
local P={}

local function equal(x,y,path)
    if x==y then return end
    if type(x)~="table" or type(y)~="table" then
        error(path.." differs ("..tostring(x)..", "..tostring(y)..")")
    end
    for k,v in pairs(x) do equal(v,y[k],path.."."..tostring(k)) end
    for k in pairs(y) do assert(x[k]~=nil,path.." unexpected "..tostring(k)) end
end

-- Endpoint pairs deliberately occupy disjoint viewer namespaces. Translate only that session prefix.
local function translate(value,offset)
    if type(value)=="string" then
        return (value:gsub("^v(%d+)/",function(n) return "v"..(tonumber(n)+offset).."/" end))
    end
    if type(value)~="table" then return value end
    local copy={}
    for k,v in pairs(value) do copy[translate(k,offset)]=translate(v,offset) end
    return copy
end

P.equal=equal
function P.join(sessions)
    local hosts={}
    for i,s in ipairs(sessions) do
        hosts[i]=host.players(s,{{activity=32},{activity=32}})
    end
    local function player(seat)
        return function(message)
            local value,why=hosts[1].player(seat)(message)
            for i=2,#hosts do
                local offset=2*(i-1)
                local other,reason=hosts[i].player(seat)(translate(message,offset))
                local label=message.kind.." at "..sessions[1]:revision().." peer "..i
                equal(why,translate(reason,-offset),label)
                equal(value,translate(other,-offset),label)
            end
            return value,why
        end
    end
    local function nextSeat()
        local seat=hosts[1].nextSeat()
        for i=2,#hosts do equal(seat,hosts[i].nextSeat(),"next seat") end
        return seat
    end
    return {player=player,nextSeat=nextSeat}
end

return P
