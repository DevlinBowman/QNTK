---@meta
-- Describe the tools returned after a game supplies a family's field validators.
---@class StrataConceptFamily
---@overload fun(name: string): fun(values: table): StrataConcept
---@field symbol StrataConcept
---@field check StrataValidator
---@field describe fun(self: StrataConceptFamily): table
---@field catalog fun(self: StrataConceptFamily, declarations: StrataConcept[]): StrataConceptIndex

---@class StrataConceptIndex
---@field code fun(item: StrataConcept): integer
---@field items fun(): StrataConcept[]

---A named family of concepts. Use `defineAll` to publish the entries into the owning catalog.
---@class StrataThingFamily: StrataConceptFamily
---@field defineAll fun(self: StrataThingFamily, data: table<string, table>, prepare?: function, less?: function): StrataThingFamily # Resolve dependencies and register the named entries together.
---@field variant fun(self: StrataThingFamily, configure: function) # Rebuild entries before the catalog is linked.
---@field items fun(self: StrataThingFamily): StrataConcept[] # Return declarations in code order.
---@field code fun(self: StrataThingFamily, item: StrataConcept): integer # Look up the code of a registered declaration.

---@class StrataActionFamily
---@overload fun(input: table): table
---@field symbol StrataSymbol
---@field check StrataValidator
---@field describe fun(self: StrataActionFamily): table
---@field define fun(self: StrataActionFamily, child: string): fun(fields: table): StrataActionFamily
---@field site fun(self: StrataActionFamily, role: string, index: integer): string

---@class StrataRuleSpec
---@field on StrataSymbol
---@field when StrataValue
---@field publish string
---@field fields table

---@class StrataOptions
---@field values fun(self: StrataOptions): integer[]
---@field contains fun(self: StrataOptions, value: integer): boolean
---@field test fun(self: StrataOptions, input: StrataValue): StrataValue
