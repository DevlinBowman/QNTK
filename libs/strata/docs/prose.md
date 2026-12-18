# Author abilities from prose

[Handbook](handbook/README.md) · [API map](handbook/map.md) · [Inspect public requirements](semantics.md)

The reader turns a sentence into an ordinary ability declaration at setup. The normal rulebook admits that declaration. A match runs the same way whether a person or the reader wrote it. No prose, trained model or lookup against released cards participates in resolution.

## Try it

From the Strata root after [building the library](../README.md#run-it), use the library path for your platform. On macOS these examples use the default build directory.

Supply a trusted game with `--game`. List its forms before trying a sentence. Add `--emit` to print an admitted declaration as Lua source.

```sh
luajit tools/prose.lua build/libstrata.dylib --game ../../examples/strata/inventory.lua --forms
luajit tools/prose.lua build/libstrata.dylib --game ../../examples/strata/inventory.lua --describe Pack.move
```

## What the game already knows

[Strata's public catalog](../lua/standard/content.lua) supplies the operation, parameters, declaration order and result. [The reader](../lua/prose.lua) derives a labeled form for each exported procedure. Queries and private helpers are excluded. A game can restrict the set further. For example, the inventory example supplies enough information to move inventory.

```sh
luajit tools/prose.lua build/libstrata.dylib --game ../../examples/strata/inventory.lua --params "hero:ref item:ref" "Pack.move owner hero member item x 2 y 3"
```

Use only trusted Lua files for `--game`. The sentences and alias maps are data. Formal arguments give names to references. For other slot types supply matching arguments, aliases or grammar rules. The default reader recognizes integer literals. It makes no guesses about missing references.

Here is how a game adds a friendlier form with a different word order.

```lua
local P=require("lua.prose")
local params="hero:ref item:ref"
local names,env=P.parameters(params)
local reader=P.new(dofile("../../examples/strata/inventory.lua"),{
    aliases=names,
    extra={ref={hero={"my pack"}}},
    actions={["Pack.move"]={forms={"move {member} in {owner} to {x}, {y}"}}},
})
local sentence=assert(reader:phrase("Pack.move",{owner="hero",member="item",x=2,y=3}))
local ability=assert(reader:ability("Relocate",params,"Move item in my pack to 2, 3.",env))
```

The game still checks who owns the inventory. [The integration test](../tests/features/authoring/content/prose.lua) installs the expansion, tries both players and checks the new position and replay. Changing a procedure's signature invalidates a custom form if it now omits a required slot or mentions a removed one.

## What an alias means

An alias names a meaning that is already available in a role. In the example above, “my pack” refers to the `hero` argument. The game still checks authority and ownership. Adding a spelling does not grant permission to move an item.

Use `--map FILE` to supply one role, symbol and phrase per line. Use `--aliases` to inspect the available bindings. The [catalog guide](semantics.md) covers occurrence fields and results that a game can expose to its own vocabulary.
