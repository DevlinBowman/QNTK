-- Conflicting readings, recursive forms and extreme quantities must fail
-- predictably without poisoning the next independent expansion.
local P=require("lua.prose")
local D=require("lua.standard.definition")
local C=require("tests.contracts.check")
local book={definitions={D.export(D.procedure("Send","to:ref n:int",{}))}}
local function reader(form)
    return P.new(book,{actions={Send={forms={form}}},aliases={ref={West={"dock","west"}}}})
end
local function rejects(why,fn,...)
    local ok,message=pcall(fn,...)
    C.equal("invalid grammar",ok,false)
    assert(message:find(why,1,true),message)
end
rejects("invalid slot Send.to",reader,"send {to:int} {n}")
rejects("unknown parameter Send.x",reader,"send {x} {n}")
rejects("left recursion",P.new,book,{rules={
    Source={{"A","{item:Place} nearby"}},Place={{"B","{origin:Source} ahead"}},
}})
local ambiguous=P.new(book,{actions={Send={forms={"send {n} to {to}","send {n:int} to {to:ref}"}}},
    aliases={ref={West={"dock"}}}})
local phrase,why=ambiguous:phrase("Send",{n=1,to="dock"})
C.equal("ambiguous phrase",phrase,nil)
assert(why:find("multiple complete readings",1,true))
local r=reader("send {n} to {to}")
local function refusal(parser,text,kind,fragment)
    local node,why=parser:parse(text,kind)
    C.equal("no executable reading",node,nil)
    assert(why:find(fragment,1,true),why)
end
refusal(r,{},"Action","oversized input")
refusal(r,("x"):rep(2049),"Action","oversized input")
refusal(r,("x "):rep(97),"Action","oversized sentence")
refusal(r,"  .","Action","empty")
refusal(r,"send 1 to","Action","end")
for _,n in ipairs({-2147483649,2147483648,0.1}) do
    refusal(r,"send "..n.." to dock","Action","unsupported")
end
for _,n in ipairs({-2147483648,0,2147483647}) do
    local text=assert(r:phrase("Send",{to="west",n=n}))
    local node=assert(r:parse(text))
    C.equal("integer round trip",node.slots.n.number,n)
    C.equal("named destination",node.slots.to.name,"West")
    C.equal("canonical rendering",r:render(node),text)
end
C.equal("unknown phrase",r:phrase("Other",{}),nil)
C.equal("unknown role",r:phrase("Send",{other=1}),nil)
C.equal("bad amount",r:phrase("Send",{to="dock",n="many"}),nil)
local node=assert(r:parse("send 1 to dock"))
node.slots.n.kind="ref"
C.equal("changed role",r:call(node),nil)
rejects("missing form",r.render,r,node)
rejects("missing form",r.render,r,{name="Unknown",kind="Other",slots={}})

local grammar=P.new(book,{rules={
    Path={{"End","stop"},{"More","go {next:Path}"}},
    Prefix={{"Prefix","{x:Path} here"}},
    Pair={{"Pair","{x:Path} {y:Path}"}},
    Branch={{"A","go {x:Branch}"},{"B","go {x:Branch}"},{"End","stop"}},
    Name={{"One","dock"},{"Two","dock"}},
    Deep={{"Order","{count:int} for {name:Name}"}},
    Either={{"Object","{x:int}","{y:int}"}},
    Twice={{"Object","{x:int}","{x:int}"}},
}})
refusal(grammar,("go "):rep(48).."stop","Path","grammar search limit reached")
refusal(grammar,("go "):rep(15).."stop","Branch","grammar search limit reached")
refusal(grammar,"1 for dock","Deep","One or Two")
refusal(grammar,"1","Either","different readings")
refusal(grammar,"1","Twice","multiple complete readings")
local path=assert(grammar:parse("go stop here","Prefix"))
C.equal("post-limit parse",grammar:render(path),"go stop here")
