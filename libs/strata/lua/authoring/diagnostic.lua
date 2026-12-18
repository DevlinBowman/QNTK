-- Carry a declaration site through a failure without retaining a graph, callbacks
-- or game state. Nested builders keep the innermost failure and its caller sites.
local M={}
local diagnostic={__tostring=function(row) return row.message end}

local function location(app,parameter)
    local path=app.owner.."."..app.site
    if parameter then path=path.."."..parameter end
    return path.." ("..app.definition..")"
end

function M.attach(report,phase,app,parameter)
    if not app then return report end
    if report.application then
        local inner=report.application
        if inner.owner==app.owner and inner.site==app.site and inner.definition==app.definition then
            return report
        end
        report.callers=report.callers or {}
        report.callers[#report.callers+1]=app
        report.message=report.message.." via "..location(app)
        return report
    end
    report.application,report.phase=app,phase
    report.parameter=parameter or report.parameter
    report.cause=report.message
    report.message=location(app,parameter).." ["..phase.."] "..report.cause
    return report
end

function M.authoring(problem)
    if getmetatable(problem)==diagnostic then
        return setmetatable(require("lua.symbol").snapshot(problem),diagnostic)
    end
    return setmetatable({category="catalog",code="compile.authoring",stage="compile",
        outcome="rejected",message=tostring(problem)},diagnostic)
end

function M.reject(phase,app,problem,parameter)
    error(M.attach(M.authoring(problem),phase,app,parameter),0)
end

-- Keep both claims on an output separate from the enclosing builder chain.
function M.conflict(app,previous,problem)
    local report=M.authoring(problem.." already claimed by "..location(previous))
    report.conflict=previous
    error(M.attach(report,"bind",app),0)
end

-- Run one expansion step. Nil is distinct from a valid false result.
function M.run(phase,app,fn,...)
    if not app then return fn(...) end
    local ok,result=pcall(fn,...)
    if not ok then M.reject(phase,app,result) end
    return result
end

return M
