-- Turn a single player's published view into decisions. The transport owns
-- authorization and retries. This adapter needs no session or game data.
local Player={}
Player.__index=Player
-- Keep retries independent across seats without retaining abandoned endpoints.
local serial=setmetatable({},{__mode="k"})
local menuLimit=1024

local function answers(request)
    local rows,range={}
    local function add(row)
        row.answer=request.id
        rows[#rows+1]=row
    end
    if request.choices then
        for _,id in ipairs(request.choices) do
            local item=request.details and request.details[id]
            add{name=request.name,data=item,value=id,subject=id}
        end
    elseif not request.declineOnly then
        if request.max-request.min>=menuLimit then
            range={min=request.min,max=request.max}
        else
            for i=request.min,request.max do
                add{name=request.options and request.options[i] or request.name,value=i}
            end
        end
    end
    if request.requirement=="may" then add{name="Decline",decline=true} end
    return rows,range
end

-- Only one input can commit at this revision. Retrying it on the same page
-- reuses its receipt. A different input cannot consume that receipt.
local function sender(endpoint,revision,answer)
    serial[endpoint]=(serial[endpoint] or 0)+1
    local receipt="player-"..revision.."-"..serial[endpoint]
    return function(kind,row)
        if type(row)~="table" then return nil,"expected a choice" end
        local message={version=1,kind=kind,revision=revision,route=row.route}
        if kind=="submit" then message.id=receipt end
        if not row.route then
            message.answer=row.answer or answer
            message.value,message.decline=row.value,row.decline
        elseif row.answer or row.decline or row.value~=nil then
            return nil,"choose one input"
        end
        return endpoint(message)
    end
end

function Player.read(endpoint)
    local state,reason=endpoint{version=1,kind="view"}
    if not state then return nil,reason end
    local request=state.request
    local rows,range=state.routes
    if request then rows,range=answers(request) end
    return setmetatable({state=state,rows=rows,range=range,
        send=sender(endpoint,state.revision,request and request.id)},Player)
end

-- Iterate once per published member while keeping every admitted price
-- available for selection. Prompt answers and ordinary commands stay distinct.
function Player:actions()
    local groups,actions={},{}
    for _,row in ipairs(self.rows) do
        local data=row.data
        local key=not self.state.request and type(data)=="table" and data.method and data.member
        if key then
            local group=groups[key]
            if not group then
                group={}
                groups[key]=group
                actions[#actions+1]={row,group}
            end
            group[#group+1]=row
        else
            actions[#actions+1]={row}
        end
    end
    local index=0
    return function()
        index=index+1
        if actions[index] then return unpack(actions[index]) end
    end
end

function Player:choices(row) return self.send("choices",row) end
function Player:preview(row) return self.send("preview",row) end
function Player:submit(row) return self.send("submit",row) end

return Player
