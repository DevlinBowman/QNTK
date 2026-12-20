---@meta
-- Keep nominal handles distinct from the expression trees produced by invoking them.
---@alias StrataFieldType 'int'|'bool'|'ref'|'optional_ref'|'id'|'event'|'list'
---@alias StrataName string|StrataSymbol
---@alias StrataValidator fun(value: any, path: string): any

---An immutable declaration. Use its qualified ID to inspect the compiled contract.
---@class StrataSymbol
---@field id string # Qualified identity, formed from the kind and name.
---@field name string # Name assigned by the game.
---@field kind string # Declaration category.
---@field [string] any # Additional properties belong to the game's contract.

---@class StrataExecutableSpec
---@field build function # Build the program or fragment during setup.
---@field call? function # Adapt author arguments before building an invocation.

---@class StrataExecutable: StrataSymbol
---@field build function

---A concept identifies a category. When backed by a predicate, call it with a subject to test membership.
---@class StrataConcept: StrataSymbol
---@overload fun(subject: StrataValue, ...: StrataValue): StrataExpression
---@field extends? StrataConcept
---@field requires? StrataConcept|StrataRelation
---@field excludes? StrataConcept|StrataRelation
---@field inputs? StrataSymbol[]

---The subject identifies the participant used by Did.
---@class StrataFactSymbol: StrataSymbol
---@field subject? string
---@field identity? 'id'|'ref'

---Call with the declared inputs to build a read in a rule or projection.
---@class StrataQuery: StrataSymbol
---@overload fun(...: StrataValue): StrataExpression
---@field params? string # Native parameter signature when declared.
---@field returns? string # Native result type when declared.
---@field result? StrataSymbol # Concept returned by a typed lookup.
---@field inputs? StrataSymbol[]

---Call with the origin and subject to test their relationship.
---@class StrataRelation: StrataSymbol
---@overload fun(origin: StrataValue, subject: StrataValue): StrataExpression
---@field from StrataConcept
---@field to StrataConcept
---@field field? StrataField
---@field members? StrataQuery # Reverse lookup for a relation backed by a reference field.

---A state field. Read with `Author.get(subject, field)` and write with `Author.set(subject, field, value)`.
---@class StrataField: StrataSymbol
---@field type StrataFieldType # Storage type chosen at declaration.
---@field initial integer|boolean # Default for an entity without an explicit value.
---@field visibility? string # Projection policy for this field.
---@field claim? string
---@field requires? string

---An entity reference. Pass this field to Author.get to read the referenced entity.
---@class StrataRefField: StrataField
---@field type 'ref'
---@field initial integer

---A signed integer. Read its value with `Author.get(subject, field)`.
---@class StrataIntField: StrataField
---@field type 'int'
---@field initial integer

---A boolean flag. Read its truth value with `Author.get(subject, field)`.
---@class StrataBoolField: StrataField
---@field type 'bool'
---@field initial boolean

---The identity of an action. Supply it to a command or procedure that implements the action.
---@class StrataActionSymbol: StrataSymbol
---@field kind 'Action'

---A named operation. Pass it to a procedure to preserve ownership of its implementation.
---@class StrataOperationSymbol: StrataSymbol
---@field kind 'Operation'

---A game rule and its declared properties. Inspect its references by qualified ID.
---@class StrataRuleSymbol: StrataSymbol
---@field kind 'Rule'
