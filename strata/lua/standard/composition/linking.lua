-- A generated query can depend on definitions supplied by later fragments.
-- Specialize a fresh row per composition, including when a book is reused.
local linkers=setmetatable({},{__mode="k"})
local M={}

function M.linked(row,link)
    linkers[row]=link
    return row
end

function M.resolve(book)
    local byName
    for index,row in ipairs(book.definitions) do
        local link=linkers[row]
        if link then
            if not byName then
                byName={}
                for _,def in ipairs(book.definitions) do byName[def.name]=def end
            end
            book.definitions[index]=M.linked(link(byName,book.records),link)
        end
    end
end

return M
