-- Check independently filled component variants and the same window
-- reconciliation used by Collection, with a ten-thousand-item source.
local F = require("forma")
return function()
    love = { graphics = require("tests.support.graphics.canvas")() }
    local ui = F.new()
    local Card = F.component { body = F.column { F.slot("body", F.meter { width = 21 }) } }
    local Wide = Card:extend { slots = { body = F.row { F.meter { width = 63 } } } }
    local pair = ui:mount(F.row { Card {}, Wide {} })
    assert(pair:child(1):part("body"):bounds().width == 21)
    assert(pair:child(2):part("body"):bounds().width == 63)
    assert(not pcall(function() Wide { slots = { typo = F.row {} } } end))
    local cols, w, x = F.grid.fit(850, { minimum = 200, maximum = 260, gap = 20 })
    assert(cols == 3 and w == 260 and x == 15)
    local flow = ui:mount(F.grid.adaptive { width=240, minimum=110, gap=10, row_gap=5,
        F.meter {width=90,height=5}, F.meter {width=100,height=18}, F.meter {width=65,height=6} })
    assert(flow:measurement().columns == 2 and flow:child(3):bounds().y == 23)
    flow:set("width",120)
    assert(flow:measurement().columns == 1 and flow:child(3):bounds().y == 33)
    local grid = ui:mount(F.grid.layout { width = 850, keyed = true, columns = cols, stride = w + 20,
        origin = x, pitch = 20 })
    local items, count = {}, 0
    for i = 1, 10000 do items[i] = tostring(i) end
    local function build()
        count = count + 1
        return F.meter { width = w, height = 10 }
    end
    local function show(y)
        local first, last = F.grid.range(#items, cols, 20, 100, y)
        return F.window(grid, items, first, last, tostring, build)
    end
    show(0)
    local keep, retire = grid:item("4"), grid:item("1")
    show(20)
    assert(count == 18 and keep == grid:item("4") and not retire:alive())
    assert(keep:bounds().x == x and keep:bounds().y == 0)
    ui:unmount()
end
