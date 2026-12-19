---@meta
-- Separate the participant predicate from the ordered roster and its succession queries.
---@class StrataParticipantSpec
---@field seats integer[] # Distinct positive entity IDs in turn order.
---@field list? string # Override the roster query name.
---@field eligible? fun(subject: StrataExpression): StrataValue # Restrict who may act.

---Call with a subject to test membership in the declared seats, independent of current eligibility.
---@class StrataParticipant: StrataConcept
---@overload fun(subject: StrataValue): StrataExpression
---@field seats integer[]

---Call without arguments for all seats in order. Use `next(holder)` for the next eligible participant.
---@class StrataRoster: StrataQuery
---@overload fun(): StrataExpression
---@field eligible StrataQuery # List participants currently able to act.
---@field canAct StrataQuery # Check a subject's membership and eligibility.
---@field from StrataQuery # Rotate seat order to start with the holder.
---@field next StrataQuery # Find the next eligible seat after the holder.
