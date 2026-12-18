-- Keep Lua 5.3+ bit operators outside the LuaJIT parser. Both runtimes
-- calculate the same unsigned CRC from the same bytes.
return {
    bxor = function(a, b) return (a ~ b) & 0xffffffff end,
    rshift = function(a, n) return (a & 0xffffffff) >> n end,
    band = function(a, b) return a & b end,
}
