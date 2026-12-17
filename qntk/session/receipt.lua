-- Join an accepted Porta revision to the submitting participant's public
-- history. A receipt never needs access to the session or the next seat's data.
local Data = require("porta.data")
local Receipt = {}

function Receipt.fields(surface)
    local keys,seen = {},{}
    for _,field in ipairs(surface.fields or {}) do
        local key = field.key
        if key then
            assert(not (seen[key] and (seen[key].receipts or field.receipts)),
                "duplicate receipt history field "..tostring(key))
            seen[key] = field
            if field.receipts then keys[#keys+1] = key end
        end
    end
    return keys
end

local function visible(rows,revision)
    local results = {}
    for _,row in ipairs(rows) do
        if row.evidence and row.evidence.revision==revision then
            results[#results+1] = Data.copy(row)
        end
    end
    return results
end

function Receipt.collect(binding,page,accepted)
    assert(page.revision==accepted.revision,"unexpected receipt revision")
    if #binding.receiptFields==0 then return accepted end
    local state = page
    if binding.page.player~=page.player then
        state = assert(binding.page.player:decision()).state
        assert(state.revision==accepted.revision,"stale participant view")
    end
    local receipt = Data.copy(accepted)
    receipt.evidence = {}
    for _,key in ipairs(binding.receiptFields) do
        local rows = state.view[key]
        if rows then receipt.evidence[key] = visible(rows,receipt.revision) end
    end
    return receipt
end

return Receipt
