-- Retain admitted instruction streams only during a verification pass. Findings
-- belong to developer tools and never change admission, gameplay or the journal.
local paths=require("lua.analysis.paths")
local queries=require("lua.analysis.queries")
local requirements=require("lua.analysis.requirements")
local M={}

function M.new(book)
    local programs={}
    local function keep(target,name,tokens)
        local entries=programs[target] or {}
        entries[#entries+1]={name=name,tokens=tokens}
        programs[target]=entries
    end
    local function inspect(lib,handle)
        local warnings={}
        local function warn(row)
            row.category,row.stage,row.severity="logic","analysis","warning"
            warnings[#warnings+1]=row
        end
        queries(book,programs,warn)
        requirements(book,programs,warn)
        paths(lib,handle,book,warn)
        return warnings
    end
    return {keep=keep,inspect=inspect}
end
return M
