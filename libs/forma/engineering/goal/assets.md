# Asset catalogs and LÖVE resources

[Packages](packages.md) · [Playback](playback.md) · [Baking](baking.md) · [Quali evidence](../audit/conveniences.md)

**Milestone 4C.** Imported assets have a dedicated owner that can be used
with a plain LÖVE draw function, a Forma visual or a whole package. Loading
the menu module should require neither a graphics device nor a screen.
An application that already owns native resources can still pass them in.

## Author a sheet once

```lua
-- Application asset module. The existing importer supplies the profile.
local Art = F.assets { name = "game.art" }
local Rope = Art:sheet("rope", {
    image = profile.sprite,
    frames = profile.frames,
})
local Hover = Art:sound("hover", { path = tickPath })
return Art:export { Rope = Rope, Hover = Hover }
```

```lua
local Art = require("assets.art")
local resources = F.resources { graphics = love.graphics, audio = love.audio }
local ui = F.new { scope = game, resources = resources }
local sprite = ui:mount(F.sprite { source = Art.Rope })
local player = F.player(ui)
local Idle = Art.Rope:clip { clock = "art", loop = true }
local run = player:play(Idle { target = sprite }, { owner = sprite })
```

The sheet supplies intrinsic dimensions, frame rectangles and authored
timing. Forward sheets use [F.frames](../../forma/standard/playback/library.lua).
Ping-pong uses an ordinary clip including the return steps, without
duplicating endpoints. Marks address one-based playback steps. Uniform
frames accept width, height, count, columns, rows, spacing_x, spacing_y,
duration and direction. Unsupported frame fields fail at import. Named
subsequences, irregular timing, pivots and trimmed frames need an explicit
adapter. A static icon can use an image or a fixed sprite frame.

Two visits may share the sheet, texture and Quads while showing different
frames, directions and speeds. Pausing one visit or replacing its artwork
must leave the other intact. Asset playback still uses the host-driven 4B
player. A visual loop cannot hold up a scene transition. Gameplay timing
and host decisions stay independent of the number of frames in the art.

## Four different owners

| Owner | Facts and responsibilities |
| --- | --- |
| Catalog and import adapters | Namespaced handles, source descriptors, intrinsic metadata, clips, dependencies, diagnostics and revisions. No GPU allocation. |
| Package and scope | Semantic choices such as the menu icon, hover sound, button face or font. Variant and fallback are declared here. |
| Resource manager supplied by the host | Realize and share compatible native resources, track borrows, memory budget, invalidation, disposal and graphics context changes. |
| Visit and presentation | Current frame, local animation state, layout, input regions and retained pixels. A baked Canvas has its own lifetime. |

Map a package role to a typed catalog item. A narrower scope can change the
role for one screen without mutating the catalog or a neighbor's texture.
For a plain LÖVE consumer provide an explicit borrow returning the native
object and a release handle. A managed visual acquires and releases the same
borrow automatically at preparation, replacement and retirement. Release
only what the manager created. Externally supplied Fonts, Images, Shaders
and other native objects remain host-owned.

## Public operations in 4C

| Operation | Contract |
| --- | --- |
| `catalog:image(name, spec)` | Path and optional filter_min/filter_mag. Use `F.image { source = image }`. |
| `catalog:sheet(name, spec)` | Image descriptor or image handle plus uniform frames. Frame indices start at one. |
| `catalog:font(name, spec)` | Size and optional path and DPI. Use the handle in `F.text { font = face }`. Fit lists and inline styles still use native Fonts. |
| `catalog:shader(name, spec)` | Code or path, optionally `optional = true`. Use with [F.material](compositing.md). |
| `catalog:sound(name, spec)` | Path and optional mode. The host chooses when and how to play a Source. |
| `resources:borrow(asset)` | Pin a revision for plain LÖVE use or preload. Read `:get()`, `:revision()`, image `:dimensions()` or sheet `:quad(i)`. Call `:release()` when done. |
| `resources:scope { [icon] = other }` | Supply the result to another UI. It shares compatible native objects while overriding the specified handles. Inherited handles follow their parent. |
| `resources:replace(asset, nextAsset, expectedRevision)` | Validate and publish synchronously. Passing the same descriptor requests a reload. The optional revision guards against late results. |
| `resources:explain(asset)` | Inspect source, resolved fallback, revision, kind, attached consumers and image bytes. |
| `resources:stats()`, `:trim()`, `:reset()` | Inspect pool totals, evict unused objects or recreate active managed objects and invalidate dependent UI surfaces. |

