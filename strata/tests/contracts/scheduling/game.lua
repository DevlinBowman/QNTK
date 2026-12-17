-- Three desks receive independent queued appointments. Only ringing a
-- particular desk advances it. Cancellation clears all its appointments.
local S=require("lua.standard")
local D=require("lua.standard.definition")
local a=require("lua.author")
local engine=require("lua.strata")

return function(lib)
    local bell=S.Symbols.define("Fact","Bell")
    local tickets=S.Time.schedule("Ticket",{event=bell,key="desk",queued=true})
    local actor=a.actor()
    local base={entities={{id=1},{id=2},{id=3}},definitions={
        D.fact(bell,"desk:ref"),
        D.command("Book","",{tickets.enqueue(actor)}),
        D.command("Cancel","",{tickets.cancel(actor)}),
        D.command("Ring","",{a.emit(bell,actor)}),
        D.command("Refuse","",{a.emit(bell,actor),a.guard(false,"refused")}),
        D.query("Next","","event",tickets.origin(actor)),
        D.query("Open","","bool",tickets.active(actor)),
        D.query("Count","","int",tickets.uses(actor)),
        D.query("CanCancel","","bool",tickets.allowed.cancel(actor)),
    }}
    return engine.open(lib,S.compose(base,tickets)),tickets
end
