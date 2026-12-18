-- Incrementally check storage damage with CRC-32/ISO-HDLC. This checksum
-- detects accidental corruption and provides no authentication.
local bit = jit and require("bit") or require("memoria.format.native_bits")
local xor, shift, band = bit.bxor, bit.rshift, bit.band
local lookup = {}
for i = 0, 255 do
    local value = i
    for _ = 1, 8 do
        local mask = band(value, 1) == 1 and 0xedb88320 or 0
        value = xor(shift(value, 1), mask)
    end
    lookup[i] = value
end

return function()
    local value = 0xffffffff
    return function(bytes)
        if not bytes then return ("%08x"):format(xor(value, 0xffffffff) % 4294967296) end
        for i = 1, #bytes do
            local index = band(xor(value, bytes:byte(i)), 255)
            value = xor(shift(value, 8), lookup[index])
        end
    end
end
