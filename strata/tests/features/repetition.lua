-- A bounded repetition must freeze its count, compose with other iterators,
-- and survive checkpoints taken in the middle of a repeated choice.
local S=require("lua.strata")
local D=require("lua.standard.definition")
local a=require("lua.author")
local one=a.ref(1)
local value=a.get(one,"remaining")
local book={entities={{id=1},{id=2}},fields={{"remaining","int",2}},definitions={
    D.command("Run","",{
        a.times(0,{a.guard(false,"zero iterations")}),
        a.times(value,{
            a.set(one,"remaining",a.sub(value,1)),
            a.each(a.list(one,a.ref(2)),"who",{
                a.times(2,{a.emit("Pick",a.var("who"),a.prompt("amount",one,1,3))}),
            }),
        }),
    }),
    D.fact("Pick","who:ref amount:int"),
    D.command("LongPrompt","",{a.times(65537,{a.discard(a.prompt("pick",one,1,2))})}),
    D.command("Invalid","n:int",{a.set(one,"remaining",0),a.times(a.arg("n"),{})}),
}}
local s=S.open(arg[1],book)
local before=s:save()
assert(not s:submit(1,"LongPrompt",{}) and before==s:save())
for _,n in ipairs({-1,65536,100000}) do
    assert(not s:submit(1,"Invalid",{n}) and before==s:save())
end
assert(s:submit(1,"Run",{}))
for i=1,8 do
    s=s:restore(s:save())
    assert(s:answer(1,assert(s:pending(1)),i%3+1))
end
assert(not s:pending(1) and #s:events("Pick")==8 and s:get(1,"remaining")==0)
assert(s:save()==s:replay():save())
book.definitions[1]=D.command("Bad","",{a.times(true,{})})
assert(not pcall(S.open,arg[1],book))
