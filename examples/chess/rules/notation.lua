-- Use N for knight in move labels and position imports.
local notation = {}

function notation.letter(name)
    return name=="Knight" and "N" or name:sub(1,1):upper()
end

return notation
