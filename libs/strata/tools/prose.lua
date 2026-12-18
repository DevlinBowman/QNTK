-- Inspect vocabulary or compile one sentence through a trusted game's normal
-- admission path. Standard output can be redirected to a new declaration file.
package.path="./?.lua;./?/init.lua;"..package.path
local S=require("lua.strata")
local C=require("lua.standard.content")
local P=require("lua.prose")
local format=require("tools.prose.format")
local help=[[Usage: luajit tools/prose.lua LIBRARY [options] "sentence"
  --game FILE       trusted Strata Lua rulebook returning a game table (required)
  --params PARAMS   formal arguments for a generic expansion, e.g. "hero:ref item:ref"
  --name NAME       ability name
  --alias ROLE SYMBOL PHRASE   add a role-specific spelling for this invocation
  --map FILE        read one ROLE SYMBOL PHRASE per line from a plain text file
  --aliases [PHRASE]   inspect available meanings
  --forms           list accepted action forms
  --describe NAME   inspect a public operation or occurrence and its fields
  --emit            print a loadable Lua declaration after native admission]]

local function alias(roles,kind,symbol,text)
    assert(text,"expected role, symbol and phrase")
    roles[kind]=roles[kind] or {}
    roles[kind][symbol]=roles[kind][symbol] or {}
    table.insert(roles[kind][symbol],text)
end

local function mapping(roles,file)
    local lineNumber=0
    for line in io.lines(file) do
        lineNumber=lineNumber+1
        if not line:match("^%s*$") and not line:match("^%s*#") then
            local kind,symbol,text=line:match("^%s*(%S+)%s+(%S+)%s+(.+)%s*$")
            assert(text,file.." line "..lineNumber.." needs ROLE SYMBOL PHRASE")
            alias(roles,kind,symbol,text)
        end
    end
end

local function options(args)
    local opts={params="",name="Authored",extra={}}
    local i=2
    while i<=#args do
        local key=args[i]
        if key=="--alias" then
            alias(opts.extra,args[i+1],args[i+2],args[i+3])
            i=i+3
        elseif key=="--map" then
            mapping(opts.extra,assert(args[i+1],"missing map file"))
            i=i+1
        elseif key=="--game" or key=="--params" or key=="--name" or key=="--describe" then
            opts[key:sub(3)]=assert(args[i+1],"expected value after "..key)
            i=i+1
        elseif key=="--forms" or key=="--aliases" or key=="--emit" then opts[key:sub(3)]=true
        else
            assert(not opts.text and not key:match("^%-%-"),help)
            opts.text=key
        end
        i=i+1
    end
    return opts
end

local function prepare(opts)
    assert(opts.game,"supply a rulebook with --game FILE")
    local book=assert(dofile(opts.game))
    local terms,env=P.parameters(opts.params)
    local r=P.new(book,{aliases=terms,extra=opts.extra})
    return r,book,function()
        local ability,label=r:ability(opts.name,opts.params,opts.text,env)
        if not ability then return nil,label end
        local syntax=assert(r:parse(opts.text))
        return ability,{canonical=r:render(syntax),steps={label}},C.install(book,{ability})
    end
end

local function run()
    local opts=options(arg)
    local r,catalog,compile=prepare(opts)
    if opts.describe then
        for _,row in ipairs(C.describe(catalog,{semantics=true,occurrences=true})) do
            if row.name==opts.describe then print(format(row)) return end
        end
        error("unknown public declaration "..opts.describe,0)
    end
    if opts.forms then
        for _,form in ipairs(r:forms()) do print(form) end
        return
    end
    if opts.aliases then
        local rows=r.lookup(opts.text)
        assert(#rows>0,"unknown phrase")
        for _,row in ipairs(rows) do print(row.kind,row.name,row.phrase) end
        return
    end
    assert(opts.text,help)
    local ability,info,book=compile()
    if not ability then error(info,0) end
    S.open(arg[1],book)
    if opts.emit then
        print(format(ability))
        return
    end
    print(info.canonical)
    for _,step in ipairs(info.steps) do print("  "..step) end
    print("Admitted by Strata")
end

if not arg[1] or arg[1]=="--help" then print(help) return end
local ok,why=pcall(run)
if not ok then io.stderr:write("Withheld — "..tostring(why).."\n") os.exit(1) end
