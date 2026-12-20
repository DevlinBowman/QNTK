---@meta
-- Group declarations that contribute storage, predicates and queries to a rulebook.
---@class StrataDefinitions
---@field participants fun(self: StrataDefinitions, name: string, spec: StrataParticipantSpec): StrataParticipant, StrataRoster # Return the seat predicate and ordered roster query, in that order.
---@field concept fun(self: StrataDefinitions, name: string, spec: StrataConceptSpec): StrataConcept # Define a membership predicate.
---@field thing fun(self: StrataDefinitions, name: string, checks?: table): StrataConcept # Declare a type whose live instances can be found by Filter.
---@field relation fun(self: StrataDefinitions, name: string, spec: StrataRelationSpec): StrataRelation # Relate subjects through a reference field or a predicate.
---@field zone fun(self: StrataDefinitions, name: string, spec: StrataZoneSpec): StrataZone # Declare an owned collection and its membership operations.
---@field gridZone fun(self: StrataDefinitions, name: string, spec: StrataGridZoneSpec): StrataGridZone # Declare addressable cells and occupants before choosing dimensions.
---@field query fun(self: StrataDefinitions, name: string, params: string, result: string, value: StrataValue, options?: {public?: boolean}): StrataQuery # Register a named read and return its callable handle.
---@field viewerList fun(self: StrataDefinitions, name: string, zone: StrataZone): StrataQuery # List members owned by the acting player.
---@field library fun(self: StrataDefinitions): StrataFragment # Compose this group's declarations for installation.
---@field declare fun(self: StrataDefinitions, graph: StrataCatalog|table) # Register the handles and index the predicates in a catalog.
local group = {}

---Declare typed entity state and its initial value.
---@overload fun(self: StrataDefinitions, name: string, kind: 'ref', initial: integer, options?: StrataFieldOptions): StrataRefField
---@overload fun(self: StrataDefinitions, name: string, kind: 'int', initial: integer, options?: StrataFieldOptions): StrataIntField
---@overload fun(self: StrataDefinitions, name: string, kind: 'bool', initial: boolean, options?: StrataFieldOptions): StrataBoolField
---@param name string
---@param kind StrataFieldType
---@param initial boolean|integer
---@param options? StrataFieldOptions
---@return StrataField
function group:field(name, kind, initial, options) end

---@class StrataFieldOptions
---@field visibility? string
---@field claim? string
---@field requires? string

---@class StrataConceptSpec
---@field where? fun(subject: StrataExpression): StrataValue # Required unless a requirement or exclusion supplies the test.
---@field extends? StrataConcept
---@field requires? StrataConcept|StrataRelation # Require membership or a relationship from the acting player.
---@field excludes? StrataConcept|StrataRelation # Reject membership or a relationship from the acting player.
---@field inputs? StrataSymbol[]

---@class StrataRelationSpec
---@field from StrataConcept
---@field to StrataConcept
---@field field? StrataField # Supply either a reference field or a predicate.
---@field where? function

---@class StrataZoneSpec
---@field owner StrataConcept
---@field accepts StrataConcept
---@field capacity? integer
---@field exclusive? string
---@field visibility? string

---@class StrataZone: StrataSymbol
---@field owner StrataConcept
---@field accepts StrataConcept
---@field members StrataQuery
---@field owners StrataQuery
---@field assigned StrataQuery
---@field contains StrataQuery
---@field add StrataSymbol
---@field remove StrataSymbol
