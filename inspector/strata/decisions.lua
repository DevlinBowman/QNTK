-- Read eligibility from the participant page, including interrupts offered
-- alongside answers. A preview is requested only for the selected row.
local Rows = require("inspector.inspection.rows")
local function describe(ui,items)
    local result = {}
    for i,row in ipairs(items or {}) do
        result[i]={name=row.name,data=row.data,value=row.value,decline=row.decline,
            issued=ui:accepts(row),preview=ui:canPreview(row),more=row.more,outcome=row.outcome}
    end
    return result
end

return function(ui,path,offset,start,expanded)
    local routes = expanded or ui.routes
    local data = {seat=ui.seat,revision=ui.revision,result=ui.result,view=ui.view,request=ui.request,
        routes=describe(ui,routes),answers=describe(ui,ui.answers),range=ui.range,
        groups=ui.groups,blocked=ui.blocked}
    local kind,index = path[start],path[start+1]
    if (kind=="routes" or kind=="answers") and index then
        local detail = data[kind][index]
        if detail and detail.preview then
            local view,why = ui:preview((kind == "routes" and routes or ui.answers)[index])
            detail.projection = view or why
        end
    end
    return Rows.tree("Eligibility / Player "..ui.seat,data,path,offset,start)
end
