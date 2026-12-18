# Scoped prefab packages

[Authoring](authoring.md) · [Interaction](interaction.md) · [Assets](assets.md) · [Quali evidence](../audit/conveniences.md)

## Implemented boundary

See the [runnable example](../../README.md#share-a-family-across-screens)
and [scope tests](../../tests/features/authoring/package_scopes.lua). `F.package` owns typed defaults
and ordinary named exports. `initial` can supply a value for a descriptor
such as `F.color`. A reference is valid anywhere a compatible property
input is valid. Unscoped mounts use the package defaults. An explicit
`F.scope { packages = { ... } }` restricts references to its imports.
`F.new { name = ..., scope = ... }` applies the scope to the tree and later
keyed insertions.

`scope:extend(patch)` creates a branch. `scope:update(patch)` validates
the patch, stages affected layout work and publishes it across mounted
trees. It returns the number of changed source cells. A local override,
even if equal, pins that field until `scope:inherit(package.values.field)`.
A fixed declaration input replaces its reference. A mounted instance
write pins its own value. Updates are immediate. They do not start
transitions. The application owns structural changes through keyed lists.

`scope:impact(reference)` returns the connected UI names, paths, values,
consumer counts and sources (`linked`, `override`, `instance`). Fixed
declarations no longer contain a connection to audit. Retiring a visit
releases its subscription. Named parts still support `:explain(field)`.

## Further design

The examples below explore additional features. Slot syntax, arithmetic
on references, per-subtree scope changes, structural hot replacement and
coverage of disconnected roles remain proposals. The earlier experiment (`audit/quali/menus.lua`)
illustrates the composition problem.

## Keep the common case small

A named prefab can already be an ordinary Lua module returning a definition.
An application can call it, extend it, promote a declaration or replace a
compatible part. A library should start with those operations.

```lua
local HStack, VStack = F.row, F.column
local Toolbar = HStack:extend { gap = 8, padding = 4 }
local Sidebar = VStack:extend { gap = 10 }

return Sidebar {
    Toolbar { back, title, help },
    options,
    confirm,
}
```

Keep one implementation per layout behavior. If the public library adds
`F.hstack` and `F.vstack`, expose the identical row and column definitions.
Build alignment, equal sizing, flexible spacers and wrapping against public
measurement and placement. Exercise each in a horizontal toolbar and a
vertical menu. Let a caller supply a different layout without losing the
menu's item identities, preview relationships or activation.

## A package for an application's vocabulary

Use a package when definitions need to share a convention across separately
authored modules. It owns named exports and typed defaults. The package
handle identifies it. Its name is for import diagnostics and inspection.
Two unrelated authors can both export a Button.

```lua
-- ui/menus.lua
local Menu = F.package {
    name = "game.menus",
    defaults = {
        row_height = F.number { default = 52, min = 1 },
        extra_height = 0,
        gap = F.number { default = 10, min = 0 },
        ink = palette.text,
        feedback = menuFeedback,
    },
}
local M = Menu.values
local MenuButton = Button:extend {
    height = M.row_height + M.extra_height,
    style = F.style { color = M.ink },
    behaviors = F.append { M.feedback },
}
local MenuList = F.component {
    body = F.column {
        gap = M.gap,
        F.slot("items", { many = true }),
    },
}
return Menu:export { Button = MenuButton, List = MenuList }
```

`M.row_height` records a dependency. Resolving it while importing the module
would freeze the first scope's value into every subsequent use. The exported
definitions remain usable through ordinary Forma operations. An author can
add a named `DangerButton` with a color override and inherit future size,
feedback and layout changes. A slot accepts compatible caller content.
An empty optional slot consumes no gap. For a data-driven menu the package
can also export a collection preset that maps keyed records to Menu.Button.

```lua
local Menu = require("ui.menus")
local game = F.scope { packages = { Menu } }
local settings = game:extend { [Menu] = { ink = palette.accent } }
local rice = game:extend { [Menu] = { row_height = 36, gap = 4 } }

local function navigation(scope, items)
    local ui = F.new { scope = scope }
    local rows = {}
    for i, item in ipairs(items) do
        rows[i] = F.key(item.id, Menu.Button {
            text = item.label, on_activate = item.intent,
        })
    end
    return ui, ui:mount(Menu.List { items = rows })
end

local homeUI, homeList = navigation(game, homeItems)
local settingsUI, settingsList = navigation(settings, settingsItems)
local desktopUI, desktopList = navigation(rice, homeItems)
game:update { [Menu] = { extra_height = 2 } }
```

The application maps its canonical records to the three inputs at the
boundary. No feature imports a sibling screen. A root scope can cover two
views, a whole application, or one preview in a design tool. A subtree may
introduce a narrower scope. Nothing mutates a process-wide component table.

## Define what a global edit means

| Edit from a fresh baseline | Main | Settings with color change | Rice | Button with explicit height 52 |
| --- | ---: | ---: | ---: | ---: |
| Original preferred height | 52 | 52 | 36 | 52 |
| Change the default row height to 54 | 54 | 54 | 36 | 52 |
| Add two to the family adjustment instead | 54 | 54 | 38 | 52 |
| Set the root gap to 12 | 12 gap | 12 gap | 4 gap | Parent decides spacing |

The adjustment is an example of an author-defined relationship. It is
useful when two densities deliberately choose different bases. Ordinary
families can share one height. A local color change must never pin the
other fields by copying a resolved style. Setting a value equal to its
parent deliberately pins it. Clearing the override restores the live link.

Resolve a package field from the closest explicit designation along one
scope ancestry, ending at its declared default. Only fields actually named
participate. Resolve those references inside the existing
[definition, style and instance order](authoring.md#compose-style-and-behavior-independently).
An explicit fixed height replaces the whole expression. An inherited
preference still goes through the layout's constraints. A clamped row can
remain linked even while the displayed height stays constant.

- Preserve the caller's bindings in slotted content. A package's own defaults
  use the surrounding presentation scope. Forward a caller's scope explicitly
  when moving its content to an overlay. Focus, input isolation and asset
  lifetimes have separate owners. Reparenting paint changes none by itself.
- Publish named parts, slots, required behaviors, emitted intents, asset roles
  and accepted properties. A compatible replacement keeps the contracts it
  inherits. Imports are explicit. Reject duplicate exports, ambiguous role
  assignments, unresolved references and dependency cycles with both paths.
- Treat an exported component that uses another exported definition as a
  link to its identity. A compatible package revision can replace that
  definition. Reconcile retained children by key and compatible contract.
  If replacement would invalidate a capture or remove a required part,
  report it before committing. An intentional detached copy must say so.

## Publication and inspection

Make edits explicit at a scope boundary. Record which fields each use
depends on when resolving a declaration. Stage changes only for affected
uses, validate contracts and constrained geometry, then publish a coherent
revision. On failure keep the previous values, geometry, hits and resources.
Avoid scanning the tree each frame. A color change should affect only its
paint readers. A height change may reflow siblings and refresh contextual
adjacency. Equal effective results should do no paint or layout work.
Retire subscriptions with visits. A closed view resolves the latest revision
when it next opens. Reserve structural hot replacement for a separate proof.

A proposed `game:impact(Menu.values.row_height)` should list connected uses,
including overrides and constraints. Include source module, export, scope
path, visit key, requested and effective values, reason and invalidated work.
Use the same dependency records for `visit:explain("height")`. For example,

| Use | Source and outcome |
| --- | --- |
| Main / Play | game.menus row height 54 inherited, arranged 54 |
| Settings / Audio | same source, arranged 27 because of the available row budget |
| Rice / Play | local density sets row height 36 |
| Custom / Special | instance fixes height 52, shared expression disconnected |

A dependency index alone cannot find a screen that never joined the family.
Record expected roles at the screen boundary. A coverage check compares
published navigation rows against the designated package export or an
explicitly documented exception. Reuse the screen's existing semantic
identities. Include unmounted screens through a fixture that builds each
registered view. Report missing role coverage separately from overrides.

## First proof before generalizing

Exercise a locally named List and a standard list with different contents,
color, density, swapped icons and optional trailing controls. Change height
after mounting both screens. Verify focus, active press, selected key,
adjacent preview, hit geometry, bake counts, late mounts and retirement.
Try removing an override, making a same-valued pin, failing a whole update
and applying it to a second independent application. Require zero unrelated
measurements and no idle scope work. Then consider structural replacement.
