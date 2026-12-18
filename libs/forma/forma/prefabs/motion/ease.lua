-- Share ordinary unit-interval curves across motion and Forma tweens.
-- Authors can supply any equivalent pure Lua function.
local E = {}

function E.linear(t) return t end
function E.quadIn(t) return t*t end
function E.quadOut(t) return t*(2-t) end
function E.smooth(t) return t*t*(3-2*t) end
function E.power(exponent)
    assert(exponent>0,"expected positive exponent")
    return function(t) return t^exponent end
end
function E.reverse(curve)
    return function(t) return 1-curve(1-t) end
end

return E
