---@meta
-- Describe the two windows available from a named pair of boundary events.
---@class StrataPeriod
---@field this StrataHistoryPeriod # Active only between the opening and closing events.
---@field previous StrataHistoryPeriod # Most recently completed interval.

---@class StrataHistoryPeriod
---@field first? StrataName
---@field last? StrataName
---@field closing? StrataName
