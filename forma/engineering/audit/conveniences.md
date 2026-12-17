# Quali interaction, shared menus and asset ownership

> Historical references to external game files and commands use the original sandbox layout.

[Package proposal](../goal/packages.md) · [Interaction proposal](../goal/interaction.md) · [Resource proposal](../goal/assets.md)

These are observations of the current Quali client and isolated headless
experiments. The shared navigation rail is the reference here for the
ordinary menu. Rice's desktop panels are a distinct composition. Neither
name should become a built-in Forma mode.

## Where a height edit goes

Menu data (`quali/ui/love/layout/assets/profiles/menu.lua`)
designates 52 and a 10-pixel gap. Shared layout (`quali/ui/love/menu/layout.lua`)
computes a row budget after title, top and gaps. Main (`quali/ui/love/screens/main/layout.lua`)
and Settings (`quali/ui/love/screens/settings/layout.lua`) share
that algorithm. Network (`quali/ui/love/screens/network/view.lua`)
adds an available-space cap. Rice (`quali/ui/love/menu/desktop_launcher_layout.lua`)
owns 36, a gap of 4 and a minimum of 28 in its layout algorithm.
The density difference is useful. Hiding a second default in the placement
code makes a family edit harder to reason about.

| Measured content area | Main, 6 entries | Settings, 8 entries | Rice Main, 6 entries |
| --- | ---: | ---: | ---: |
| 1280 × 900 | 52 | 52 | 36 |
| 1280 × 440 | 40 | 27 | 28 |

A fourth question is whether previously prepared geometry remains valid.
Main's geometry cache (`quali/ui/love/screens/main/navigation_geometry.lua`)
checks content, layout context, desktop choice, submenu and match state.
Prepared faces (`quali/ui/love/screens/main/navigation_faces.lua`)
track layout, fonts, selected colors and DPI. These are different dependencies.
A live style system needs to propagate changes through both paths where
relevant. The probe did not reproduce a stale cache in the shipping client.

Run `lua engineering/audit/quali/menus.lua` or the same command with
`luajit` from `sandbox/forma`. Both passed. The probe (`quali/menus.lua`)
uses actual Main and Settings descriptors, original layout queries,
[ordinary components](menus/list.lua) and a deliberately small
[application owner](menus/family.lua). One +2 edit changed three mounted
lists to 54, 54 and 38 and reached a later mount. The focused visit survived.
A same-valued explicit pin remained 52. A separate capped list needed zero
new solves or bakes and followed the next edit below its cap. Repeating
the same adjustment wrote nothing. After changing the hover offset, 120 idle
draws caused no new solves or bakes.

This proof uses one linked field, recorded graphics and a fixed cap from a
real short layout. It does not implement cross-root transactions, general
style resolution, a full responsive menu, live module replacement or native
button artwork. It demonstrates how much public bindings already handle.

## Reusable feel

