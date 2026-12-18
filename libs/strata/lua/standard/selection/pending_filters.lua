-- Compile named restrictions on the frozen receipt once. Projection, direct
-- targeting and late Select share the same ordered native query arguments.
local sequence=require("lua.sequence")
local inputs=require("lua.inputs")
local a=require("lua.author")
local M={}
local reserved={source=true,selector=true,anchor=true,name=true,kind=true,result=true,query=true,
    enemy=true,mode=true,order=true,count=true,minimum=true,maximum=true}

function M.compile(spec,params)
    local types,keys,signature,known={},{},{},{}
    for key,kind in inputs.signature(params) do types[key]=kind end
    local function add(key)
        assert(type(key)=="string" and key:match("^[%a_][%w_]*$"),"invalid pending filter")
        assert(not reserved[key] and not known[key] and not known[key.."Key"],"reserved or duplicate pending filter "..key)
        assert(not params or types[key]=="int","expected integer binding field "..key)
        known[key],known[key.."Key"]=true,true
        keys[#keys+1]=key
        signature[#signature+1]=key..":int"
    end
    if spec.group then add(spec.group) end
    for _,key in ipairs(sequence(spec.filters or {},"pending filters")) do add(key) end
    -- Keep the original category argument even on ungrouped domains.
    local native="player:ref relation:int category:int"
    for i=2,#keys do native=native.." filter"..i..":int" end
    return {keys=keys,params=table.concat(signature," "),native=native}
end

local function argument(i)
    return a.arg(i==1 and "category" or "filter"..i)
end

function M.checks(domain,body,valid,receipt)
    for i,key in ipairs(domain.filters.keys) do
        local value=argument(i)
        body[#body+1]=a.when(a.both(valid,a.negate(a.eq(value,0))),{
            a.assign("valid",a.eq(a.event_arg(domain.binding,receipt,key),value)),
        })
    end
end

function M.configure(domain,input,target,groups)
    for _,key in ipairs(domain.filters.keys) do
        local value=target[key]
        if value~=nil then
            local resolve=groups and groups[key]
            if resolve then
                input[key]=value
                value=resolve(value)
            end
            assert(type(value)=="number" and value%1==0,"invalid pending "..key)
            input[key.."Key"]=value
        end
    end
end

function M.arguments(domain,values)
    local args={0}
    for i,key in ipairs(domain.filters.keys) do
        if values then args[i]=values[key.."Key"] or values[key] or 0
        else args[i]=argument(i) end
    end
    return unpack(args)
end
return M
