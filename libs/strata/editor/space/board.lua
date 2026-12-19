---@meta
-- Keep the two Grid call forms distinct. Only a material board with occupants has a zone.
---@class StrataDimensions
---@field width integer # Positive number of columns.
---@field height integer # Positive number of rows.
---@field adjacency? 'orthogonal'|'diagonal' # Defaults to orthogonal.

---@class StrataGeometry: StrataFragment
---@field name string

---@class StrataBoardSpec: StrataDimensions
---@field name? string # Required with cell and member.
---@field cell? string # Concept name for an addressable cell.
---@field member? string # Concept name for a movable occupant.
---@field x? string # Column field name.
---@field y? string # Row field name.
---@field marker? string # Boolean field identifying cells.
---@field field? string # Boolean field identifying members.
---@field blocked? fun(subject: StrataExpression): StrataValue # Receives a member on occupied boards and a cell on fixed boards.

---A square grid with addressable cells, line patterns and optional occupancy.
---@class StrataBoard: StrataMatcher, StrataFragment
---@field x string # Column field name.
---@field y string # Row field name.
---@field marker string # Boolean cell field name.
---@field orthogonal StrataLinePattern # Clear horizontal and vertical lines.
---@field diagonal StrataLinePattern # Clear rising and falling diagonals.
---@field cell fun(self: StrataBoard, column: integer, row: integer, values?: table): table # Construct one cell with its coordinate and diagonal fields.
---@field populate fun(self: StrataBoard, entities: table, initial?: fun(x: integer, y: integer, id: integer): table?) # Append all cells in row order.
---@field search fun(self: StrataBoard, book: StrataFragment, operation: StrataName, spec?: {selector?: StrataExpression, orientation?: StrataExpression, query?: StrataName, items?: table, when?: StrataExpression}): (fun(session: table, source: integer, code?: integer, sign?: integer): integer[])|StrataDefinition # Supply query to compile a source query instead of returning a host search.
---@field candidateCells fun(self: StrataBoard, session: table, source: integer, patterns: StrataSymbol[], orientation?: integer): integer[] # Narrow the search by geometry before checking legality.

---@class StrataLookup
---@field zone? StrataGridZone
---@field result? StrataConcept # Use zone.cell for cells or zone.member for occupants.
---@field where? fun(item: StrataExpression): StrataValue
---@field x? StrataName # Coordinate field when no zone is supplied.
---@field y? StrataName

---@class StrataOccupiedBoard: StrataBoard
---@field zone StrataGridZone # Connect the board to its cell concept, occupants and queries.
