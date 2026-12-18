-- Exchange entire exclusive memberships at signed coordinates. Test aliasing,
-- retirement and rollback without using a second membership implementation.
local a=require("lua.author")
local D=require("lua.standard.definition")
local grid=require("lua.standard.space.coordinates")
local collections=require("lua.standard.collections")
local field=require("lua.standard.membership.field")
local C=require("tests.contracts.check")
local left,right=a.ref(1),a.ref(2)
local bag=a.get(left,"bag")
local book={
    fields={field("bag",{exclusive="Location"}),{"x","int",0},{"y","int",0},{"old","list",0}},
    entities={{id=1,x=-1,y=1},{id=2},{id=3,x=-2,y=2},{id=4,x=-1,y=1},{id=5,x=1,y=1}},
    definitions={
        D.command("Load","",{
            a.set(left,"bag",a.list(a.ref(5),a.ref(3),a.ref(4))),
            a.set(left,"old",bag),
        }),
        D.command("Trade","other:ref refuse:bool",{
            collections.swap(left,a.arg("other"),"bag"),
            a.guard(a.negate(a.arg("refuse")),"refused"),
        }),
        D.command("Retire","",{a.set(right,"bag",a.empty()),a.retire(a.ref(4))}),
        D.command("Recover","",{a.set(left,"bag",a.get(left,"old"))}),
        D.query("Taxicab","","int",grid.orthogonal(left,a.ref(3))),
        D.query("Near","radius:int","list",grid.within(bag,left,a.arg("radius"),"parcel")),
        D.query("Offset","dx:int dy:int","list",a.filter(bag,"parcel",
            grid.offset(left,a.var("parcel"),a.arg("dx"),a.arg("dy")))),
    },
}
local s=require("lua.strata").open(arg[1],book)
assert(s:submit(1,"Load",{}))
local function nearby(radius,expected)
    C.list("inclusive radius",s:query_items(1,"Near",{radius}),expected)
end
nearby(-1,{})
nearby(0,{4})
nearby(1,{3,4})
C.equal("orthogonal diagonal",s:query(1,"Taxicab",{}),2)
nearby(2,{5,3,4})
C.list("signed offset",s:query_items(1,"Offset",{-1,1}),{3})
C.list("opposite offset",s:query_items(1,"Offset",{1,-1}),{})
local before=s:save()
assert(not s:submit(1,"Trade",{1,false}))
local conflict=s:diagnostic()
C.equal("aliased write",conflict.code,"batch.duplicate")
C.equal("conflicting field",conflict.proposed,"bag")
C.equal("conflicting subject",conflict.subject,1)
C.unchanged("aliased batch rollback",s,before)
C.command(s,1,"Trade",{2,true},"refused")
nearby(2,{5,3,4})
C.command(s,1,"Trade",{2,false})
nearby(2,{})
s=C.recover(s)
C.list("ordered batch",s:items(s:get(2,"bag")),{5,3,4})
assert(s:submit(1,"Retire",{}))
before=s:save()
assert(not s:submit(1,"Recover",{}))
local d=s:diagnostic()
C.equal("retired member",d.code,"membership.retired")
C.equal("historical subject",d.subject,4)
C.equal("attempted destination",d.proposed_owner,1)
C.unchanged("rejected membership",s,before)
C.recover(s)
