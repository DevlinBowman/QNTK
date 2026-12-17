-- Supply a fixed five-row projection independently of Forma. Use row heights
-- and linear interpolation to predict cell hits without polygon hit testing.
local layout = { rows = 5, columns = 6, width = 240, height = 120, left = 12, top = 24, spots = {} }
local depth = { 0, 28.56, 61.44, 98.64, 140.16, 186 }
local function line(i)
    local y = depth[i] / 1.55
    local width = 180 + y / 2
    return y, (240 - width) / 2, width / 6
end

local function midpoint(a, b, c, d)
    return { x = (a + c) / 2, y = (b + d) / 2 }
end

local function cell(row, col)
    local y, l, w = line(row)
    local z, m, v = line(row + 1)
    local a, b = 12 + l + (col - 1) * w, 12 + m + (col - 1) * v
    y, z = y + 24, z + 24
    return { x = row, y = col, polygon = { a,y, a+w,y, b+v,z, b,z },
        center_x = (a + b + (v + w) / 2) / 2, center_y = (y + z) / 2,
        anchors = { up = midpoint(a,y,a+w,y), down = midpoint(b,z,b+v,z),
            left = midpoint(a,y,b,z), right = midpoint(a+w,y,b+v,z) } }
end

for row = 1, 5 do
    for col = 1, 6 do table.insert(layout.spots, cell(row, col)) end
end

function layout.pick(x, y)
    if y < 0 or y >= 120 then return end
    local width = 180 + y / 2
    local col = math.floor((x - 120) * 6 / width + 3) + 1
    if col < 1 or col > 6 then return end
    for row = 1, 5 do
        if y < line(row + 1) then return layout.spots[(row - 1) * 6 + col] end
    end
end

return layout
