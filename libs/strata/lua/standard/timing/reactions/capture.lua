-- Link one captured reaction to its attempted admission before target input.
-- A lapse or scheduler stop closes that same identity without inventing work.
local a=require("lua.author")
local D=require("lua.standard.definition")
local C={}
local fact="Timing.claimed"
local capture,work=a.arg("capture"),a.arg("work")
local function claim(receipt,item,stopped)
    return a.invoke("Timing.claim",receipt,item,stopped)
end

function C.represent(receipt,item) return claim(receipt,item,false) end
function C.lapse(receipt) return claim(receipt,a.opening(),false) end
function C.stop(receipt) return claim(receipt,a.opening(),true) end
function C.reject(item) return a.emit("Timing.rejected",item) end
function C.lookup(receipt) return a.history_by(fact,"capture",receipt) end
function C.source(item) return a.invoke("Timing.capture",item) end

function C.definitions()
    local link=a.history_by(fact,"work",work)
    return {
        D.fact(fact,"capture:event work:event stopped:bool"),
        D.fact("Timing.rejected","work:event"),
        D.query("Timing.rejection","work:event","event",a.history_by("Timing.rejected","work",work)),
        D.procedure("Timing.claim","capture:event work:event stopped:bool",{
            a.guard(a.negate(a.eq(capture,a.opening())),"missing capture"),
            a.guard(a.eq(C.lookup(capture),a.opening()),"capture already claimed"),
            a.emit(fact,capture,work,a.arg("stopped")),
        }),
        D.query("Timing.by.capture","capture:event","event",C.lookup(capture)),
        D.guarded_query("Timing.capture","work:event","event",
            a.both(a.negate(a.eq(work,a.opening())),a.is_event(fact,link)),
            a.event_arg(fact,link,"capture"),a.opening()),
    }
end

function C.inspect(s,actor,receipt)
    local row=s:entry(s:position(receipt))
    assert(row.kind=="fact","expected a reaction capture")
    local channel=assert(s:record("TimingCapture",row.name),"untracked reaction")
    local id=s:query(actor,"Timing.by.capture",{receipt})
    local result={capture=receipt,channel=row.name,execution=channel.execution,status="captured",args=row.args}
    result.inputs=s:inputs(row)
    if id==0 then return result end
    result.claim=id
    local claim=s:inputsAt(id,fact)
    if claim.work==0 then
        result.status=claim.stopped==1 and "stopped" or "lapsed"
        return result
    end
    result.work=claim.work
    result.progress=s:work_state(result.work)
    local activation=s:query(actor,"Timing.activation",{result.work})
    if activation~=0 then
        result.status,result.cause="admitted",activation
    else
        local rejection=s:query(actor,"Timing.rejection",{result.work})
        result.status=rejection==0 and "targeting" or "rejected"
        if rejection~=0 then result.rejection=rejection end
    end
    return result
end

return C
