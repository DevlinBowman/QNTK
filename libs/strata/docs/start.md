# Run your first command

[Documentation](README.md) · [Core concepts](concepts.md) · [Native C walkthrough](native.md)

A **command** is a request to do something in a match, such as move a piece or spend a resource. You define which commands your game accepts and what each one does. Your application submits a command on a player’s behalf, and Strata checks it against the rules of the match.

This walkthrough uses a command called `SetAmount`. It asks the acting player for a number from 1 to 3 and records the answer. The name, range and field are choices made for this example. You can replace them with your own rules.

## Build and run

Start in the directory containing Strata's `CMakeLists.txt`, `include/` and `lua/`. Use CMake 3.16 or later, a C compiler and a C++17 compiler. The Lua examples also require LuaJIT.

```sh
cmake -S . -B build -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
```

The library can run without LuaJIT. With LuaJIT installed, CTest also runs the Lua tests. For generators with per-configuration build folders, select the same configuration at both steps, for example `cmake --build build --config Release` and `ctest --test-dir build -C Release`. See [build help](troubleshooting.md#build-and-loading) for older CTest versions.

## Declare a command

Save the next three Lua blocks together as `first.lua` in the Strata directory.

```lua
-- Demonstrate a numeric request and a change that commits only after a valid answer.
local Session = require("lua.strata")
local a = require("lua.author")
local D = require("lua.standard.definition")

local game = {
    entities = {{id=1}},
    fields = {{"amount", "int", 0}},
    definitions = {
        D.command("SetAmount", "", {
            a.let("value", a.prompt("amount", a.actor(), 1, 3)),
            a.set(a.actor(), "amount", a.var("value")),
        }),
    },
}
local s = Session.open(arg[1], game)
```

The table describes a rulebook. Opening a **session** compiles it and creates a match. The functions in `lua.author` describe instructions for the engine to evaluate during play. Constructing the table does not ask anyone for input.

| Strata provides | This example chooses |
| --- | --- |
| Entities identified by positive numbers | One entity with ID 1 represents a player. |
| Typed fields with initial values | An integer called `amount` starts at zero. |
| Commands with named parameters | `SetAmount` takes no parameters. The host supplies the actor separately. |
| A prompt that suspends execution | The acting player chooses a number in the inclusive range 1 to 3. |

If the player already knows the amount when they act, you can instead declare a parameter such as `amount:int` and check it in the command. Use a prompt when the decision belongs later in the operation.

## Submit an input

```lua
local revision = s:revision()
local result, reason = s:submit(1, "SetAmount", {}, revision)
assert(result ~= nil, reason)
local request = assert(s:pending(1))
assert(request.min == 1 and request.max == 3)
assert(s:get(1, "amount") == 0)
local saved = s:save()
```

Strata accepts the input, advances the revision and stops at the prompt. The write after the prompt has not run yet. The host can display the request or save the session while waiting. A request is visible only to its chooser.

## Resume the choice

```lua
s = s:restore(saved)
request = assert(s:pending(1))
assert(s:answer(1, request, 4) == nil)
assert(s:diagnostic().code == "input.not_offered")
assert(s:save() == saved)
assert(s:answer(1, request, 2) ~= nil)
assert(s:revision() == 2 and s:get(1, "amount") == 2)
print("Stored amount", s:get(1, "amount"))
```

Run `luajit first.lua build/libstrata.dylib` on macOS or `luajit first.lua build/libstrata.so` on Linux. You should see `Stored amount` followed by `2`.

The rulebook supplied the bounds. Strata rejected 4, preserved the pending request and accepted 2. The host decided to retry. In an application, the host could refresh the player's view and let them choose again.

**Next** · [Translate your own rule into a command](handbook/rules.md) · [Look up session calls](lua.md) · [Explore optional examples](../../../examples/strata/README.md)
