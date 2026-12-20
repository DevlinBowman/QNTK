-- Bind declarations once for both checking and play. Only independent programs can be
-- checked after a failure because they resolve against the same complete set of signatures.
local ffi=require("ffi")
local Author=require("lua.author")
local Symbol=require("lua.symbol")
local observation=require("lua.symbol.observation")
local records=require("lua.records")
local diagnostics=require("lua.diagnostics")
local outcomes = require("lua.outcomes")
local errors=require("lua.compile_reports")
local sequence=require("lua.sequence")
local M={}
local text=require("lua.native_text")

local function declare(lib, game, spec, ok, number)
    sequence(spec.entities,"entities")
    sequence(spec.fields or {},"fields")
    sequence(spec.definitions,"definitions")
    sequence(spec.rules or {},"rules")
    sequence(spec.routes or {},"routes")
    require("lua.retention").declare(lib,game,spec.history,ok)
    records.define(lib,game,spec.records,ok)
    require("lua.symbol.links").check(spec)
    for _, f in ipairs(spec.fields or {}) do
        ok(lib, lib.st_field(game, text(f[1]), text(f[2]), number(f[3])))
        if f.claim then ok(lib,lib.st_claim(game,f[1],text(f.claim))) end
        if f.requires then ok(lib,lib.st_require_membership(game,f[1],text(f.requires))) end
        local m=f.membership
        if m then ok(lib,lib.st_membership(game,f[1],text(m.exclusive or ""),number(m.capacity or 0))) end
    end
    if spec.seed then ok(lib, lib.st_options(game, number(spec.seed))) end
    for field, scope in pairs(spec.expose or {}) do ok(lib, lib.st_expose(game, text(field), text(scope))) end
    for _, e in ipairs(spec.entities) do ok(lib, lib.st_entity(game, number(e.id))) end
    for _, e in ipairs(spec.entities) do
        for key, value in pairs(e) do
            if key ~= "id" then ok(lib, lib.st_seed(game, e.id, text(key), number(value))) end
        end
    end
    for _, d in ipairs(spec.definitions) do
        ok(lib, lib.st_declare(game, text(d.kind), text(d.name), text(d.params or ""), text(d.result or "void")))
    end
    for _, d in ipairs(spec.definitions) do
        if d.resolution then
            for _,entry in ipairs(sequence(d.resolution.entries,"resolution ranks")) do
                ok(lib,lib.st_rank(game,d.name,text(entry.name),number(entry.tier)))
            end
        end
        if d.nonrecursive~=nil then
            assert(type(d.nonrecursive)=="boolean",d.name.." expected boolean nonrecursive")
            if d.nonrecursive then ok(lib,lib.st_nonrecursive(game,d.name)) end
        end
        if d.scope then ok(lib,lib.st_scope(game,d.name,text(d.scope))) end
        if d.exported then ok(lib,lib.st_export(game,d.name)) end
    end
    for name,scope in pairs(spec.takebacks or {}) do
        ok(lib,lib.st_define_takeback(game,text(name),records.encode(scope)))
    end
    for _,route in ipairs(spec.routes or {}) do
        ok(lib,lib.st_route(game,text(route.family),number(route.key),text(route.definition)))
    end
end

local application=require("lua.symbol.application")

-- A fragment installed on its own may have no surrounding symbol catalog.
local function instructionValue(ctx,item,phase,token)
    if not application.direct(token) then return token.value or 0 end
    local use=token.sourceUse
    local programs=ctx.records and ctx.records.SymbolProgram
    if not use or not programs then return 0 end
    local caller,callee=programs[item.name],programs[token.name]
    if phase~="body" then return 0 end
    assert(caller and callee,"missing program owner in "..item.name)
    assert(caller.id==use.owner,"foreign call site in "..item.name)
    local node=ctx.records.Symbol[use.owner]
    local index=application.index(node,use,callee.id)
    assert(index,"invalid call site in "..item.name)
    return index
end

local function program(ctx,item,phase,target)
    if phase~="body" then observation.check(ctx.owners,ctx.records,item) end
    local body=Author.body(item,ctx.compact)
    local tokens=Author.lower(body,ctx.owners,ctx.compact,ctx.records,item)
    local code = ffi.new("st_code[?]", #tokens)
    for i, token in ipairs(tokens) do
        local row = code[i - 1]
        row.op, row.name, row.member = text(token.op), token.name and text(token.name), token.member and text(token.member)
        row.value = ctx.number(instructionValue(ctx,item,phase,token))
    end
    return ctx.lib.st_program(ctx.game,text(phase),text(item.name),text(target),code,#tokens),tokens,code
end

local function checked(lib,status)
    if status==0 or status==nil then error(assert(diagnostics.latest(lib)),0) end
    return status
end

local function attach(ctx,item,phase,target)
    local reports,analysis=ctx.reports,ctx.analysis
    local success,status,tokens,code=pcall(program,ctx,item,phase,target)
    if success and status~=0 then
        if analysis then analysis.keep(target,item.name,tokens) end
        if item.measurement then outcomes.collect(ctx, item, tokens) end
        return
    end
    local failure=success and diagnostics.latest(ctx.lib) or status
    local index=success and type(failure)=="table" and failure.instruction
    local token=index and tokens[index]
    local ordinal=token and application.direct(token) and tonumber(code[index-1].value)
    local report=errors.from(failure,item,tokens,ctx.records,ordinal)
    if not reports or report.category~="catalog" then error(report,0) end
    reports[#reports+1]=report
end

local function build(lib,game,spec,number,reports)
    if reports and type(spec)=="function" then spec=spec() end
    declare(lib,game,spec,checked,number)
    local analysis=reports and require("lua.analysis.init").new(spec)
    local ctx={lib=lib,game=game,number=number,reports=reports,analysis=analysis,records=spec.records,readers={},
        compact=spec.history and spec.history.mode~="inspection",owners=Symbol.programs(spec.definitions)}
    for _,d in ipairs(spec.definitions) do
        if d.body then attach(ctx,d,"body",d.name) end
    end
    for _,r in ipairs(spec.rules or {}) do attach(ctx,r,r.phase,r.on) end
    if reports and #reports>0 then return end

    local handle = checked(lib, lib.st_open(game))
    if #ctx.readers > 0 then
        local ok, failure = pcall(outcomes.verify, lib, handle, spec.definitions, ctx.readers)
        if not ok then
            lib.st_close(handle)
            error(failure, 0)
        end
    end
    return handle, analysis
end

local function compile(lib,spec,number,reports)
    local game=checked(lib,lib.st_create())
    local success,result,analysis=pcall(build,lib,game,spec,number,reports)
    lib.st_destroy(game)
    if success then return result,analysis end
    local report=errors.from(result)
    if reports then
        reports[#reports+1]=report
    else
        local detail=report.detail and (" ("..report.detail..")") or ""
        error(report.message..detail,3)
    end
end

function M.open(lib,spec,number)
    return compile(lib,spec,number)
end

function M.check(lib,spec,number,onError,onWarning)
    local reports={}
    local handle,analysis=compile(lib,spec,number,reports)
    local warnings={}
    if analysis then
        local ok,result=pcall(analysis.inspect,lib,handle)
        lib.st_close(handle)
        if not ok then error(result,0) end
        warnings=result
    end
    if onError then
        for _,report in ipairs(reports) do onError(report) end
    end
    if onWarning then
        for _,warning in ipairs(warnings) do onWarning(warning) end
    end
    return #reports==0,reports,warnings
end
return M
