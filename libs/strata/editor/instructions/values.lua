---@meta
-- Describe the authored instruction tree before admission and lowering.
---@alias StrataValue StrataExpression|integer|boolean

---An instruction evaluated by Strata during play. Use it as an operand or as a step in a program.
---@class StrataExpression
---@field op string # Instruction name.
---@field name? StrataName
---@field inputs? StrataValue[]
---@field steps? StrataExpression[]
---@field member? StrataName
---@field value? integer

---@alias StrataBinary fun(left: StrataValue, right: StrataValue): StrataExpression
