# Quali motion observations · 16 December 2026

> Historical references to external game files and commands use the original sandbox layout.

[Motion proposal](../goal/motion.md) · Headless probe (`quali/motion.lua`)

These are observations of Quali. None of these results measure a Forma
scheduler. The original client boundary (`quali/docs/intent/client-boundary.md`)
assigns presentation the accepted response and leaves all rule timing in
the headless game.

## One occurrence through playback

1. Battle (`quali/ui/love/battle/session/lifecycle.lua`) receives the
   current detached snapshot. Its controller (`quali/ui/love/battle/presentation/controller.lua`)
   synchronizes registered tracks and waits for the first presented frame.
   Frame completion (`quali/ui/love/battle/frame/view.lua`) acknowledges
   presentation. The final settled frame matters too.
2. Arena effects (`quali/ui/love/arena/effects/controller.lua`) consume
   journal evidence and resolve profiles (`quali/ui/love/data/animations/animation_spec.md#basic-strike`).
   Basic Strike starts one source swipe and a swipe for each exact target.
   The target profile (`quali/ui/love/data/animations/profiles/basic_strike_to.lua`)
   names frame 3 as contact. Its four frames last 250 ms each.
3. Pending contacts (`quali/ui/love/arena/effects/contacts.lua`) let
   Battle tracks (`quali/ui/love/battle/presentation/tracks.lua`)
   hold feedback for the matching Action and target. Step advancement (`quali/ui/love/arena/effects/steps.lua`)
   emits each crossed cue once with the elapsed time since the crossing.
   Delivery (`quali/ui/love/battle/presentation/resolution_effects.lua`)
   converts that remainder into the receiving clock and releases feedback.
   Presentation never reapplies the underlying Damage.
4. A related departure (`quali/ui/love/data/animations/animation_spec.md#death-and-despawn`)
   can wait for the same contact even if its Event appeared first in the
   snapshot. Only the explicit Event authorizes this depiction. The retained
   public body hides on frame 8 of the departure and has no live input rights.

A parent sequence that waits for the whole swipe would start the reaction
500 ms late. A test for equality with frame 3 can miss it entirely. A
global event called `contact` can release the wrong target.

## Reproducible observations

Run `luajit engineering/audit/quali/motion.lua` or
`lua engineering/audit/quali/motion.lua` from `sandbox/forma`. Both passed.
The probe uses the existing Battle fixture and three registered tracks.
It advances a fake clock by two seconds before acknowledging presentation,
then samples the visible interval. It also redelivers the same snapshot.

| Visible updates | Flow rate | Target frame | Impact progress | HP number |
| --- | --- | --- | --- | --- |
| 499 ms | 1× | 2 | Waiting | Hidden |
| 499 + 1 ms | 1× | 3 | 0% | 2 |
| 650 ms | 1× | 3 | 32.6% | 2 |
| 650 ms | 2× | 3 | 65.2% | 2 |
| 500 + 150 ms | 2× | 3 | 65.2% | 2 |

The impact lasts 460 ms. A single late update carries 150 ms of sprite
time beyond contact. At 2× flow the receiver consumes 300 ms. The fixture
does not replay the strike on repeated delivery. An independent scene test
covers a blocked cover, early release rejection, exclusion of loading time
from reveal, half-reveal and abort.

## Shared work and legitimate differences

| Existing owners | Candidate to reuse | Decision that stays with the application |
| --- | --- | --- |
| Deploy (`quali/ui/love/data/animations/profiles/deploy_spawn.lua`) and steps (`quali/ui/love/arena/effects/steps.lua`) | Frame offsets, crossed markers, overlapping visibility holds and cancellation | Which approved body to conceal, sound choice, entry from a Stack pop and preview replacement |
| Subject lanes (`quali/ui/love/arena/effects/subject_lanes.lua`) and feedback queue (`quali/ui/love/render/animation/feedback_queue.lua`) | Order finite groups sharing a resource. Start distinct lanes concurrently | Which subjects conflict, when parts of one subject overlap, and which occupant appears |
| Hand spacing (`quali/ui/love/movement/hand_spacing/controller.lua`) and public actions (`quali/ui/love/battle/public_actions/controller.lua`) | A required pose needs a presentation acknowledgement | The empty gap must appear before closure. The selected target must appear before retirement |
| Scene transition (`quali/ui/love/application/transitions/controller.lua`) and Battle entry (`quali/ui/love/application/battle_entry_handoff.lua`) | Cover, wait, release, cancellation and exclusion of blocked time | Which route commits, failure recovery and whether input remains available |
| Deal (`quali/ui/love/movement/draw/pose.lua`) and menu cascade (`quali/ui/love/application/transitions/item_sequence.lua`) | Stagger over final geometry with independent draw order | Flight path, face visibility, rank, easing and whether input follows the moving item |
| Stack dissolve (`quali/ui/love/movement/classic/stack/dissolve_view.lua`) and menu layers (`quali/ui/love/application/transitions/item_canvas_view.lua`) | Both already use the same bounded Canvas path. Reuse its isolation guarantees with retained pixels | GLSL, padding, quality choice and effect-specific fallback |

Quali already shares useful mechanisms. In particular, the same bounded
Canvas can be allocated once and still be cleared and painted on every
draw. A retained static source can skip that paint. Check source revisions
and pass counts before replacing either path. Keep the existing Quali
controllers as references until the new public contract covers each case.

## Original test baseline

Eleven existing suites passed 70 tests headlessly. From `quali` run

```sh
luajit tests/run.lua --suite love_basic_strike_animation --suite love_strike_engine_animation \
  --suite love_animation_steps --suite love_deploy_choreography --suite love_despawn_animation \
  --suite love_flow_timing --suite love_transition_card_compositing --suite love_scene_item_transitions \
  --suite love_menu_transition_input --suite love_public_action_presentation --suite love_vfx_policy
```
