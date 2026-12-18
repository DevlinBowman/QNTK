# Milestone 4C · Retained surfaces and materials

[Measurements](../audit/surfaces.md) · [Assets](assets.md) · [Baking](baking.md) · [Playback](playback.md)

A material combines a bounded group of visuals into one local image, then
draws that image through a public callback. The group keeps its original
visits, regions and layout. The application chooses its Shader, mapping,
fallback and how often the pose changes. LÖVE still draws the pixels.

## Start with the use site

```lua
local F = require("forma")
local art = F.assets { name = "inspector" }
local shader = art:shader("fade", { optional = true, code = [[
    extern number amount;
    vec4 effect(vec4 tint, Image source, vec2 uv, vec2 xy) {
        return Texel(source, uv) * tint * (1.0 - amount);
    }
]] })

local Fade = F.material {
    shader = shader,
    uniforms = function(pose, surface)
        return { amount = pose.progress }
    end,
    fallback = function(pose) return 1 - pose.progress end,
}

local resources = F.resources { graphics = love.graphics }
local ui = F.new { resources = resources }
local card = ui:mount(F.layer { material = Fade, body = F.bake(face) })
local player = F.player(ui)
local Exit = F.tween { property = "progress", from = 0, to = 1, duration = 0.25 }
local run = player:play(Exit { target = card }, { owner = card })
```

The host calls `player:advance(dt)` and `player:draw()` as in
[4B](playback.md). An application can supply an existing native Shader
directly and omit the manager if no catalog references are needed. Bind
every used external uniform on every draw. The first mapping establishes
the set of names for a shared Shader. A later incomplete or inconsistent
mapping fails. A callback cannot infer the author's intended GLSL inputs.
The host must also rebind any per-use values it owns when sharing a Shader.
Restoring the previous active Shader cannot restore values stored inside it.

`F.layer` exposes progress and opacity for material replay. Opacity defaults
to one. The standard material multiplies all four premultiplied channels.
A missing optional shader can return a scalar fade in [0, 1] through
`fallback`. A missing required asset fails preparation. A shader error or
throwing painter propagates after restoring graphics state. Keep timing and
input policy in the layer and player. Transparent pixels still have their
ordinary hit geometry unless the author changes that policy.

## Define a material in Forma

```lua
local Dim = F.surface {
    padding = 4,
    draw = function(pose, surface, borrow)
        local g = love.graphics
        g.setShader()
        local a = 1 - 0.5 * pose.progress
        g.setColor(a, a, a, a)
        g.draw(surface.canvas)
    end,
}
```

Both forms work on a custom projected `F.layout` as well. Add ordinary
properties to that layout to expose more uniforms and animate them using
public clips. A material is fixed on the declaration. It can be inherited,
specialized or supplied at the call site. Its callback sees the pose,
a borrowed surface and the same optional resource lookup as a visual.
Only use the supplied Canvas for reading during the draw. Leave native
resource lifetime with its owner.

| Surface field | Meaning |
| --- | --- |
| `width`, `height` | Logical content dimensions before padding |
| `padding` | Extra transparent space in logical units on every side |
| `size` | Actual texture dimensions in texels, including padding |
| `dpi` | Backing scale taken from the current host target |
| `x`, `y` | Transformed content origin in the current destination, which can be an enclosing Canvas |
| `canvas` | Local retained source for this pass |

The draw origin includes the leading padding. Drawing at zero places the
source correctly. Padding preserves extra pixels within that boundary. It
does not enlarge layout, clips or activation. Material bounds deliberately
limit overflow. A nested material sees its immediate target coordinates.
An effect requiring absolute window coordinates must receive those from
the host. Custom shader code owns any nonrectangular input mapping.

## Choose a retention boundary

- A direct static body shares the material's capture. Wrapping that body in
  `F.bake` does not create an identical second Canvas. A clean group replays
  once without visiting its children. `F.material {}` provides a plain group.
- Animation of a projected wrapper or its uniforms leaves its source clean.
  A changed inner effect invalidates the enclosing composite. An explicitly
  live descendant requests recapture on each draw. Use a separately baked
  sprite with a stepped frame property for occasional changes.
- Independent child bakes reduce the work of rebuilding a changed group.
  An inner edit still needs a group pass and submissions for its siblings.
  Leave continuously moving children outside the group if the effect allows.
  Ordinary mixed `F.bake` retains its existing splitting behavior.
- `visit:explain_surface()` reports ownership, dimensions, captures,
  composites, live descendants and dirtiness. `ui:stats()` counts paints,
  captures (`bakes`), reuses, composites, material passes, snapshots, current
  and peak retained texels. A composite inside a parent is a submission too.
- `F.departure(visit)` transfers a clean ordinary bake directly. For a
  material it replays the current effect once into a separate snapshot.
  This preserves the filtered pixels and padding when the original artwork,
  Shader and visits retire. It keeps the local pose only. The host places
  the ghost, removes it and releases the returned Canvas. Keep replay
  deterministic for a given pose. Caller-owned snapshots leave UI accounting.
- `ui:release_bakes()` drops retained Canvases and preserves the visits.
  `ui:unmount()` retires visits, playback, resource subscriptions and bakes.

Compare the [bundled implementation](../../forma/standard/rendering/material.lua)
with an [independent public implementation](../../tests/support/applications/surfaces.lua).
The Quali pilot (`quali-on-forma/tests/surfaces.lua`) replaces one
named part without changing the face builder or the shipping client.
