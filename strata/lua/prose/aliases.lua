-- Index phrases within a requested role. Canonical spellings come first and
-- collisions remain visible rather than silently overwriting a different meaning.
local Grammar=require("lua.prose.grammar")
local M={}
local key=Grammar.literalKey
local function insert(rows,seen,kind,name,text)
    assert(type(text)=="string" and not text:find("[{}]"),"expected literal alias")
    local id=kind.."\0"..name.."\0"..key(text)
    if seen[id] then return end
    seen[id]=true
    rows[#rows+1]={kind=kind,name=name,phrase=text}
end

function M.install(grammar,aliases,extras)
    local rows,seen={},{}
    for index,mapping in ipairs({aliases or {},extras or {}}) do
        for kind,entries in pairs(mapping) do
            for name,forms in pairs(entries) do
                if index==2 then
                    assert(aliases and aliases[kind] and aliases[kind][name],"unknown alias destination "..kind.."."..name)
                end
                for _,text in ipairs(forms) do
                    local n=#rows
                    insert(rows,seen,kind,name,text)
                    if #rows>n then Grammar.add(grammar,kind,name,text) end
                end
            end
        end
    end
    table.sort(rows,function(a,b)
        if a.kind~=b.kind then return a.kind<b.kind end
        if a.name~=b.name then return a.name<b.name end
        return a.phrase<b.phrase
    end)
    return function(text,kind)
        local hits={}
        for _,row in ipairs(rows) do
            if (not text or key(row.phrase)==key(text)) and (not kind or row.kind==kind) then
                hits[#hits+1]={kind=row.kind,name=row.name,phrase=row.phrase}
            end
        end
        return hits
    end
end
return M
