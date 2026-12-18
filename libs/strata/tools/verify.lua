-- Verify a trusted Lua rulebook and an optional expansion using the same admission path as play.
package.path="./?.lua;./?/init.lua;"..package.path
local S=require("lua.strata")
local C=require("lua.standard.content")
local library,game,expansion=arg[1],arg[2],arg[3]
local option=(expansion=="--explore" or expansion=="--history") and 3 or 4
if option==3 then expansion=nil end
local explore=arg[option]=="--explore" and arg[option+1]
local history=arg[option]=="--history" and not arg[option+1]
if not game or (arg[option] and not explore and not history) or arg[option+2] then
    io.stderr:write("Usage: luajit tools/verify.lua LIBRARY GAME.lua [ABILITIES.lua] [--explore MODEL.lua | --history]\n")
    os.exit(2)
end

local function read(path,...)
    local value=dofile(path)
    if type(value)=="function" then return value(...) end
    return value
end

local function report(row)
    local location=row.action or row.operation or game
    if row.requirement then location=location.." / "..row.requirement end
    if row.target then location=location.." on "..row.target end
    if row.instruction and row.instruction>0 then location=location.." (instruction "..row.instruction..")" end
    io.stderr:write(("[%s] %s\n  %s\n"):format(row.code,location,row.message))
    if row.hint then io.stderr:write("  "..row.hint.."\n") end
end

local assembled
local function book()
    assembled=read(game)
    if expansion then assembled=C.install(assembled,dofile(expansion)) end
    return assembled
end
local ok,issues,warnings=S.check(library,book,report)
if not ok then
    io.stderr:write(("Verification failed (%d).\n"):format(#issues))
    os.exit(1)
end
for _,warning in ipairs(warnings) do report(warning) end
if #warnings>0 then
    io.stderr:write(("%d advisory %s.\n"):format(#warnings,#warnings==1 and "finding" or "findings"))
end
if history then
    local plan=S.open(library,assembled):retention()
    local keys={}
    for key in pairs(plan) do keys[#keys+1]=key end
    table.sort(keys)
    print("Definition\tPayload lifetime\tReason")
    for _,key in ipairs(keys) do
        local row=plan[key]
        print(key,row.lifetime,row.reason)
    end
end
if explore then
    local model,limits=dofile(explore)
    local result=S.open(library,assembled):explore(model,limits)
    local failed=false
    for _,item in ipairs(result.findings) do
        local steps={}
        for _,step in ipairs(item.path) do
            local args={}
            for i,value in ipairs(step.args or {}) do args[i]=tostring(value) end
            local action=step.command and step.command.."("..table.concat(args,",")..")"
                or (step.decline and "decline" or "answer "..step.answer)
            steps[#steps+1]=step.actor.." "..action
        end
        local row=item.report
        local path=#steps==0 and "opening" or table.concat(steps," -> ")
        io.stderr:write(("[%s] %s\n"):format(row.code,path))
        if row.operation then io.stderr:write("  Operation "..row.operation.."\n") end
        local cause=row.cause or row
        if cause.message then io.stderr:write("  "..cause.message.."\n") end
        if row.code~="progress.suspected" then failed=true end
    end
    print(("Explored %d positions and %d inputs. Truncated %s. Incomplete evidence %s."):format(
        result.states,result.attempts,tostring(result.truncated),tostring(result.incomplete)))
    if failed then os.exit(1) end
    if not result.exhaustive then
        io.stderr:write("Exploration incomplete. Some positions, external events or inputs remain unchecked.\n")
        os.exit(3)
    end
end
print((explore and "Compiled " or "Verified ")..game..(expansion and " with "..expansion or "")..".")
