-- Read and execute the same action with explicit, implicit and aliased
-- subjects. Ambiguity and malformed typed arguments must never select a rule.
local P=require("lua.prose")
local R=require("lua.standard.rulebook")
local D=require("lua.standard.definition")
local a=require("lua.author")
local C=require("tests.contracts.check")
local Content=require("lua.standard.content")
local subject,n=a.arg("subject"),a.arg("n")
local action=D.export(D.procedure("Credit","subject:ref n:int",{
    a.guard(a.invoke("Customer",subject),"not a customer"),
    a.guard(a.lt(-2,n),"minimum"),a.guard(a.lt(0,n),"minimum"),
    a.guard(a.lt(n,7),"maximum"),a.guard(a.lt(n,5),"maximum"),
    a.set(subject,"amount",n),
},"int",n))
local book={entities={{id=1},{id=2}},fields={{"amount","int",0}},definitions={
    R.concept("Customer",{where=function(item) return a.eq(item,a.ref(2)) end}),
    action,D.export(D.procedure("Reset","",{})),
}}
local aliases={Customer={client={"the buyer"," THE   buyer "}},ref={other={"the buyer"}}}
local config={Credit={forms={"give {n}","give {n} to {subject:Customer}"},defaults={subject="client"}},
    Reset={forms={"reset"}}}
local reader=P.new(book,{actions=config,aliases=aliases,extra={Customer={client={"customer","CUSTOMER"}}}})
local env={client=a.arg("client")}
C.equal("one alias",#reader.lookup("THE BUYER","Customer"),1)
C.equal("independent roles",#reader.lookup("the buyer"),2)
C.equal("distinct spellings",#reader.lookup(),3)
C.equal("role vocabulary",#reader.lookup(nil,"Customer"),2)
C.equal("zero arguments",reader:phrase("Reset"),"reset")
C.equal("implicit subject",reader:phrase("Credit",{n=1}),"give 1")
local long=assert(reader:parse("give 4 to customer"))
C.equal("slot concept",long.slots.subject.kind,"Customer")
C.equal("canonical rendering",reader:render(long),"give 4 to the buyer")
local function fails(reason,fn,...)
    local value,why=fn(reader,...)
    assert(not value and why:find(reason,1,true),tostring(why))
end
fails("unsupported Action",reader.ability,"Bad","","take 2",env)
fails("no binding",reader.ability,"Bad","","give 2")
fails("minimum 1",reader.ability,"Bad","","give 0",env)
fails("maximum 4",reader.ability,"Bad","","give 5",env)
fails("expected a published",reader.call,{kind="Action",name="Hidden"})
fails("expected a published",reader.call,{kind="Query",name="Credit"})
fails("invalid slot n",reader.call,{kind="Action",name="Credit",slots={}},env)
long.slots.n=long.slots.subject
fails("invalid slot n",reader.call,long,env)
local function malformed(reason,spec)
    local ok,why=pcall(P.new,book,spec)
    assert(not ok and why:find(reason,1,true),why)
end
malformed("unknown default",{actions={Credit={defaults={missing="client"}}}})
malformed("invalid slot",{actions={Credit={forms={"give {n:ref} to {subject}"}}}})
malformed("expected literal alias",{aliases={ref={name={2}}}})
malformed("unknown alias destination",{extra=aliases})
malformed("unknown alias destination",{aliases={},extra=aliases})
malformed("invalid slot",{rules={Thing={{"Thing","{key}"}}}})
local mixed=P.new(book,{rules={Word={{"A","{key:Color}","{key:Tone}"}}},
    aliases={Color={Red={"red"}},Tone={Bright={"red"}}}})
local ambiguous,message=mixed:parse("red","Word")
assert(not ambiguous and message:find("Bright or Red",1,true),tostring(message))
local overlap=P.new(book,{actions={
    Credit={forms={"reset."},defaults={n="one",subject="client"}},Reset=config.Reset,
}})
local text,why=overlap:phrase("Credit")
C.equal("shadowed spelling",text,nil)
C.equal("ambiguous output",why,"inconsistent spelling")
local rules={Customer={{"client","the buyer"}}}
local byRule=P.new(book,{actions=config,rules=rules})
C.equal("rule refinement",assert(byRule:parse("give 3 to the buyer")).slots.subject.kind,"Customer")
local function run(text,value)
    local ability=assert(reader:ability("Award","client:ref",text,env))
    local game=Content.install(book,{ability})
    table.insert(game.definitions,D.command("Run","",{a.invoke("Award",a.ref(2))}))
    local s=require("lua.strata").open(arg[1],game)
    C.command(s,1,"Run",{})
    C.equal("bound amount",s:get(2,"amount"),value)
    C.equal("other subject",s:get(1,"amount"),0)
    C.recover(s)
end
run("give 1",1)
run("give 4 to customer",4)
