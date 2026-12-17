-- Detach the trusted evidence from native scratch storage before any later API call.
local ffi=require("ffi")
local M={}
function M.read(d)
    if d.code[0]==0 then return end
    local row={}
    for _,key in ipairs({"category","code","stage","outcome","policy","input","operation",
                          "constraint","current","proposed","message","parameter"}) do
        if d[key][0]~=0 then row[key]=ffi.string(d[key]) end
    end
    for _,key in ipairs({"attempt","revision","request","actor","subject","owner",
                         "proposed_owner","chooser","minimum","eligible","batch","instruction","work","requested","effective"}) do
        row[key]=tonumber(d[key])
    end
    return row
end

local out=ffi.new("st_diagnostic[1]")
function M.latest(lib,offset)
    if lib.st_diagnostic_at(offset or 0,out)==1 then return M.read(out[0]) end
end

function M.capture(session)
    local report=M.latest(session.lib,0)
    if not report then
        session.reports=nil
        return
    end
    local reports={}
    repeat
        reports[#reports+1]=report
        report=M.latest(session.lib,#reports)
    until not report
    session.reports=reports
end
return M
