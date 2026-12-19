---@meta
-- Describe reusable offsets, line tests and movement expressions relative to a pair of subjects.
---@class StrataOffsetPattern: StrataSymbol
---@field offsets integer[][] # Distinct signed coordinate pairs.

---@class StrataLinePattern: StrataSymbol
---@field axes string[][] # Each pair names the shared axis and the coordinate along it.

---@class StrataPatterns
---@field add fun(self: StrataPatterns, key: integer, points: integer[][]): integer
---@field known fun(self: StrataPatterns, key: StrataValue): StrataExpression
---@field project fun(self: StrataPatterns, name: string, spec: table): StrataFragment
---@field library fun(self: StrataPatterns): StrataFragment

---@class StrataMatchSpec
---@field width integer
---@field height integer
---@field source StrataValue
---@field target StrataValue
---@field x StrataName
---@field y StrataName
---@field blocked? function
---@field definitions? StrataDefinitions

---@class StrataPatternSelection
---@field items table[] # Declarations in selector order.
---@field selector StrataValue # Code identifying the active item.
---@field field string # Property containing that item's patterns.
---@field halfTurn? function # Orient each displacement for the item.

---@class StrataMatcher
---@field width integer
---@field height integer
---@field source StrataValue
---@field target StrataValue
---@field dx StrataExpression # Target column minus source column.
---@field dy StrataExpression # Target row minus source row.
---@field patterns StrataValidator # Validate a pattern or sequence against this grid.
---@field lines fun(self: StrataMatcher, name: string, axes: string[][]): StrataLinePattern
---@field offset fun(self: StrataMatcher, pair: integer[]|StrataOffsetPattern, orient?: function): StrataExpression
---@field between fun(self: StrataMatcher, pair: integer[]): function # Iterate lattice points strictly inside a displacement.
---@field match fun(self: StrataMatcher, spec: StrataPatternSelection): StrataValue # Test the selected item's patterns against source and target.

---@class StrataGridAction: StrataFragment
---@field invoke StrataInvoker
---@field allowed StrataInvoker

---@class StrataMove: StrataGridAction
---@field to fun(subject: StrataValue, target: StrataValue): StrataExpression
---@field destinations fun(subject: StrataValue, candidates?: StrataValue): StrataExpression

---@class StrataAdvanceOptions
---@field orient? fun(amount: integer): StrataValue
---@field jump? boolean # Skip intervening cells while still checking the destination.
