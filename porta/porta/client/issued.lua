-- Tie each displayed choice to the page that issued it. Submissions and
-- previews must still describe the original row, including child choices.
local Data = require("porta.data")
local Issued = {}
Issued.__index = Issued

function Issued.new()
    return setmetatable({rows=setmetatable({}, {__mode="k"})}, Issued)
end

function Issued:remember(rows, publication)
    for _, row in ipairs(rows or {}) do
        self.rows[row] = {page=publication, original=Data.copy(row)}
    end
end

function Issued:lookup(row)
    local record = self.rows[row]
    if not record then return end
    if Data.same(record.original, row) then return record.page end
    return nil, "changed choice"
end

return Issued
