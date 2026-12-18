# Finding a Forma behavior

[Public API](../README.md) · [Entry point](../forma.lua) · [Headless runner](../tests/run.lua)

Start at [profile.lua](profile.lua) for the constructors available in each distribution. An author declares a component once. A mounted visit owns its current values, geometry, interaction and presentation.

| What are you changing? | Follow the implementation | Check the behavior |
| --- | --- | --- |
| What a declaration accepts or inherits | [Definitions](authoring/definition.lua), [composition](authoring/composition.lua) and [properties](authoring/properties.lua) | [Authoring](../tests/features/authoring/) |
| What survives a tree edit | [Mounting](runtime/mounting/) reconciles children. [Properties](runtime/properties/) resolve live values. | [Structure](../tests/features/layout/structure.lua) |
| How much space a child receives | [Standard layouts](standard/layout/) describe allocation. The [geometry solver](geometry/solve.lua) measures and publishes the result. | [Layouts](../tests/features/layout/) |
| What a widget draws and how it responds | [Components](standard/components/) supply buttons, meters and panels. The [control kit](standard/controls/kit.lua) binds [widgets](standard/controls/widgets/) to input. | [Components](../tests/features/components/) and [controls](../tests/features/controls/) |
| Which visit receives a press or action | [Published hit regions](runtime/interaction/regions.lua) feed [pointer handling](standard/input/pointer/), [actions](standard/input/actions/) and [selection](standard/input/selection/). | [Input](../tests/features/input/) |
| Text wrapping, sprite geometry or drawing | [Text layout](standard/text/layout/) and [sheet regions](standard/assets/sheets/regions.lua) prepare content. [Rendering](runtime/rendering/) paints and caches it. | [Text](../tests/features/text/), [pixels](../tests/features/pixels/) and [surfaces](../tests/features/surfaces/) |
| How motion is constructed or advanced | [Motion prefabs](prefabs/motion.lua) compose recipes. The [player](standard/playback/player.lua) advances [execution](standard/playback/execution/). [Presentation](runtime/presentation/) applies poses to visits. | [Prefabs](../tests/features/prefabs/) and [playback](../tests/features/playback/) |

Run `lua tests/run.lua` or `luajit tests/run.lua` from the Forma root. Add `--examples` for [example integration](../tests/integration/). [Graphics fixtures](../tests/support/graphics/) record headless calls. [Native checks](../tests/native/) use LÖVE windows. See [profiles](../tools/profiles/) for measurements.
