-- Resolve one impact against its final recipient. Publish the applied
-- quantity and the destruction it caused independently of any reward.
local a = require("lua.author")
local D = require("lua.standard.definition")
local R = require("lua.standard.rulebook")
local Damage = require("lua.standard").Symbols.define("Action","Damage")
local unit,amount = a.arg("unit"),a.arg("amount")
local health = require("lua.standard").Quantity.define("Health",{field="hp",initial=5})
local hp = health.value(unit)
local params = "unit:ref amount:int"

local function impact()
    local actual = a.var("actual")
    return R.action(Damage,{
        params=params,requires={{"live",a.lt(0,hp)},{"positive",a.lt(0,amount)}},
        apply={
            a.let("loss",a.max(0,a.sub(amount,a.get(unit,"armor")))),
            a.let("actual",a.sub(0,health.change(unit,a.sub(0,a.var("loss"))))),
            a.emit("Hit",unit,amount,actual,hp),
        },
    })
end

local function consequences()
    return {
        D.context(D.fact("Hit","unit:ref requested:int applied:int remaining:int"),{
            unit={role="subject"},applied={role="quantity"},remaining={},
        }),
        D.context(D.fact("Destroyed","unit:ref"),{unit={role="subject"}}),
    }
end

return function(book,redirects)
    local damage = D.compose(book,health,impact(),{
        definitions=consequences(),
        rules={D.rule("after","CheckLoss","Hit",{
            a.when(a.both(a.lt(0,a.arg("applied")),a.eq(a.arg("remaining"),0)),{a.emit("Destroyed",unit)}),
        })},
    })
    if redirects then damage=R.redirect(damage,Damage,"unit",redirects) end
    return damage
end
