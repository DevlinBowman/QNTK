-- Trace possible execution from game inputs. Include every conditional branch and every
-- registered target for a dynamic key so a missing path is meaningful even with dynamic routing.
local direct={call=true,attempt=true,permits=true,again=true,emit=true,publish=true}
local queued={enqueue=true,queue=true}
local M={}

local function routes(book)
    local families={}
    for _,row in ipairs(book.routes or {}) do
        local family=families[row.family] or {byKey={},names={}}
        family.byKey[row.key]=row.definition
        family.names[#family.names+1]=row.definition
        families[row.family]=family
    end
    return families
end

local function dispatch(token,family,visit,owner,warn)
    local key=token.inputs and token.inputs[1]
    local isWork=token.op=="enqueue_by"
    if type(key)~="number" then
        for _,name in ipairs(family.names) do visit(name,isWork) end
    elseif family.byKey[key] then
        visit(family.byKey[key],isWork)
    else
        warn{code="logic.missing_route_key",operation=owner,constraint=token.name,key=key,
            message=owner.." requests key "..key.." from "..token.name..", which has no such route.",
            hint="Register the target with D.route or correct the key at this call."}
    end
end

local function edges(token,families,visit,owner,warn)
    local op=token.op
    if direct[op] then visit(token.name,false)
    elseif queued[op] then visit(token.name,true)
    elseif op=="rewrite" or op=="rewrite_at" then visit(token.member,true)
    elseif op=="dispatch" or op=="enqueue_by" then
        dispatch(token,families[token.name],visit,owner,warn)
    end
end

local function trace(book,programs,warn)
    local pending,visited,work,queuedBy={},{},{},{}
    local families=routes(book)
    local function add(name)
        if visited[name] then return end
        visited[name]=true
        pending[#pending+1]=name
    end
    for _,d in ipairs(book.definitions) do
        if d.kind=="command" or d.kind=="interrupt" then add(d.name) end
    end
    local index=1
    while index<=#pending do
        local name=pending[index]
        index=index+1
        for _,program in ipairs(programs[name] or {}) do
            local function visit(target,isWork)
                add(target)
                if isWork and not queuedBy[target] then
                    queuedBy[target]=program.name
                    work[#work+1]={name=target,via=program.name}
                end
            end
            for _,token in ipairs(program.tokens) do edges(token,families,visit,program.name,warn) end
        end
    end
    return visited,work
end

local function coverage(d,work,warn)
    local ranked={}
    for _,entry in ipairs(d.resolution.entries) do ranked[entry.name]=true end
    for _,item in ipairs(work) do
        if not ranked[item.name] then
            local policy=d.resolution.name
            warn{code="logic.unranked",operation=policy,constraint=item.name,via=item.via,
                message=item.via.." can schedule "..item.name..", which has no rank in "..policy..".",
                hint="Add a tier for this operation if it can be pending when the policy runs."}
        end
    end
end

function M.check(book,programs,warn)
    local visited,work=trace(book,programs,warn)
    for _,d in ipairs(book.definitions) do
        if d.kind=="ability" and not visited[d.name] then
            warn{code="logic.unreachable_ability",operation=d.name,
                message="No command or interrupt in this rulebook can reach Ability "..d.name..".",
                hint="Check its entry command, reaction or dispatch route in the assembled game."}
        end
        if d.resolution and visited[d.name] then coverage(d,work,warn) end
    end
end
return M
