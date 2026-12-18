-- Track unavoidable calls before any possible exit. Skip conditional bodies but resume
-- after their closing instructions when every branch still has to fall through.

local function calls(tokens)
    local names,depth={},0
    for _,token in ipairs(tokens) do
        local op=token.op
        if op=="require" or op=="return" then break end
        if depth==0 and op=="call" then names[#names+1]=token.name end
        if token.steps then depth=depth+1 end
        if op=="end" then depth=depth-1 end
    end
    return names
end

local function cycle(stack,start,name,warn)
    local path={}
    for i=start,#stack do path[#path+1]=stack[i].name end
    path[#path+1]=name
    warn{code="logic.query_cycle",operation=name,path=path,
        message="Queries call back into themselves before any exit can stop the cycle. "..table.concat(path," -> "),
        hint="Check concept inheritance and query dependencies for a missing base case."}
end

local function explore(root,graph,done,warn)
    local stack,active={},{}
    local function enter(name)
        stack[#stack+1]={name=name,index=1}
        active[name]=#stack
    end
    enter(root)
    while #stack>0 do
        local frame=stack[#stack]
        local target=graph[frame.name][frame.index]
        frame.index=frame.index+1
        if not target then
            done[frame.name]=true
            active[frame.name]=nil
            stack[#stack]=nil
        elseif active[target] then cycle(stack,active[target],target,warn)
        elseif not done[target] then enter(target) end
    end
end

return function(book,programs,warn)
    local graph,done={},{}
    for _,d in ipairs(book.definitions) do
        if d.kind=="query" then graph[d.name]=calls(programs[d.name][1].tokens) end
    end
    for _,d in ipairs(book.definitions) do
        if graph[d.name] and not done[d.name] then explore(d.name,graph,done,warn) end
    end
end