Asset references have identity independent of their names. Each catalog
rejects duplicate keys. Any source may wrap a compatible `native` object.
Forma never changes its filter or releases it. A sheet imports the image
descriptor at definition time. Replace the sheet handle to revise its
artwork. A replacement must preserve frame count, interval and direction.
Custom frame measurements can change. A compatible `fallback` can name
another previously defined asset. A failed required replacement preserves
the last good revision. Validation covers the source and frame contract.
Runtime shader uniforms and application-specific layout still validate
on use.

To override one subtree, use `F.with_resources(panel, resources:scope { [icon] = alternate })`.
Children, including later keyed insertions, inherit the nearest designated
manager. Replacing a role in that child scope leaves its siblings alone.
Use the original catalog handle as the replacement to restore its original
artwork. This remains a local designation.

The manager is supplied explicitly. Options include `graphics`, `audio`
and `budget`, an idle image cache limit in estimated bytes. Zero releases
unused resources immediately. Active references take priority over the
budget. Accounting estimates RGBA8 from physical image dimensions. It
excludes driver overhead, mipmaps, Fonts, Shaders and Sources. Trim when
closing a manager with a nonzero budget. Release direct pins before a
graphics context reset. Recreate externally owned objects in the host.

An application-authored visual can request a managed source during
measurement with `m:resource(m.props.source)`. The fourth draw argument
is a function that takes an asset and returns the visit's current borrow.
A surface receives it as the third argument. These borrows belong to Forma.
Do not release or retain them outside the callbacks. Same-size image
replacement only invalidates captured pixels. Font and size changes
invalidate metric readers. A failed layout retains the previous measurement
borrow. Unmounting or retiring the visit releases its subscriptions.

See the [application-authored sprite](../../tests/support/applications/surfaces.lua)
and [verification](../audit/surfaces.md). The current manager loads on
demand or explicit borrow. Background decoding, automatic file watching
and cross-device streaming remain outside this build.

## Import, realize, reuse · design requirements

1. Adapt existing catalog entries, uniform sheets or named rectangles into
   validated data. Keep file paths, atlas dimensions and frame timing in the
   designated asset source. Validate unique names, bounds, spacing, pivot,
   dependencies, missing frames and cycles. A raw native object can skip
   file loading. Preserve provenance back to the original entry.
2. Resolve a typed reference and its revision only when its role or source
   changes. Select an explicit fallback for optional assets. A required
   missing resource reports the package, consuming field and dependency
   path. Avoid failed disk reads every frame.
3. Realize once per compatible source revision, graphics context and native
   settings. Different filters on a shared mutable Image need distinct
   compatible realizations. A tint, fit mode, screen position or current
   animation frame does not justify reloading the image. Share Quad geometry
   by sheet revision and region. Include size and DPI in Font realization.
4. Separate preload from lazy preparation. Group identical pending requests.
   Keep CPU import and native creation distinct. Respect LÖVE's ownership of
   graphics operations. Idle draws should make no file queries, decode calls
   or resource lookups beyond retained handles.
5. Replace by revision. Stage the complete replacement and compatibility
   checks first. Publish once, retain the previous revision until borrowers
   release it and keep it active on failure. For an animated skin swap
   preserve an explicitly compatible clip mapping or require a declared
   restart. A changed texture invalidates dependent paints. Changed intrinsic
   size affects only consumers that measured it. Font metric changes reflow
   dependent text. A paint-only palette edit must not remeasure it.
6. Track live, borrowed and evictable storage separately. Evict only unused
   manager-owned revisions under the declared budget. Release dependent
   meshes and Quads before their resources. A departing captured face may
   outlive the image borrow if it only needs retained pixels. A live shader
   or animation still sampling the source must keep its borrow.

Keep sound requests on the same logical cue path as button feedback. An
asset identifies the sound. Host playback policy chooses volume, overlap,
mute and pooling. Shader source and native lifetime fit the catalog. Uniform
binding and effect passes belong to [4C](compositing.md).

## First acceptance cases

- Compare one Rope Tornado atlas used by two screens and a hand-written
  LÖVE visual. Expect one compatible image load, one Quad per distinct
  region and no shared animation progress. Measure the original
  two-atlas case (`audit/quali/assets.lua`) before changing ownership.
- Override an icon for one subtree, open an unmodified sibling, retire
  either first, then restore the default. Verify correct resource release,
  fallback and no mutation of the sibling's filter or shared Font.
- Exercise a missing asset, a malformed frame, a size-preserving replacement,
  a different intrinsic size, a stale reload result and a failed replacement.
  Report exact dependent work, retained bytes, cache hits, loads and releases.
- Verify a static screen with 120 instances and one animated icon. Require
  zero recurring import work and one paint per changed pose. Include a
  retained departure, a graphics reset and a host-borrowed object. Confirm
  native sampling and pixel equivalence before migrating any existing bank.