| Existing evidence | Behavior to keep |
| --- | --- |
| Style guide (`quali/ui/love/STYLE_GUIDE.md`), context resolver (`quali/ui/love/chrome/button_context.lua`) and tests (`quali/tests/suites/ui/shell/love_button_context.lua`) | Retain context across aligned enabled neighbors within 16 logical pixels. Cold entry prefers above or left. A connected grid can retain a member from another row. Disabled neighbors, diagonal-only pairs, wide breaks and leaving the group end the bridge. |
| Control profiles (`quali/ui/love/layout/assets/interactions.lua`) and Main (`quali/ui/love/screens/main/view.lua`) | Navigation art shifts 16 pixels while hit geometry stays stable. A selected or disabled face can override hover appearance. Hover and activation cues are separate. Main can prefer a focused preview. |
| Menu guide (`quali/ui/love/STYLE_GUIDE.md#menu-layout-inspection`) and Deck controls (`quali/ui/love/layout/assets/scopes/decks.lua`) | Selection, controller focus, contextual preview and active command differ. The same direction can change focus, switch scope or request a quantity edit. Keep input maps distinct from visual inheritance. |
| Hints (`quali/ui/love/hints/README.md`), interface sources (`quali/ui/love/hints/interface_source.lua`) and input cases (`quali/tests/suites/ui/hints/love_hint_input.lua`) | Explanations can be inert while the source remains usable. Some use a delay. A parked pointer should not reveal newly moved content. A transient hint can yield back to a pinned source. |
| Notice (`quali/ui/love/progression/engagement/notice_view.lua`), chooser (`quali/ui/love/battle/ability_chooser/pointer.lua`) and blocking notice (`quali/tests/suites/ui/developer/love_development_notice_view.lua`) | Claim the visible part of a sliding notice. A chooser can stay open over gaps and a margin while only icon hits act. A required acknowledgement must block clicks underneath. |
| Card gesture (`quali/ui/love/interaction/card_drag.lua`), transfer (`quali/ui/love/cards/interactions/transfer_drag.lua`) and hand coordinator (`quali/ui/love/application/hand_drag_coordinator.lua`) | Crossing 8 pixels by Euclidean distance is sticky and may occur on release. Preserve normalized pickup position. Deck transfer and hand reorder share the gesture. The hand's separate targeting boundary is application policy. |

The menu probe passed the original context resolver Forma's arranged rows.
The same gap retained the most recent preview from either side, had no
face or activation hit, and moving the artwork kept the target fixed.
A [popup probe](menus/popups.lua) reused the same menu under one overlay.
Its action channel passed through, then claimed only its control, then
consumed the blank panel interior too. Flipping the hit policy cost no
bakes. Adding a panel region repainted one surface with no layout. This
covers hit routing only. Dismissal, focus trapping and restoration still
need an interaction coordinator.

Quali's resolver can walk neighboring rectangles repeatedly to check
connectivity. Measure before replacing that traversal. A retained group
can reuse adjacency until layout, clipping or eligibility changes.

## Asset ownership

Catalog (`quali/ui/love/layout/assets/catalog.lua`) already indexes
declared assets. ImageBank (`quali/ui/love/render/image_bank.lua`)
lazily realizes images per bank. An atlas (`quali/ui/love/render/sprite/atlas.lua`)
creates its own bank and caches frame geometry. Independent banks can repeat
loads. Authored icons, ordinary images and uniform animation sheets have
different import needs. That alone does not require separate lifetime rules.

Run `lua engineering/audit/quali/assets.lua` or use `luajit`. Both passed.
The probe (`quali/assets.lua`) used the canonical Rope Tornado profile and
recorded image and Quad creation. Two independent atlas objects with the
same first frame made two load calls and two Quads. Two Forma visits
borrowing one atlas made one load call and two Quads across two distinct
frames. Each visit advanced independently. Only the two changed poses
rebaked and no additional layout ran. These counts concern the tested
ownership paths. They do not measure driver memory or all shipping views.

## Original regression baseline

From `quali`, the following read-only headless selection passed 46 tests
and failed one in the existing Battle composition.

```sh
luajit tests/run.lua --suite love_button_context --suite love_main_menu_visuals \
  --suite love_card_drag --suite love_hand_drag_threshold_battle --suite love_hint_input \
  --suite love_hint_controller --suite love_hint_placement --suite love_development_notice_view \
  --suite love_menu_panel_transitions --suite love_layout_assets --suite love_icon_assets
```

The assertion (`quali/tests/suites/ui/zones/love_hand_drag_threshold_battle.lua#L170`)
expects the submitted Ability object to equal the original route by Lua
identity. An isolated trace confirmed both presses retained the original
object. Drop capture (`quali/ui/love/application/pointer/ability_drop_target.lua`)
obtained a different projected choice through
arena target context (`quali/ui/love/application/pointer/arena_target_context.lua`).
The router (`quali/ui/love/application/pointer_router.lua#L368`)
submitted that projection. This identifies the disagreement. Determining
whether the projected route is semantically valid or the test must change
is separate Quali work. Keep both original source and latest host decision
observable. Never make a generic drag recognizer select a gameplay route.
