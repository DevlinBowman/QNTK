---@meta
-- Expose the game declarations that can supply a list or narrow its members.
---@class StrataChoicesCalls
---@field Filter fun(source: StrataPopulation, ...: StrataRestriction): StrataExpression # Find live instances for the acting player. Filter(Enemy, Structure) keeps enemies that are structures.
---@field SelectionFilter fun(name: string, from: StrataConcept|StrataRelation|StrataQuery|StrataZone|StrataEntitySelection|table, filters?: table): StrataEntitySelection # Name an ordered selection for reuse in rules and choices.
---@field Any fun(source: StrataPopulation|StrataExpression, ...: StrataRestriction): StrataExpression # Is there at least one match?
---@field None fun(source: StrataPopulation|StrataExpression, ...: StrataRestriction): StrataExpression # Are there no matches?
---@field All fun(source: StrataPopulation, condition: StrataRestriction): StrataExpression # Does every member qualify? True for an empty population.
---@field Count fun(source: StrataPopulation|StrataExpression, ...: StrataRestriction): StrataExpression # Count matching subjects.
---@field Without fun(test: StrataRestriction): StrataFilterCondition # Exclude members satisfying the given condition.
local calls = {}

---Ask whether a current member performed the event. Omit the population to build a reusable condition.
---@overload fun(event: StrataFactSymbol, period?: StrataHistoryPeriod): StrataFilterCondition
---@param source StrataPopulation
---@param event StrataFactSymbol
---@param period? StrataHistoryPeriod
---@return StrataExpression
function calls.Did(source, event, period) end
