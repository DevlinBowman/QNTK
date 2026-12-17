"""Validate outcome identities and semantics on a fixed program before tracing games."""

import subprocess
from .instrument import Instrument

PROGRAM = """local n = 0
local function value(v) n=n+1 return v,"unused" end
local out = value(false) and error("short circuit") or value(0)
if(out) then n=n+1 elseif false then error("dead") end
if nil then error("dead") elseif value("") then n=n+1 end
for i=1,3 do if i==2 then break end end
for _,v in ipairs({}) do error("empty") end
for i=1,2 do while false do break end end
repeat n=n-1 until n==3
while n > 2 do n=n-1 end
local function later(x) if x then return x end end
local function stop() for i=1,2 do return i end end
local function nothing() end
local function combine(a,b) return a and b or nothing() end
assert(select("#",combine(false,2))==1)
assert(combine(true,0)==0)
local repeated=0
for _,item in ipairs({0,1}) do
    for j=1,3 do repeated=repeated+1 break end
    repeated=repeated+item
end
assert(repeated==3)
local marker=[=[if a or b then]=] -- and false
return out,n,stop(),marker,value("tail")
"""

CHECK = """
local expected={['and']={'F','FT'},['or']={'F','FT'},['if']={'T','F','FT',''},
    ['elseif']={'','T'},['for']={'T','F','FT','T','FT','T'},['until']={'FT'},['while']={'F','FT'}}
local function run(fn)
    local v={fn()}
    assert(#v==6 and v[1]==0 and v[2]==2 and v[3]==1 and v[5]=='tail' and v[6]=='unused')
    return table.concat(v,"|")
end
local seen={}
function __strata_branch(i,v)
    seen[i]=bit.bor(seen[i] or 0,v and 2 or 1)
    return v
end
assert(run(assert(loadfile(arg[1])))==run(assert(loadfile(arg[2]))))
local names={[0]="","F","T","FT"}
for id=1,#arg-2 do
    local key=arg[id+2]
    local wanted=table.remove(expected[key],1)
    assert(wanted==names[seen[id] or 0],"wrong outcome for "..key.." at "..id)
end
for _,list in pairs(expected) do assert(#list==0) end
"""


def verify(directory, luajit):
    original = directory / "control.lua"
    instrumented = directory / "traced.lua"
    original.write_text(PROGRAM)
    sites = []
    instrumented.write_text(Instrument("control.lua", PROGRAM, sites).render())
    keys = [row[3] for row in sites]
    subprocess.run([luajit, "-", original, instrumented, *keys], input=CHECK, text=True, check=True)
