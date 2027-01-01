# Unreleased

- Put a `Dialog` at one side of the screen with `align = "start"` or `"end"`, and give its `width` a number in logical units. The default stays the centered panel. A bound `width` or `align` with a value that is not valid is an error that names the property.
- Let a child page of a `NavigationStack` inside a modal take Escape and the gamepad B button first. They closed the whole `Dialog`. At the root page they close it as before.
- Stack the actions of a `Dialog` by the room inside the panel. A theme with panel insets wider than `space.m` cut long labels.
- Widen wrapped text in a parent that hugs it when its words get longer. While the height floor held the label, the label kept the width of its old words and broke a longer word into lines. An `AutomaticSize` that the author sets on such a text afterwards stays.
- Size text the same way when a cell or a function sets `wrap` as when `wrap = true` does. A bound `wrap` did not take the width of its line in a parent that hugs it.
- Let go of a wrapped text's held height when it starts to truncate, and measure its lines again when only `RichText` changes.

# 0.27.1

- Keep the fading outline until the theme stroke returns so the panel edge no longer flashes white at the end of `Motion.Fade` (#707).
- Press the left stick to activate the selected control. If the press tilts the stick and moves selection, the original control still activates. **Facet takes `ButtonL3` while a control is selected.** Set `stickPress` to `false` on `Facet.app` or `Facet.controls` to keep the button for the game (#708).
- Clear the text measurement and held height when the wrapped text height floor is released. Turning off wrapping during a reactive update no longer raises `reactive/disposed-formula` (#710).

# 0.27.0

- Repinned Compose to `v0.15.2` and Verify to `v0.35.0`.
- Removed ~21,100 net lines from `src/` and ~9,600 net lines from tests, examples, and tools while preserving the exact public surface, and added `tools/bloat.policy` (zero ratchets) to keep source, test, tool, and doc files bounded.
- Optimized hot runtime, layout, collection, and focus paths (with Compose `v0.15.2`): `-5.8%` geomean time and `-4.7%` geomean heap across the 30 `ui-components` workloads (now sharded across 4 required CI jobs in `.github/workflows/library-benchmarks.yml`).
- Fixed focus-registry teardown when unmounting overlapping scopes, stabilized paired-perf GC settling, and fixed `ZoomEnter` D-pad navigation in `src/ui/zoom_view_targets.luau` to set `capture = true`.
- Removed 82 MB (86,200 lines) of archived evaluation evidence.
- **Shows measured collections that stayed hidden.** A `VirtualList` or `VirtualGrid` with `measure = true` could build a row two times, or wait for a row that had already left its window. Its rows then stayed invisible, and a page around it waited for the 60 frame limit.
- Keep a `ScrollView` with `height = "hug"` inside its `maxHeight`. Roblox does not apply a maximum size to an automatic height, and it cuts the automatic canvas to the maximum. The view grew past its limit, or its last rows could not be reached.
- Give wrapped text its measured height when the engine wraps it at a different width. A `Menu` row, a list title of a `RadialMenu` and text that shares a row with other parts were cut to one or two lines, or were one line too tall.
- Do not build collection rows while a screen closes. Roblox reports false sizes for a tree that has left its layer, and the collection logged `The Parent property of Frame is locked`.
- Paint a segmented `Picker` at its final width in the first frame.
- Move the calendar of a `DateTimePicker` and its time message in the same frame.
- **Moves content on every TV screen.** Count the Roblox top bar as part of the ten-foot top margin of a root or nested `Composition` and of a `Screen`. They added the margin below the bar, so everything started about 60 pixels too low at 1080 lines. Phones, tablets and desktops do not change. To keep the old position, add the difference to the top `padding`.
- Keep both ends of the top bar row inside the side `overscanInsets` at ten feet. With a gamepad, Roblox hides its own buttons and a leading region moved to the edge of the screen.
- Keep a control in the top bar when the theme rounded its height up. At a resolution scale such as 1.15, a 76 pixel button did not fit a row of 75.9 pixels and moved below the bar.
- Warn in Studio when a leading or trailing top bar region does not fit the bar and moves below it.
- Give a `Toggle` that has no `controlSize` the size of the theme's `regular` rung. The switch and the checkbox stayed at 24 pixels on a ten-foot screen while their label became larger. With the Neutral theme on a phone or a desktop, the size does not change.
- Give the body of an `Alert`, a `Dialog` or a `Popover` a canvas only when its content is taller than its limit. When the panel stood at a fraction of a pixel, Roblox rounded the body a small part of a pixel short and showed a scroll bar that scrolled nothing.

# 0.26.1

- Continue on a newer Compose release line when the host has no `warn`, such as plain Lute. The version check stopped there with `attempt to call a nil value`.
- Repinned Compose to `v0.12.3` and Verify to `v0.27.1`.

# 0.26.0

- Say which HUD region hides with no mark. In Studio, a Composition writes `FacetHiddenDetails` with the name, the size and what the region is short of, and `Facet.review` reports `region-hidden`.
- Say what a HUD region that does not fit overlaps, and by how many pixels. The warning now appears only when parts really overlap, leave the screen or cover the touch controls. When only the gap is short, the root has `FacetUnfitGapOnly` and `composition-unfit` is medium.
- Check a HUD at six more small phone, foldable and tablet sizes in Studio.
- Find a text that ends in an ellipsis with the review rule `cut-text`.
- Put the HUD rules that agents missed on the first page of the `use-facet` skill, and correct two lines about `FacetUnfit` and disabled Buttons.

# 0.25.3

- Add `escapeNavigation` to `Facet.app` and `Facet.controls` (`true` by default). Set `escapeNavigation = false` to leave Escape to the Roblox menu across controls and responders while keeping ButtonB and explicit command scopes active.
- Keep disabled `TextInput` and `NumberInput` boxes and frames non-interactable while read-only fields stay selectable.
- Link the first and last enabled `TabView` tabs to selectable accessory controls (`trailing`, `head` and `foot`) in both directions across enable, visibility and placement changes.

# 0.25.2

- Treat a selection made before the first press as a gamepad selection when Roblox prefers a gamepad, as the focus ring has done since 0.25.1. A ScrollingFrame now makes room around it for the next control, and it is dropped when the player changes to a keyboard, so it cannot take typed keys. A mouse or touch input heard after Facet starts still counts as a pointer.

# 0.25.1

- Show the focus ring on a selection that is made before the first press when Roblox prefers a gamepad, such as on a handheld. A touch or a mouse move from before the ring existed hid it until the player pressed a gamepad button. A touch or mouse input after that still hides the ring.

# 0.25.0

- Repinned Compose to `v0.11.0` and Verify to `v0.23.0`.
- Converted weak-key internal caches across `src/ui/` from `__mode = "k"` to shrinkable `__mode = "ks"` so repeated mount/unmount cycles release hash-table capacity cleanly.
- Added required `Library benchmarks` (`parity` and paired `regression`) CI jobs directly under `CI/Verify` in `.github/workflows/ci.yml` backed by `.github/library-benchmarks/check.luau`.

# 0.24.0

- Eliminated every explicit `any` across `examples`, `tools`, `tests`, and `bench`, pinning `tools/typecheck/any_budget.json` to zero across the entire repository.
- Repinned Compose to `v0.10.2` and Verify to `v0.22.3`, and optimized hot runtime paths (`collection_table`, `collection_state`, `text_measure`, `composition_resolve`, `input_button`, `theme_stylesheet`, `themes`) with `--!native` and reduced per-frame/per-sort allocations.
- Reduced `src/design/fields.luau` by 58.8% (`4,245 → 1,750` lines) via shared `GuiObject`/host base tables and field descriptors in `tools/facet/lib/design_fields.luau`, and compressed `docs/guide/*.md` by ~47% while preserving all public contracts, samples, and design guidance.
- Rebalanced `tools/facet/ci-weights.json` from measured spec timings.

# 0.23.7

- Measure a one-line text again when Roblox reports that it does not fit. The first width that `TextService` gave for a text was kept for the session, so a wrong early answer left a label too narrow, such as an emoji at half its width.

# 0.23.6

- Stop the content of a scrolling `UI.Popover` from being cut 4 pixels on the right. The width limit of the body left out the room of the scroll bar. The bar now sits in the panel's right margin, so the margins are equal, and a Popover is 4 pixels narrower and stays within `maxWidth`.
- Pick up a reorderable collection row, and a `UI.draggable` source that is not Active, by a long press on touch. The engine sends `TouchLongPress` only to Active objects, so the hold did nothing.
- Keep the selection in the row when a Chip is removed. The engine moves the selection of a removed control to the nearest control, such as a text field, before Facet restored it.
- Move into the suggestions of a `UI.ComboBox` with Down when its button opened them. With a gamepad, B closes them without text entry.
- Cancel the drag of a calendar range with Escape or B. The Roblox menu still opens on Escape.
- Place the `help` of a Button above the finger on touch, as the help of a text is. It covered the finger by the height of the GUI inset.
- Keep `help` hidden after the wheel scrolls its control away from a still mouse.

# 0.23.5

- Keep the whole `lines` limit of a text whose size comes from the theme. In 0.23.4 the limit could shrink to Roblox's default text size after the text was laid out again, and its last lines were cut off. Use this version instead of 0.23.4.

# 0.23.4

- Lay out text once, not twice, when its `TextSize` or `FontFace` is written directly. Resizing 20 texts takes about 40 % less time than in 0.23.3, and a text with a `lines` limit now resizes faster than in 0.22.23. Styled sizes keep the extra pass that Roblox needs.

# 0.23.3

- Keep Ctrl+Tab, Alt+Tab and Cmd+Tab out of Tab traversal when Roblox does not take the key first, such as while the player list is off.
- Move the selection out of a `UI.Card`'s actions when a press outside the card hides them, as B and Escape do.
- Do not arm an `armOnTap` drag source that its own activation hides.

# 0.23.2

- Show the `help` of a control that joins an open Dialog, Sheet or other modal surface, such as an item in a list that loads after the surface opened. In 0.23.0, Facet decided once, before the control was in place, that the surface covers it, and its help never appeared.
- Remove one Chip for each press of Delete, Backspace or X. The selection moves to the next Chip while the key is still down, and the engine reports the same press again, so one press could remove every removable Chip in a row.

# 0.23.1

- Bring a dropped `UI.Region` back when its content shrinks, or its forms change size, while it is hidden. Its forms wait in the composition's `Dropped` frame, where the engine still measures them.

# 0.23.0

- Repin Compose to `v0.9.2` and Verify to `v0.21.1`. The bundled Compose adds `Compose.version`, `runtime.onFrame` and `Facet.Roblox.reducedMotion(guiService?, engine?)`.
- Breaking: Facet needs Compose `0.9.0` or newer. At load, and in `Facet.bind`, it stops with an error when the mounted or bound Compose is older or reports no `Compose.version`. The message names the version it found, the oldest version this Facet runs on and the remedy, and it says whether the Compose was mounted at `vendor/compose/src` or given to `bind`. A newer Compose release line gives one warning with both versions and Facet goes on, so a Compose release never stops a game. `Facet.COMPOSE_VERSION` (`0.9.2`) is the release Facet is tested with. See [Compose version check](docs/reference/nodes/Your-own-Compose.version.md).
- Add `UI.gameplayInput(target, options?)`. Give it a gameplay `InputContext`, a list of them or a function. Facet turns the input off while UI owns input and restores it, also when the owner of the binding ends under an open surface or the app is disposed. `options.enabled` adds the game's own condition. See [gameplayInput](docs/reference/nodes/gameplayInput.md).
- Add `UI.environment().ownsInput`, a readable boolean that is true while a modal surface (a RadialMenu included), a NavigationStack page with `suspendGameplay`, or a focused Facet text field owns input. It stays true until the input that closed the surface is released, so the same Back, Escape, outside press, click or Enter cannot also fire a gameplay action, and it turns false after one second if the engine never reports the release. `gameplaySuspended` keeps its meaning. See [UI versus gameplay input](docs/guide/input.md#ui-versus-gameplay-input).
- Project `UI.worldAnchor` in the render step at `Enum.RenderPriority.Last`, after the camera has moved in the same frame. Before, it sampled on `RunService.Heartbeat`, so a marker, a prompt or a RadialMenu trailed a moving camera by one frame. All anchors of one controls table share one `runtime.onFrame` binding, and there is no frame work while none exists. An anchor now follows the frames of its runtime and no longer needs a `RunService` in `services`. See [worldAnchor](docs/reference/nodes/worldAnchor.md#update-timing).
- Stop an endless selection loop between a `UI.PageView`, or another collection, and a page whose `UI.ScrollView` holds nothing selectable, such as a page of text or of disabled buttons. When such a pager received the selection in the frame it mounted, the engine froze for about a minute and Compose reported `watch cascade did not settle`. A scroller with nothing selectable now keeps the selection when it lies inside a container that owns its selection, so the thumbstick scrolls the page, Left and Right still turn pages, and the selection can leave. Tab continues from the pager to the next control when the selection rests on such a scroller; it used to start again at the first control.
- Hide a `help` panel while a Dialog, a Sheet or another modal surface covers its control. The panel of the control that opened the surface stayed visible under it.
- Enter a Picker at its selected option. Down from a Sheet's grabber or Close button went to the first segment of a segmented Picker that leads the body; it now goes to the selected segment, and to the selected tab of a tab bar. An open Sheet follows a change of the selection or the options, also for a Picker that mounts after the Sheet opens.
- Pass a Picker's `controlSize` to its segments and rows. They kept the regular side padding and text, so a `compact` or `xsmall` segment was wider than its 44 pixel minimum by the difference, and four short captions did not fit a 320 pixel width.
- Keep `UI.RadialMenu` names inside the screen on a small phone. A `buttons` ring with a name that is too wide for the room, such as "Leaderboard" at 320 by 568, drew that round button past the screen edge; it now uses the list form, as a wedge ring does. With `captions = true`, a caption plate near an edge was cut by it; the plate now stays inside the menu's viewport.
- Keep the rows of a `VirtualList` or `VirtualGrid` of cards after one extreme card height. The room reserved for a lifted card grew with the tallest card without a limit, so a card measured many times taller than the collection, even for a moment, left the collection empty for good.
- Keep the size of a compact icon Button on touch, and give it the whole 44 pixel touch target. The Button changed its height on every frame, between 38 and 39 pixels for a 36 pixel plate, since the strips of its hit target became direct children of the Button. The strips also started inside the padding of the plate, so the target was not wider than the plate. A `HitTarget` frame that does not count in the size of the Button holds them now.
- Round the measured size of a `TabView` accessory up to whole pixels, so a scaled label in the `head` slot no longer overlaps the tab rail by one pixel.
- Move the limit of `lines` on `UI.Text` with a `TextSize`, a `LineHeight` or a padding that changes later, such as a text size that follows a window or a scale. The limit stayed at its first height, so larger text was cut and smaller text could take more lines.
- Let the selection of a gamepad or keyboard enter what a press opens when the pressed control plays its press feedback, such as a Button with `pop`. The feedback selected the pressed control again and cancelled a move that waited for the new content to become ready, so the selection stayed on the control.
- Step a Slider on the first arrow along it after an arrow across it selected the Slider, such as Down and then Right. That first arrow was ignored. The arrow along the Slider that selects it still does not change the value.
- Keep the rail of a horizontal Slider still while its value text changes. The text beside the rail took more or less room with each value, so the rail and the knob moved under the pointer during a drag. The Slider now keeps room for its longest value text. This makes the rail of a two-value Slider, and of a Slider whose value text has more than five characters, a few percent shorter at rest. A Slider with short numbers or percent keeps its size.
- Scroll a `UI.ScrollView` page that is taller than its `UI.PageView`. The page kept its full height and was cut off, so its last lines could not be reached and the thumbstick could not leave the page upwards.
- Name the prop and the type when `glyph` of a Button gets something other than a function, such as an Instance. The control showed only "attempt to call a Instance value".
- Document the form of `UI.Picker` with `multiple = true` that the type checker accepts in strict code.
- Ship `headless.luau` in the package, so a headless Lute test of Facet screens needs no clone of this repository. `Headless.world(verify, options?)` configures Verify's simulated engine with the class doubles of Facet's own tests and serves the named frame phases. `Headless.mountEach(Facet, world, screens, options?)` mounts each screen, opens and closes it through a `presented` cell, and reports any error, any Sheet, Alert or other surface that fails to build, any object left under the mount parent and any object or connection still alive after teardown. See [Test a screen without Studio](docs/guide/getting-started.md#test-a-screen-without-studio).
- Add `compose_mount.preload(paths, files)`, which reads each source one time and answers the loader from memory. A headless loader that reads files on demand stops with `attempt to yield across metamethod/C-call boundary` when Facet loads a control family at its first use.
- Run the headless script of [Getting started](docs/guide/getting-started.md#test-a-screen-without-studio) and the loader script of the API reference in the gate.
- Build and check Facet with Lute `1.0.1-nightly.20261219`, StyLua 2.7.0 and Rojo 7.8.1. The oldest supported versions of Lute and Rojo do not change.
- Keep luau-lsp at 1.70.1 in a project that type-checks Facet screens. Luau 0.750, which luau-lsp 1.71.0 contains, reports errors for valid property tables of the controls whose options are a union of shapes, such as Toggle, Slider, TextInput and Picker ([luau #3051](https://github.com/luau-lang/luau/issues/3051)).

Migration:

- Pin Compose `v0.9.0` or newer wherever you mount or bind your own Compose: `pkg.luau`, the `vendor/compose/src` mapping of your Rojo project and any `.lpm/compose@<tag>` path. Facet 0.22 accepted any Compose that had the functions it uses; this release refuses Compose 0.8 and older.
- Replace a watch that writes `context.Enabled = not gameplaySuspended` with `UI.gameplayInput(context)`, or with `UI.gameplayInput(context, { enabled = yourCondition })`. A watch of your own keeps working, but it does not cover a RadialMenu, a text field or the closing press, and it can leave the context off when its owner ends first.
- A headless test that stepped a `RunService.Heartbeat` double to move a `UI.worldAnchor` now steps the runtime: `world.step` of `headless.luau`, or the `RenderStep` phase of your engine.
- No control option, type or default changes. `gameplaySuspended` is unchanged. The rail of a two-value Slider, and of a Slider with a long value text, is a few percent shorter at rest and no longer moves during a drag.

# 0.22.23

- Let a game's StyleSheet paint a layout container that it tags with `Facet.tag`. The container gives up the `BackgroundTransparency` and `BorderSizePixel` that 0.22.22 writes on it, so a consumer rule shows again.
- Keep the top bar strip of `UI.Composition` themed when its host screen gains, replaces or changes its `StyleLink` after the strip is built, such as when an interface returns from a `SurfaceGui`.

# 0.22.22

- Mount `Facet.app`'s shared `StyleSheet` inside `LocalPlayer.PlayerScripts` when parenting under a player's `PlayerGui` (with a `ResetOnSpawn = false` `FacetStyles` `ScreenGui` fallback in live play) so live Roblox Player character spawn/respawn never destroys the theme `StyleSheet` or pollutes `PlayerGui` with an extra `ScreenGui`.
- Defensively set `BackgroundTransparency = 1` and `BorderSizePixel = 0` on non-surfaced layout containers (`ZStack`, `Composition`, `Region`, un-surfaced `HStack`/`VStack`, `Grid`, `ScrollView`, `AdaptiveStack`, `Spacer`, etc.) so layout wrappers never paint opaque grey before or without a `StyleSheet`.
- Add `compose_mount.rojoTree(facet, compose)` to emit the exact `vendor/compose/src` Rojo mapping subtree for sibling `lpm` installs of Facet and Compose.
- Add explicit `orientation = "horizontal" | "vertical"` (`DividerOrientation`) to `UI.Divider`, reject conflicting `orientation` + `axis`, and emit a one-time warning when a horizontal divider sits inside a hugging `UI.HStack`.
- Repin Compose to `v0.8.12` and Verify to `v0.18.2`.

# 0.22.21

- Support zero-arg builder functions in stack/grid containers, `UI.Grid` `fitItems`, `UI.Stat` `tier = "primary" | "secondary"`, wrapped-text `HorizontalFlex` stretching, and trimmed `skills/use-facet/SKILL.md`.

# 0.22.20

- Add `UI.Stat` for prominent `numeral` gameplay readouts with safe automatic number formatting (`grouped`, `compact`, `integer`, `duration`, `decimals`, `prefix`, `suffix`, `stacked`/`inline` layout, optional `surface` and `status`), and expose `Facet.format` in `skills/use-facet/SKILL.md`.
- Remove the reserved desktop `Esc` key hint from modal `DismissHint` badges so `UI.Dialog` and `UI.Sheet` show gamepad `(B)` prompts on Console/Gamepad only while staying clean on Desktop and Touch, and fix adaptive `UI.ShortcutHint` `Visible` precedence.
- Harden layout container child mounting (`UI.VStack`, `UI.HStack`, `UI.ZStack`, `UI.Grid`, `UI.AdaptiveStack`, etc.) to safely preserve children across `nil` holes, ignore `false`, flatten nested child arrays, and warn instead of crashing live UI on invalid children.
- Add `motion.restLimit` timeout to `OverlayArrival` in `nav_overlay_portal.luau` so overlays can never hang permanently invisible if a child layout oscillates.

# 0.22.19

- Use `UI.environment().windowFocused` to refresh a view when the player returns to the game or a creator returns to a plugin widget.

# 0.22.18

- Add theme-aware default modal scrims (with `scrim` opt-out) and dynamic nested ZIndex stacking on `UI.Sheet` and `UI.Dialog`, and default centered `UI.Sheet` to content-hugging height (`detents = { "hug" }`).
- Support input-adaptive `shortcut` and `shortcutHint` keycaps/gamepad glyphs on `UI.Button` and `UI.ShortcutHint` without requiring `InputAction`, plus automatic `Esc`/`B` modal dismissal hints (hidden on touch, keyboard-only hints hidden on ten-foot TVs).
- Publish top and bottom `UI.Composition` HUD band reservations so `app.presentToast` avoids overlapping portrait phone HUD bars, and activate ten-foot scaling on TV-sized (`>=1280x720`) gamepad sessions with typography legibility floors (`>=14px` near, `>=24px` ten-foot).
- Add `Facet.themes.quick`, `Facet.present`, callable `Facet.host`, reactive `actions` on `Dialog`/`Sheet`/`Callout`, string/table `app.presentToast` shorthand, writable-cell `UI.Dialog`, getter `UI.Popover.source`, reactive cell children in stacks/overlays, safe empty `UI.Label` titles, and automatic `reveal = false` for interactive compact `UI.Region` forms.
- Repin Compose to `v0.8.10` and Verify to `v0.18.1`, trim `skills/use-facet/SKILL.md`, add `--single-pass` mode to `facetbench`, and update `eval/latest` with the winning single-pass multi-device evaluation.

# 0.22.17

- Preview linked Designs with sample content for each named slot on each device.

# 0.22.16

- Use `UI.focusSection` with `navigation` to move from a list to its actions and back to the preferred row with a keyboard or gamepad.

# 0.22.15

- Show authored page and tab content in Compose Design previews when PageView and TabView use templates.

# 0.22.14

- When a focus section closes, ask the screen for an available control if the original button became hidden or became unselectable.

# 0.22.13

- Reserve the requested control height for horizontal tabs so large buttons fit inside the bar and clear the page content.

# 0.22.12

- Normalize `UI.Picker` options that supply `id` without `value`, allow a read-only `Compose.formula` on `UI.Sheet.isPresented` when `onPresentedChange` is provided, and allow static `userId` with a fallback `icon` on `UI.Avatar`.
- Deduplicate repeated findings across screens in `Facet.review.screens()` and reduce its default settle wait to `0.25s`.
- Compact the generated `skills/use-facet/SKILL.md` Quick reference, clarify topbar/modal/control contracts and verified fonts, and bundle `vendor/compose/src` in `tools/facet kit` with Studio MCP `save_place` sealing.

# 0.22.11

- Preserve selection on a sibling control when a compact split view changes panes or a modal closes after its opener disappears.

# 0.22.10

- Use `rowLabel(item, key)` to label interactive collection rows as items change or rows are recycled.

# 0.22.9

- Pin Compose `v0.8.8` for faster reactive graphs, motion sweeps and bindings.
- Demand-load native `StyleRule`s and mounted color/text-size tokens in headless `UI.provide`, and skip redundant theme sealing, palette diffing, skin padding, drag hit-testing, world-marker cells and text-layout work.

# 0.22.8

- Bind native color and transparency sequences to a UIGradient in a Design document.

# 0.22.7

- Pin Compose `v0.8.7` so projects can use the same scene reader as the Studio Design plugin.

# 0.22.6

- Compose Design keeps dialogs and sheets inside the preview device. Dialogs
  with authored actions no longer show an extra sample action label.

# 0.22.5

- Pin Compose `v0.8.6` so reordered list rows can be reclaimed on removal while the parent remains mounted.

# 0.22.4

- Pin Compose `v0.8.5` for keyed row updates, smaller subscriptions and clearer mount errors.

# 0.22.3

- Reduce mounted memory for control installers, fallback metrics and native style rules.
- Explain the missing props table when a named control is passed as a child. The consumer guide shows Card glyph names and the touch Sheet close button option.
- Compose Design now accepts icons from the host theme when opening linked source.
  Transparent designs use the selected palette's surface in the preview.
- Icon buttons without a label no longer show the sample label in Design previews.
- NavBar keeps trailing controls inside their viewport when the interface is scaled.

# 0.22.2

- PageView reserves the measured height of its footer so taller buttons and indicator rows fit inside clipped containers.

# 0.22.1

- Each composition zone now tracks its own settled size. Resizing one zone leaves the
  others alone, and arriving regions still use their settled position on the first frame.
- Pins Compose `v0.8.2` for property binding updates.

# 0.22.0

- Facet no longer requires the Compose Design editor. An authoring project supplies it with
  `Facet.designEditor(function() return ComposeDesignEditor end)` or bind's `editor` option.
- `grow` takes a number or a readable; `0` or `nil` adds no flex item. AdaptiveStack, Pagination, VirtualList,
  VirtualGrid and Outline take `grow`, also in Design documents.
- Design documents can set Picker `query`, TextInput `onCommit`, theme-registered icons (`context.theme`), icon tokens
  and `accessibleLabel` on VStack, HStack and ZStack.
- `compose_mount.luau` maps `vendor/compose` to the installed Compose for a headless Lute loader. See
  [Headless Lute loading](docs/reference/api.md#headless-lute-loading).
- Pins Compose `v0.8.1` and Verify `v0.18.0`.
- The `vendor/compose` slot is now the Compose package root: mount Compose's `src` at `vendor/compose/src`. An
  authoring project also mounts `design-editor` there, so the editor uses the same Compose.
- Keep the title and description of a switch or checkbox row in their own
  colours when the row is on. Only the mark shows the state.
- Draw a Button label at its default size when a readable `textSize` is
  empty. A `textSize` that is not a type role or a positive number stops
  with an error that names `textSize`, also when a readable changes to it.

# 0.21.0

- Fix a game that brings its own Compose getting a second copy of Compose's types. Facet's exported Compose
  types (`Facet.Runtime`, `Use`, `Owner`, `Node`, `Value` and the Design types) came from the copy inside Facet, so
  a `Facet.Runtime` did not type-check against the game's Compose APIs, and a bound game also loaded the duplicate
  core. Facet now requires Compose from `vendor/compose` under its own module and no longer tracks a copy there in
  git. A game mounts the Compose that `lute pkg install` installs beside Facet at `vendor/compose`, and Facet and the
  game share one Compose and one set of types. The Roblox model release still bundles the pinned Compose for a
  game that does not bring its own. Mounting: add `"vendor": { "$className": "Folder", "compose": { "$path":
  "<compose>/src" } }` under the Facet node, and use `require(Packages.Facet)` directly; `Facet.Compose` and `Facet.Roblox`
  are the mounted Compose. A game no longer needs `Facet.bind`; it remains for games that call it.
- Facet and its Design library take the 3D Design schema from Compose's `design/roblox-3d-library`, so rendering
  3D Design documents never loads the Design editor.
- Fix `Facet.bind` failing strict type checking with "Code is too complex to typecheck" for a game's own Compose
  modules. `bind` now checks the functions that Facet uses instead of the whole module type.
- Compose is a package dependency at `v0.7.4`, which renders 3D Design documents from `design/roblox-3d-library`
  without the Design editor.
# 0.20.0

- `UI.Text` and `UI.Label` take `grow`, `minWidth` and `maxWidth`. `UI.Button` takes `grow`. VirtualList,
  VirtualGrid and Outline take `maxWidth` and `maxHeight`. `grow` adds a native `UIFlexItem` named `Grow`, as on
  stacks; the limits add a native `UISizeConstraint` named `SizeLimits`. The Design library has these fields, so a
  document expresses a growing child and width limits without hand-built `UIFlexItem` or `UISizeConstraint` kinds,
  and its emitted source carries no `Host` constructor for them.

# 0.19.0

- Fix a game that brings its own Compose and calls `Facet.bind`: it no longer runs two Compose copies. Controls,
  owner bookkeeping, motion codecs, `themes.define` easing checks and the Design library's cells now use only the
  bound modules, and the default `Facet` instance is made only on first use, so a bound game runs no function of
  the bundled copy. Before, a `Toggle` built from a Design document in a bound game failed with
  `value must be boolean` because its cell came from the bundled copy.
- `Facet.bind(Compose, ComposeRoblox, designs?)` takes an optional third argument
  `{ design = ComposeDesign, editor = function() return ComposeDesignEditor end }`. `Facet.design().Design` and the
  Design library then use the game's Design module. Facet calls `editor` only in `Facet.composeDesign` or for a
  Design library with a `host`, so a shipped game does not load the editor. New types: `Facet.DesignModules` and
  `Facet.DesignEditorModule`.
- The bundled Compose is only the default for a game that does not bring its own. A game with its own Compose pins
  it in its own `pkg.luau` and calls `Facet.bind` one time at startup. A Compose release no longer needs a Facet
  release; Facet updates its bundled copy only when Facet itself needs a newer Compose.
- The default `Facet` table is now a frozen read-only view. Field access and `for key, value in Facet` work as
  before; `pairs(Facet)` and `rawget(Facet, key)` no longer see its fields.

# 0.18.2

- Facet bundles Compose `v0.7.2`. A frame whose listener yields, such as a mesh loading in a running game, no longer loses its place when a later frame runs, which raised errors while disposing owners.

# 0.18.1

- Facet bundles Compose `v0.7.1`. A 3D design part can be unanchored, so a rig's joints move its limbs.

# 0.18.0

- Facet bundles Compose `v0.7.0`. A 3D design can be an animated rig: `Motor6D` joins two parts at design frames, and `AnimationController` comes with its `Animator`.

# 0.17.1

- Facet bundles Compose `v0.6.1`. A 3D design `MeshPart` keeps its texture after its mesh loads in a running game.

# 0.17.0

- Facet bundles Compose `v0.6.0`. A 3D design `MeshPart` loads its mesh in a running game through the design
  environment, and Compose ships its own `compose_boundaries` lint rule.

# 0.16.0

- Add the optional Lute lint rule `checks/lint-rules/facet_boundaries.luau` under the package root. Add it to
  Lute's `rulepaths` to flag a fresh `Facet.bind`, `Facet.app`, `Facet.controls` with explicit options, and manual
  `SelectedObject` or `NextSelection*` writes in consumer components. Findings carry the `facet-bind`, `facet-app`,
  `facet-controls` or `focus` category.
- `Facet.review` reports `floating-button` for a shown interactive element with no plate or backing behind it.
  Screens that passed before can report it.
- `Facet.themes.define` names the mistake when a palette's `extra` table sits inside `colors`.
- In `Facet.composeDesign`, a Design `Text` node that sets only `textSize` no longer also gets the default `body`
  role, and each kind builds inside the workspace controls, so `Facet.controls(runtime)` there reads the selected
  theme.

# 0.15.1

- Facet bundles Compose `v0.5.1`. `Design.assets.library` now removes a property whose asset is not delivered yet,
  so a 3D part keeps its placeholder instead of drawing an empty mesh.

# 0.15.0

- Facet bundles Compose `v0.5.0`. Its `Design.assets` lets a design name content by `asset:<semantic-id>`, list
  what a design needs for a generator, and resolve the IDs from a delivery manifest when the design renders. The
  Compose Design plugin opens a game kit marked with the `ComposeDesignKit` attribute before a package kit.

# 0.14.1

- `Facet.composeDesign` opens a game's own Design kinds and tokens. Pass `extension` and `tokens` to build the
  library with them, `resolveToken` to resolve linked tokens on the canvas, and `tokenPaths` to list them in the
  inspector. `registry` and `samples` are optional: a workspace without a registry opens any named Design.

# 0.14.0

- Generated Design modules stay unchanged under a formatter that sorts requires. The bundled Compose `v0.4.0`
  writes adjacent `require` declarations in the module header sorted by name, and adjacent `game:GetService`
  declarations the same way. A sequence step that sets a state value has one field on each line.
- Regenerate each generated Design module once when `lute run tools/facet design check <module>` reports that
  the emitted source differs. Then remove the generated modules from the formatter's exclusions. A module whose
  header declarations are already in name order does not change.
- Show new content in a live `Facet.app` screen styled, wrapped and measured on its first frame.
- Keep a zone still while a Composition region enters, and show an arriving region at the settled place of its zone.
- The package bundles Compose `v0.4.0` and uses Verify `v0.15.0` for tests.

# 0.13.4

- Keep a wrapping stack at a stable size under a UIScale, including when only one child is visible.

# 0.13.3

- Keep custom Button children in place when the busy dots appear or disappear.

# 0.13.2

- Keep end-aligned content in a hugging ZStack at a stable position across frames.

# 0.13.1

- Ship the exact Compose license as both a text file and a ModuleScript in the vendored source.

# 0.13.0

- Pass an app directly to `Facet.host(app)` or a `GuiObject` directly to
  `UI.Popover.source`. Existing runtime and source forms still work.
- Drive `UI.Sheet.isPresented` with a read-only formula or getter and
  handle dismissal in `onPresentedChange`. Writable cells still work.
- Callouts scale their width on ten-foot displays. When a Region switches
  to its compact form, a callout anchored in Form1 can follow Form2.
- The use-facet quick reference corrects the host example and clarifies
  control options, card badges and compact Region behavior.
- The package bundles Compose `v0.3.2` and uses Verify `v0.11.0` for tests.
  Contributors can reproduce both dependencies from release tags.

# 0.12.1

The first tagged Facet release pins Compose `v0.3.0`. Compose errors include
more structured details and point to the current API reference.

# Current package

Facet is a `lute pkg` package: `pkg.luau` names it, and consumers install it
with `lute pkg install --vendor` on Lute `1.0.1-nightly.20261120` or newer.
Compose and Verify are development dependencies locked in `pkg.lock.luau`.
`lute run tools/facet sync compose` copies the installed Compose into
`src/vendor/compose`, which the shipped library still requires relatively;
Verify is no longer vendored and tests reach it through the `@verify` alias.
Compose moves to `fe52814`, whose shipped source matches `2694de7`.

The Lute package now vendors only the library. `pkg.luau` sets
`content_root = "src"`, so `lute pkg install --vendor` copies the contents of
`src/` into `.lpm/facet@<commit>`: consumers require `@facet` instead of
`@facet/src`, and map `.lpm/facet@<commit>` in Rojo. The package previously
copied `docs/`, `tools/` and `skills/` too. On Windows without long paths, a
file under `skills/` passed the 260-character path limit inside Loom's store,
so the install stopped before it reached `src/` (#588). Keeping the old layout
and shortening those file names was rejected: any long name added later would
break Windows installs again, and the library root still would not be the
package root.

Keys and modifiers move off `UserInputService` polling where the engine allows
it (PR B1).  The engine ignores a key that is already held when an InputContext
or InputAction becomes enabled, and releases a held action when it is disabled
(Studio 0.749, 2026-12-07), so `ctx.action` no longer polls `IsKeyDown` /
`IsGamepadButtonDown` for a stale hold.  Bindings do not change: Tab and Escape
stay on the action, and an action that binds them still presses once when both
its InputAction and the reserved dispatcher see the press.  Native selection
navigation consumes arrows, Return, W/A/S/D, the D-pad, the stick, ButtonA and
ButtonR2 before IAS, so `capture`, the slider landing guard and stick and the scroller's arrow
repair take those keys from `selection_keys`, the one module that subscribes to
`UserInputService` events and reads its held keys and stick for a selected
control.  `ctx.modifiers.of` reads Shift, Control, Meta and Alt from the
activating InputObject or, without one, from the keyboard through
`selection_keys`; Shift+Return, Shift-range and Ctrl/Meta-toggle selection and the
modified click in a table editor use it.  The Windows key (Super) no longer
toggles collection selection or suppresses Tab and Escape, because no
`ModifierKey` names it.  The reserved dispatcher passes its InputObject to the
handler and reads Ctrl, Alt and Meta from it.

Pointer input moves off `UserInputService` for presses that begin on a control,
and selection takes no input from it (PR B2).  `FacetPointer` is one non-sinking
InputContext per runtime at priority 1000000 that gives the mouse and touch
positions and mouse presses that begin on the world; it carries no wheel,
because an input action gives the wheel only as a rate, so the amount of a notch
or a fractional trackpad delta cannot be recovered.  It is inert in a plugin
host and without a context parent.  `pointer_follow` follows a press that began
on a control through its own InputObject (touch `Position` and `UserInputState`;
a mouse press ends through `UserInputState` and moves through `FacetPointer`),
so drag and drop, row reorder, horizontal fling and input contacts no longer
listen to `UserInputService`.  A press or touch that begins on another control
never reaches an input action, so `outside_press` and `multi_touch` are the
measured fallbacks for presses anywhere, the mouse wheel (with its InputObject
and processed flag), fingers, pan and pinch; a listener removed during a
dispatch is skipped, as a Roblox signal skips a disconnected connection.  Each
shared dispatch calls every listener even when one fails, and reports the
failure afterwards with its traceback.  An activation mark clears when its
InputObject begins again (the engine reuses the MouseButton1 and MouseButton2
InputObjects), on every press as before (now through `outside_press`), and at a
drag source's own press when an earlier press left it.  Selection: Tab steps
once per press whether the reserved dispatcher, `FacetTraversal`'s action or
both see it, with Shift read from the Tab InputObject on the dispatcher route; a
passive responder engages or resigns on a press through `outside_press`;
`resignOnActivate` resigns on the selected button's `Activated` with ButtonA (it
fires on release, with click count 0); the D-pad still enters through
`selection_keys`, and the stick through `FacetEntry`.  Difference: a selected
button that does not fire `Activated` no longer resigns on A.

A followed touch moves and ends through `multi_touch` (UserInputService
`InputChanged` / `InputEnded` for its own InputObject), as before the pointer
conversion, as well as through the InputObject's own `Position` and
`UserInputState` changes, each move and the end delivered once.  A touch that
begins inside a scrolling frame belongs to the engine, and its InputObject is
not known to report movement there: on a phone a one-finger drag on a ZoomView
did not follow the finger until the lift.  Mouse follows are unchanged.

Gestures that start on a control no longer listen to UserInputService.  A
calendar range drag, a RadialMenu aim, a NumberInput scrub, a row-action
press and nested scroll chaining now follow the InputObject that the
control's own `InputBegan` delivered, with mouse movement from the
`FacetPointer` input context.  A scroll chain still starts from a touch's
begin anywhere, now through the `multi_touch` fallback (a touch inside a
ScrollingFrame never reaches the input actions), with the same hit test as
before: one shared listener per service and no listener per descendant.
Where `FacetPointer` cannot run (a plugin
widget, or a host with no player and no `inputParent`), mouse movement for
these presses still comes from UserInputService, as before.  Changes that a
player can see:

- A calendar range drag follows only the finger that started it.  Another
  finger no longer moves or ends it.  A RadialMenu and scroll chaining follow
  only their own touch too.
- Escape does not cancel a NumberInput scrub while Ctrl, Alt or Meta is held,
  or while the Roblox menu is open.  ButtonB still cancels it, and one press
  still also resigns an engaged responder.
- When a field with `selectOnFocus` gets focus from the keyboard or a gamepad
  before it has ever been clicked, the selection now lands one frame later.

A RadialMenu's hover and hold label is drawn on its plate again.  The name of
an icon-only item showed as an empty tooltip plate: the plate was a child of the
panel at ZIndex 105 and the name a child of the list header, whose own ZIndex is
1, so under sibling ordering the plate covered the name.  The plate is now in
the list header with the name, beneath it.

The camera rig, world drags and ZoomView take pointer input without
`UserInputService` routes of their own (PR B4).  A world press, its
movement and its release come from `FacetPointer`; a press that the engine
marks processed never reaches an input action, so `outside_press` carries
it, and each press has one route.  An input action gets the wheel only as
a rate, without the frame time that recovers its amount, so the camera
takes every notch from `outside_press.wheel` and zooms by its
`Position.Z`, fractional deltas included, as before.  The camera still
halts and waits for release on a press over UI, and halts on a notch over
a control, and it hit-tests hover only while it has motion to halt; a
world drag can still start from a processed press at the detector's
`DragStart`, which now finds the held press through `Pointer.held`.  A
press on a world drag's hit area or on a ZoomView is followed through its
own InputObject with `pointer_follow`, which also takes a touch's movement
and end from `multi_touch`.  ZoomView starts a press from the view's own
`InputBegan` and, for a press over its content, from one shared
`outside_press` listener, as main did from UserInputService: no listener
per descendant.  It takes the wheel from the view's `InputBegan` and
`InputChanged`, with Ctrl and Shift read from the notch.  Touch, pan and pinch stay on `multi_touch`, so a second finger
does not end a world touch drag.  Where `FacetPointer` is inert (no
context parent, plugin host), mouse presses, movement and the wheel come
from `outside_press` as before; `Pointer.live` says which, and
`outside_press.wheel` now passes the notch and its processed flag.
Differences: the camera judges hover over UI by a hit test on its input
root, so movement over the CoreGui top bar no longer halts it; a ZoomView holds its page only after
the mouse first moves, not from mount; and in a plugin host a ZoomView now
pans and zooms with the wheel over it.

Card, ComboBox, Popover and Callout take "press outside" from the shared
`outside_press` fallback, and touch clearance tracks fingers per scope through
`multi_touch.track`, which replaces `multi_touch.free`.  Unchanged: the phases,
the input types, the processed rule (only the callout ignores processed
presses), the popover's 24 px touch margin applied at release, what counts as
inside, when listeners are subscribed, and the clearance timing.  Differences:
order among outside-press listeners on one press is now their subscription
order; the callout stays on the fallback rather than an input action, because
the engine's processed flag is the rule an input action cannot reproduce.

The gate has an `input-routes` producer (PR B6).  It fails when code in `src`
connects a `UserInputService` input event, polls its input state or binds a
`ContextActionService` action outside the measured fallbacks
(`reserved_keys`, `selection_keys`, `outside_press`, `multi_touch` and the
`PreferredInput` filter), when a fallback uses a member more often than its
row allows, and when a row allows more than the module uses.  The
architecture guide's "Input routes" section lists each fallback with what was
measured.

An empty region no longer keeps its corner from the full row.  When the top
zone stacks under its corners, a corner zone gets the row's width only once its
regions are at their last form; a region whose content measured zero counted as
able to step down, so on a portrait phone a 166-pixel corner region was held to
a third of the screen and warned that it did not fit, though nothing moved.  A
region that measures zero now counts as settled.  The same rule now applies when
the top center measures its room between the corners: an empty corner region no
longer gives the top center a lane that the corners do not leave, so a top region
steps down instead of overlapping a corner.

A Region now takes part in layout only while its native `Visible` is not false.
`Visible` can be a boolean, a cell or a function.  While it is false, the region
is hidden, takes no room, claims no zone and gives no fit warning, so one
Composition can show a region in one mode of a screen only.  Facet still hides
the region while it gives way or yields its zone, also when `Visible` is true.
Before, an authored `Visible` replaced those rules, and a hidden region still
took part in layout and warnings.

Facet now puts every InputContext that it makes in one client folder,
`ReplicatedStorage.FacetInput`, when the host is a running client (it has a
`Players.LocalPlayer`).  Before, the contexts were children of the control's
ScreenGui or of the `PlayerGui`, inside the Player.  Under Server Authority the
engine sends the state of a context inside a Player to the server as that
player's input.  The server does not know a context that the client made, so it
logged "Unknown action nil" about once a frame while a bound key was held.
A context outside the Player is local input: it fires, it sinks contexts of
lower priority (also the ones that the server made inside the Player), and it
sends nothing to the server.  This replaces the earlier statement in this file
that the server owns every InputAction under Server Authority.  The server owns
only the ones inside a Player.

- `inputParent` still wins when you set it, except when it is inside the
  Player.  Then Facet uses `FacetInput`, without a warning.  When an
  `inputParent` moves into or out of the Player later, the contexts move with
  that choice.  A host without a `LocalPlayer` (a plugin or Edit mode) keeps
  the earlier parent, so Facet never adds an instance to the place.
  CameraRig uses `FacetInput` in a running client and its `inputRoot`
  elsewhere.
- An action is live only while its control is inside a LayerCollector, in the
  DataModel, and visible, interactable and enabled.  When a ScreenGui is
  destroyed outside Compose (`ResetOnSpawn`, a cleared `PlayerGui`), its
  contexts become disabled and leave `FacetInput`.
- `FacetEntry` (left stick, `Direction2D`, priority 30, no sink) and
  `FacetResponderCancel` (a `Cancel` action on ButtonB, priority 30, no sink,
  enabled while the responder is engaged) are input contexts again.  Facet
  no longer reads the stick from `UserInputService.InputChanged` or B from
  `UserInputService.InputBegan` for these.  The engine does not send Escape
  to input actions, so Escape resigns the responder through Facet's Tab and
  Escape dispatch at the same priority, without sink.
- The responder cancel has the lowest priority and does not sink.  A control
  whose B or Escape action sinks (a text edit, a modal Back, a slider) takes
  the press, and the responder stays engaged.  Before, B resigned the
  responder also then.  The NumberInput scrub still cancels on B or Escape
  without an action that sinks, so a press during a scrub also resigns the
  responder, as it did before.  A focused text field or date field does not
  resign it: a key that starts while a TextBox has focus does not reach input
  actions, and Facet's Escape dispatch skips the responder then.

An `icon` can be an emoji or a short symbol, such as `"🏁"` or `"★"`.  Facet draws
it as text in the icon box, in the `Glyph` TextLabel that theme font glyphs use.
Before, `icon` refused it and the control showed the error placeholder.  This
applies to every control that draws an icon through Facet, and to `UI.Label`.
A name that is not a theme icon, an `rbx` asset, an emoji or a symbol of up to
eight characters still stops with an error that names these choices.

The Button reference now shows how to put a full-colour picture on a Button:
return `UI.AsyncImage` with a `placeholder` from `glyph`.  Facet does not tint
it, and the placeholder shows while the image loads and when the load fails.

Button `shortcutHint` and ShortcutHint `action` now also take a cell or a
function that gives an InputAction or nil.  The hint follows the current
action, its `Enabled` and its `PreferredBinding`, and takes no space while the
value is nil.  An action that replicates after the HUD is built now shows its
key without a rebuild.  A fixed InputAction works as before.

A top bar region that can drop now moves below the strip whole before it
becomes its badge. Before, a `mayDrop` region in a strip without room became
a 28-pixel "…" badge at once, so menu buttons disappeared on a 402-pixel phone
that had room for them under the strip, while a narrower phone showed them.
The badge now appears only when the region does not fit below the strip
either, and it stays in the strip.

Corner zones no longer start one gap low when the Composition has a leading
or trailing top bar region. The empty landing frame of that region took a
row in the `topLeft` or `topRight` zone, so the zone content sat one gap
lower than the layout assumed, and a `left` or `right` region below it
touched it. The landing frame is now hidden until a region lands in it.
Corner content in such a HUD moves up by one gap.

An option name that another control uses for the same thing is now repaired
or named. `title` or `text` where a control takes `label`, and `tone` or
`severity` where it takes `status` (and the reverse cases), give
`unknown option 'title'. Did you mean 'label'?` in a strict build. In a live
client Facet uses the value as that option and reports the name, so the
control shows its content. Before, `UI.Badge { title = ... }` failed with
"Badge requires meaningful text" and showed a red placeholder in Play.

Top bar regions now line up with the Roblox buttons on phones where Roblox
draws its top bar smaller. The Composition strip scales by
`TopbarInset.Height / 58`. Before, it assumed 44-pixel buttons in a 58-pixel
band, so on an iPhone in portrait the regions sat about 4 points high and
looked larger than the Roblox buttons. On a console, the 87-pixel band and
the ten-foot controls now meet: top bar regions stay in the strip, where
before every 66-pixel control was too tall for it and moved to the `top`
zone. With a 58-pixel band and no ten-foot scale nothing changes.

PageView overlay dots no longer cover page content. With
`indicatorPlacement = "overlay"`, page content stays in a clipped area that
ends above the dot row, and a PageView with `AutomaticSize = Y` adds the row
height to its tallest page. `indicatorInset = false` keeps the earlier full-bleed behavior.
A page whose content is taller than its room prints one warning, and the
audit reports text under a dot as `page-indicator-overlap`. Before, the dots
sat on the last row of a full page, and a page that did not fit was cut off
without a message.

A theme can set the margin of a centered Sheet. `controls.sheet.edgeMargin`
is the margin from each edge of the safe area, and
`controls.sheet.shortEdgeMargin` is the margin above and below when the safe
area is less than 600 pixels tall. Without them the margins stay `space.m`
and `space.s`. With `edgeMargin = 0` a centered Sheet fills a phone screen,
and the short margin follows a smaller `edgeMargin` unless the theme sets it.
`define` refuses a value that is not a number of 0 or more. Before, no theme
value controlled the margin, and a phone lost twice `space.m` of width.

The `raised` look gives the controls a short shadow (3 pixels of lift) in
place of the shadow of the panels. Before, a padded stack that held a Button
grew 48 pixels to hold that shadow, so a row under `raised` was 108 pixels
high; it is now 78. `depth = { controls = true }` beside the look gives the
controls the shadow of the panels again. A `lift` stated beside `raised` or
`hard` scales the control shadow of the look with it, so `lift = 0` leaves
the controls with no shadow.

A finish with a line on the controls draws no line around a switch row or
a checkbox row. Before, the line ran around the label and covered its last
letter.

A palette stated with a `name` and no `colors` takes the colors and the
`extra` roles of the base palette with that name, so
`themes = { { name = "Dark" }, { name = "Light" } }` keeps both Neutral
palettes. Before, such a palette read the Neutral Dark colors whatever its
name, and `define` raised an error for it when the definition had a finish.

`UI.Card` accepts `plate`, as a panel stack does: the Card takes the line
and the shadow of a plate that the theme names, also when it has
`onActivate`. A disabled plate has a faint line. Before, an author
who wanted the rows of a shop in a second panel style built each row from
a stack, and lost the picture, the inline action and the row height of a
row Card.

A Card with no picture has one line when the theme draws a line on its
panels or its controls. Before, the Card and its body each had the line,
so the Card showed two.

A theme can name plates: `finish.plates = { row = { edge = { width = 2 },
depth = { lift = 4 } } }`, and a VStack or an HStack with `surface = "panel"`
takes one with `plate = "row"`. Before, every panel had the one line and the
one shadow of the theme, so the rows in a panel could not have a thinner
line and a shorter shadow than the panel. `depth.controls` accepts `side`
and `shade`: with a `shade`, the shadow of a control takes the fill of that
control, made darker, so each Button has a lower edge in its own color. The
controls can have that shadow on a theme whose panels have none. A stated
`controls` table beside a look keeps the values of the look that it does
not state.

A theme can take its edge and depth from a named look and its motion from a
named feel: `finish = { look = "raised" }` and `motion = { feel = "calm" }`.
The looks are `flat`, `raised`, `glow` and `hard`; the feels are `calm`,
`crisp` and `lively`. A stated value replaces the value of the name. An
author who cannot see the result chose shadows and glows too faint to show;
the names carry values that show. The words-only direction card now names
the look, the feel and an icon or a glyph for each thing.

A finish reads a role that the palette of the theme does not state, such as
`hairline`, from the base palette. Before, `define` failed for a palette with
only the main colors.

`UI.Pagination` has a `step` form for a short set, such as the cars of a
garage: Previous, a label and Next in a row that has its own width, so it
fits a HUD Region. A `label` function gives the text of the label for a
page. Before, an author built this row from two Buttons and a Text.

The "…" control of a `left` or `right` column zone moves clear of a wide
centre zone of its row: below a `top` zone, and above a `center` or `bottom`
zone. It stays beside its zone when the new place is off the screen or over
another zone of its column. A zone whose regions cannot drop has no
`ZoneReveal` control until a Region first collapses into it.

Facet Neutral has larger type: caption 16, label 17, body 18, heading 22,
title 26, strong 18 and numeral 20, with a minimum text size of 16. A theme
that keeps the Neutral minimum gets its smaller sizes raised to 16. Before,
text on a desktop screen was small beside a hand-built UI. A theme can set
`controls.typography.minimumSize` as low as 14 to keep smaller sizes.

When one zone of a Composition still covers another zone after every Region
is at its last form, a Region of those zones now hides behind the "…"
control of its zone, where the player can open it. The Region with the
highest rank number goes first. Before, the regions stayed over each other.
A Region with `reveal = false` stays in view, and so does a Region that is
only too large for its lane or the screen. The fit warning and `FacetUnfit`
still name each Region that does not fit. Every zone that has a Region with `reveal` now has a
hidden "…" control ready.

A hugging Region form keeps a child with `UI.fill()` at its natural size.
Before, three filled Buttons in a hugging row collapsed to their minimum
width and their labels ran over each other, because the Region takes its
size from the form and the filled children then shrank to that size.

A row Card with `reveal = "always"` shows its actions at the trailing end of
the row while the title keeps 120 pixels of room. Before, each row had a
full-width button below it.

A centered Sheet on a screen less than 600 pixels tall keeps a `space.s`
margin above and below. Before, the `space.m` margin took 16 more pixels
from a phone in landscape.

A live build recovers from three option mistakes that replaced the control
with an error label before. It ignores an unknown option. It gives a stack
whose `surface` is not one of `surface`, `panel` or `pane` the `panel`
surface. It puts a `Compose.show`, `switch` or `keyed` child of a Region in a
form of its own. Each recovery is reported through `onError`, or as an error
in the output. A strict build, which tests and Studio Edit use, still rejects
all three. An author who cannot run the game often makes these mistakes, and
one of them removed a whole HUD or every row of a list.

On a short screen in landscape, the art of a stacked Card is a band no taller
than a quarter of its width. Before, the art of a wide Card filled a phone
panel and its title and action were below the fold.

A Region form that is a hugging row does not wrap. Before, `wrap = true` on an
HStack with no width put each child on a line of its own, because a row that
hugs has no width to wrap at, and a hotbar became a column over the play area.
A row form with a width still wraps.

A Slider row shows `row.icon` on the title line, before the title, and the
track on its own line at the full width of the row. Before, the icon was in a
column of its own, centred between the title and the track.

A `Composition` does not move a `top` or `bottom` zone beside its corners to
a place that is off the screen; it reports the regions that do not fit. A
`Grid` with automatic cell height ignores a hidden child, measures with the
layout unit of the grid, and releases its connections to a removed child.
`minCellWidth` counts columns in the width inside the Grid's padding. A Card
with `image` and `glyph` shows the image only. The theme contrast repair
tries both white and black and keeps the nearest color that passes.

A `topbar` region form that shows text with no surface and no Button gets a
panel plate. Before, a currency or a timer in the strip was bare text over the
world, and it was small and hard to read on a bright scene. A form with its
own `surface` keeps it. In the other zones, a Text with no plate under it
gets an outline in the surface color. `plate = false` on a Region keeps its
text bare in either case.

The strip of a HUD `Composition` sits under a modal's scrim. Before, the
strip's ScreenGui had the display order of its host, the engine drew it above
the scrim, and its buttons stayed bright while a Sheet was open.

A `center` Sheet with `automatic` width narrows to content that does not fill
it, down to the `narrow` width. Before, a body with a fixed width sat at the
start edge of a wider panel and left the rest empty. A body with
`width = "fill"` keeps the full width.

Breaking: a passive Toast hugs its content by default. `width = "fill"` gives
the former full-width row. Before, a short message such as "+10 coins" spanned
the screen.

A `Grid` that sets no `cellHeight` and no `aspectRatio` gives each cell the
height of its tallest Card or hugging stack, and at least the height of a
control. Before, the cells had the height of a control, and taller children
overlapped each other and the parts around the grid. A grid of Buttons keeps
the height of a control.

A `Grid` turns off the horizontal hug of each child, so a child is as wide
as its cell. Before, a hugging stack with a child that fills its width grew
past the cell by its padding, and its content went past its plate.

`UI.Card` has the new option `glyph`: a Facet icon name or an emoji. The Card
draws it in the art frame at 75 percent of the frame height, and the frame of
a glyph card is `4/3` by default. Use it for an item that has no art.

`UI.Card` has the new option `layout`. With `layout = "row"`, the art is a
square of the control height at the start of the title and the caption, and
the card is as short as a list row. The default, `stack`, keeps the art above
the text.

`UI.Grid` has the new option `minCellWidth`. The grid shows as many columns
as fit at that width or more, and `columns` becomes optional and is the most
columns. Use it for item tiles in a panel of unknown width.

A Card in a box taller than its content keeps its plate and its place on
hover. Before, in a Grid cell or a stretched row, the plate became as small
as the content and the content moved to the middle of the box.

`Facet.themes.define` repairs a text color whose contrast on its ground is
below 4.5:1: it moves the color toward white or black until the pair passes,
and `report.advice` names the color. Before, one such pair rejected the whole
theme, and a game that did not read the report showed the neutral theme.

When a top corner zone at its last form is over the touch controls, or the
`topLeft` and `topRight` zones are too wide for one row, and no region can
give way, the `top` zone moves below the corners and the corners share the
row. There, a narrow `top` zone sits at the left edge below `topLeft`, not in
the center of the play area. When the corners are still too wide, the
`topRight` zone moves below the `topLeft` zone. Before, the two corners drew
over each other on a portrait phone, and a tall corner form drew over the
touch controls.

With the `top` or `bottom` zone below or above its corners, a corner region
at its last form now uses the room that the other corner leaves in the row.
Before, it was held to one third of the width and the composition reported
that it did not fit, although it was drawn with room to spare.

A `Composition` that is a direct child of a `Screen` now reaches past the
bottom padding that the Screen adds for the touch controls. The Composition
clears each touch control in its own column. Before, the Screen held the
whole HUD above the highest touch control, so a game with action buttons
around Jump had a HUD area less than 100 pixels high on a phone in
landscape, and the regions that did not fit drew over the play area.

A `center` row region does not go over a wider side zone that cannot step
down, drop or land. Before, the row kept its lane width and three wide
Buttons at `topRight` covered a short region at `top` on a phone.

The new recipe `Tasks.shortcut` makes an InputAction with a key and a gamepad
button for a HUD Button and shows it with `shortcutHint`.

The new recipe `Tasks.inventory` shows a bag and a small shop in a Sheet:
a segmented Picker, a Grid of Cards with a picture for each item, and the
action on the Card.

Breaking: UI.Text refuses the native `TextXAlignment` and `TextDirection`.
Use `textAlign` and `direction`. `textAlign = "start"` and `"end"` now follow
the text direction. With `direction = "rtl"`, `start` is the right edge. With
`direction = "auto"` or no `direction`, the first strong character of the
text sets the direction, as the engine does for `TextDirection.Auto`. Before,
`start` was always the left edge, and right-to-left text with `start` sat at
the wrong edge. The engine does not mirror `TextXAlignment` for right-to-left
text. A Timer takes `textAlign` and `direction`. Timer and Typewriter pass
their native properties to Text, so they refuse `TextXAlignment` and
`TextDirection` too. To update, replace `TextXAlignment =
Enum.TextXAlignment.Left`, `Center` and `Right` on UI.Text with `textAlign =
"start"`, `"center"` and `"end"`.

A panel stack takes `tail`, so a speech bubble or a label that points at a
thing on the screen needs no art of its own. `tail = "bottom"` or
`tail = { side = "bottom", at = 0.3 }` draws the tail that Callout and
Popover use, with one outline around the plate and the tail.

A ZStack with `alignH` or `alignV` places its children in its own box when
that box is larger than its largest child. Before, a ZStack that had a native
`Size` and no `width` or `height` placed its children as if it hugged them,
so a centred child sat at the top-left corner of the box.

A Stepper keeps the shadows of its keys inside its own box. Before, a theme
with `finish.depth.controls = true` drew the key shadows below the Stepper,
and the part under it in a stack touched them.

`cut-at-edge` also reports a plate that the edge of the screen cuts, when its
text is still on the screen. A row that wraps its last parts onto a line
below the room is the usual cause, and the fix text now names it.

A one-line Text that is wider than its room shrinks to fit, with a `UIScale`
named `TextFit`, down to 70 percent of its size and never below 10 pixels.
Its room is its own width when it fills a stack, and the box of an aligned
ZStack when it hugs there. Before, the text ran past its box (blackjack card
spots on a phone in landscape). A text that does not fit at the floor still
runs past, and `escaped-text` reports it. A filling text reads the engine's
`TextBounds` after layout and widens its `Size` by the inverse of the scale,
so its box stays the width of its room. `truncate`, a native
`TextTruncate`, `wrap`, `lines` and a fitted `textSize` keep their own
behavior, and a text size above the player's default is never reduced.

A one-line Text in an aligned ZStack takes `alignH` as its text alignment,
as one in a vertical stack takes the stack's alignment, unless it sets
`textAlign`.

A VStack or HStack with a positive `gap` keeps the hard part (offset and
spread) of its children's shadows inside the gap, in a theme that draws plate
or control shadows, so a gap of 4 between two lifted Buttons leaves 4 pixels
between their shadows. A gap of 0 or less is not changed.

`escaped-text` also measures a text against an outlined box, a box with a
visible stroke and no fill, and reports it even when a larger plate under
the box still holds the text.

`Facet.review` measures the parts from the top of the screen. Before, it read
their positions below the engine GUI inset (58 pixels for the top bar) and
compared them with the full height of the screen, so a part that the bottom
edge cut by less than the inset had no finding. This applied to every rule
that compares a part with an edge of the screen, such as `cut-at-edge`,
`offscreen-text` and `touch-control-overlap`.

`UI.Toast` and `app.presentToast` accept `reading`, a readable
`Facet.ToastReading` record with `duration` and optional `readFloor`.
A new record restarts reading time without requeueing the row. Waiting time
does not count, and the existing pause setting applies to each period.
`onPresentedChange` receives the dismissal reason as its second argument.
`app.presentToast` exposes the same controlled presentation options.
The Toast page in Facet Lab exercises host resizing and controlled continuation.

A HUD `Composition` reserves room for the Roblox touch controls only under the
zones that they cover. Before, the space above the highest control was taken
from the whole width of the screen: on a phone in landscape the thumbstick's
touch area left the HUD a band about 90 pixels tall, and regions on the other
side overlapped. Facet now finds the thumbstick art that the current
PlayerModule draws with Frames, and a side region (`left` or `right`) moves
down below the corner region above it when the center does not fit, in place
of overlapping it. The reference phone check behind `FacetUnfit` and
`composition-unfit` now includes the default stick and jump controls.

A number for `width`, `height`, `padding` or `gap` on a stack, and for the
size of `UI.Image`, follows the theme scale: it grows by 1.5 at ten feet and
with the resolution factor on large displays, as text and controls do. Before,
a panel with `width = 220` stayed 220 pixels on a console while its text grew.
A readable, such as `env.scaled(220)`, is used as it is, so code that already
scales its lengths keeps its size.

A `Sheet` with `placement = "center"` keeps `space.m` clear of every screen
edge, as `Dialog` does. Before, on a phone in portrait it ran from edge to
edge.

A HUD `Composition` reserves the columns around the resting art of the
dynamic thumbstick, and as far as the stick travels to either side, in place
of the whole width of its touch frame. In landscape the current PlayerModule
draws that frame across the left 40 percent of the screen, and a region at
the bottom center rose above the stick. In portrait the frame is the full
width, and every bottom region did. Facet reads the resting art when the HUD mounts
and follows it only while no finger is down, after it has seen a finger lift,
so a HUD that mounts during a drag does not follow the drag.

A finish `sheen` is a wash over an opaque plate. Before, the sheen was
the plate's own transparency, so the top of each plate showed the world
through it and the hidden half of a Popover tail showed inside the plate.
Each end of the wash is exact on dark and light palettes: the plate takes the
lighter of the washed top and the fill in each channel, and the gradient
darkens toward the other. A Popover tail matches the plate where it joins it:
the washed top on the top edge, the fill on the bottom edge and the middle
tone on a side.

`Facet.review` reports `duplicate-close` (medium): a Close, Done or Cancel
button in the content of a Sheet, Dialog or Popover that already shows its own
Close in the header. The use-facet skill says not to add one.

`Facet.review` reports two HUD findings, both `medium`. `worded-command`: a
Button in a Composition region spells out a standard command or a known
destination, such as Settings, Shop or Lifetime Stats, in place of its icon.
A Button that already shows its icon is told to drop the label.
`top-row-stacked`: the top-center regions sit below a corner region,
because the top row has no room. Both fixes name `zone = "topbar"`.

A HUD `Composition` keeps the room of the Roblox touch controls while a Facet
overlay holds them off. Before, opening a Popover, Sheet or Dialog turned the
controls off, the HUD moved into their room, and a region could change form
under the overlay. A region's reveal Popover then closed as it opened, since
the region now fit at its richest form. While the hold lasts, Facet keeps
measuring the controls as the game last showed them, so a rotation, a rebuilt
Jump button or a HUD that mounts under the overlay still clears them.

A theme with a `finish` edge draws the edge of a Popover or Menu with a tail
as one line around the plate and the tail. Before, the plate kept its own
stroke in the edge color and the tail had a thin outline of its own, so the
tail looked separate. The Popover that shows a HUD region's richest form has
no Close button; a tap outside, `B` or Escape closes it.

Text at ten feet is larger: the smallest type role is at least 28 pixels and
every other role at least 32, so the neutral `body` is 33 pixels on a console.
Before, the floors were 24 and 28, and captions drew shorter than the 26 pixel
text height that the Xbox Accessibility Guidelines ask for at 1080p.

**Breaking:** a theme whose `contentSecondary` is below 4.5:1 on `surface` or
`surfaceStrong` no longer defines; `themes.define` returns nil and a report with
the error. Before, the theme loaded with a caption that players could not read.
Raise the contrast of that color, or remove it so that Facet derives one.

A `Composition` inside a full-screen frame now gets the TV overscan margins at
ten feet, the part of each margin that its position does not already clear.
Before, only a Composition placed directly in a ScreenGui had them. The phone
reference check of `FacetUnfit` is skipped at ten feet, where its sizes do not
apply.

`themes.define` derives the palette roles that a theme does not state from the
theme's own colors when it states a `surface`: secondary text from `content`,
the control plate and the selected plate from the surfaces and `accent`.
Secondary text aims at 7:1 on both surfaces and keeps the hue of `content`.
Before, these roles came from the neutral palette, so a navy theme had slate
controls and a gray caption below 4.5:1 contrast. The contrast report now checks
`contentSecondary` on `surface` and on `surfaceStrong`, and a pair below 4.5:1
is an error.

Each standard icon name now has a built-in vector glyph. When no theme
package or `icons` map supplies image art for a name, the icon draws as native
Path2D strokes in the theme's icon color. Before, only the names that controls
use for their own parts drew strokes, and a name such as `settings`, `coin` or
`car` showed an empty image. The glyphs need no uploaded asset. Image art in a
theme package still takes precedence.

`Facet.Rule` and `Facet.AuthoredRuleProperties` are removed. They were second
names for `Facet.ThemeRule` and `Facet.ThemeRuleProperties`. Use those names;
the types do not change.

The neutral theme no longer has `metrics.controls.image.defaultSize`. No
control read it, so a theme that set it saw no effect. A theme that still sets
it loads as before.

The reference no longer has nodes for the three themes that declare
`testOnly = true`: `content_alias_test`, `fantasy_parchment_stub` and
`layered_test`. The theme index lists only themes that a game can choose.

The library no longer has the modules `ui/inputs`, `ui/media`, `ui/nav_pages`,
`ui/nav_surfaces` and `ui/travel_geometry`. No control loaded them:
`Facet.controls` loads each control family on first use, and Travel calculates
its arc in `ui/travel`. The public surface and the control behavior do not
change.

The use-facet skill covers a game that already has an interface. The game is
the reference: a request to replace the interface with Facet matches its
screens, controls and words; a request to improve it keeps what makes the
game recognizable and improves inside that language; the user's instruction
can fix or open any part.

`Facet.review` reports the measures of a screen: the largest numeral as a
share of the screen height and against the most common text size, the number
of plates, a typical control, and the strongest control with its place and
size. They end `report.text`, and `report.measures` has the values. An author
puts them against the quantities of a target, with or without a shell.

`finish.edge.controls` takes values of its own. `true` drew the line of the
plates on every Button, so a bright plate edge became as many equal bright
borders as the plate had controls, and the main action was one outline among
them. `edge.controls = { width = 1, transparency = 0.5 }` draws a quieter
line on the controls; a value left out is that of the plates, and the
controls can have a line when the plates have none. `true` with a line of
2 pixels or more gives a `finish.edge.controls` entry in `report.advice`.
The `finish.depth.glow` advice now asks for a look at the specimen instead
of stating that a faint glow never shows.

A Callout whose anchor is in a Composition region stays clear of the other
regions. Its plate was centred on the anchor whatever sat beside it, so on a
short landscape phone a lesson under a top region covered 21 pixels of the
first action button, and the two read as one row. The plate now slides along
its edge, one `space.s` step clear of the other regions and zone marks, as
far as its tail still reaches the anchor; with no clear place it stays where
it was. `overlay_placement.solve` takes the rectangles as `avoid`. A region
that shows its compact mark still suspends the Callout of an anchor inside
it, and the Callout shows again in the popover of the mark.

`Facet.review` reports `covered-control`: a control with a part of its box
under a plate or an image from another part that is drawn above it. A control
under a presented modal, wholly under a part, in a scrolling view or in a
fan is taken as layered on purpose. The snapshot records the layer of each
element and whether a part that is not a button takes input, so parts of two
ScreenGuis are not compared.

Wrapping `UI.Text` that moves into a filling row after it mounts makes its
shrink item under its own owner. The label made the `UIFlexItem` in its
re-fit callback, which runs outside any owner, so Compose raised
`owner/no-active-owner` and the label did not shrink in the row.

A theme StyleSheet keeps its style rules as plain records instead of one
Compose row each, which takes 6 to 33 KiB of Luau heap off each themed screen
in Studio. Rule priorities were already unique, so the order of the rules in
the sheet does not change which rule wins.

An app mount builds its whole ScreenGui inside the app controls. Content that
a returned `show`, `switch` or `keyed` directive built after `component()`
returned ran outside them, so `Facet.controls(runtime)` there made default
controls without the app theme. `app.mount` also takes `{ parent, name,
screen }` for one ScreenGui, so one app can mount a main layer and an overlay
layer, and `app.sheet()` returns the shared StyleSheet for a root that the app
does not mount, such as a SurfaceGui.

The art of a stack `ground` keeps the size of its stack. `UI.Image` binds
its own `Size`, 44 pixels square with no `width` or `height`, and the stack
set the full size once. When the binding ran again, on a console preview, a
change of device or a late first frame, the art went back to 44 pixels in
the corner of the stack. The stack now holds the size.

The edge of a theme's finish is drawn inside the box, and it can reach the
controls. `finish.edge` drew its line outside each panel, and it did not
reach Buttons, so two authors wrote stroke rules on the Button tags by hand.
Those strokes were also outside the box: with a hard shadow they used up the
gap between a Stepper and the action under it, and the two touched. The
line is now inside the box, and `finish.edge.controls = true` draws it on
Buttons and Stepper keys. A theme rule on `::UIStroke` takes
`BorderStrokePosition`, `LineJoinMode` and `ApplyStrokeMode` as names.

`Facet.review` has two new findings. `cut-at-edge` reports a text (high) or
a control (medium) that crosses the edge of the screen, such as a result
plate that is wider than a phone in portrait; `offscreen-text` reports a
text only when more than half of it is outside. `touching-controls`
(medium) reports a control whose stroke or shadow, drawn outside its box,
reaches the control beside it.

An app makes one StyleSheet and shares it. Each `app.mount`, popover and
toast built its own theme StyleSheet inside its ScreenGui, at about 300 KiB of
Luau heap and 1.5 ms each in Studio. The app now makes the sheet on its first
mount, in the `parent` option or the PlayerGui, and each ScreenGui holds only
a StyleLink to it. `app.dispose()` removes the sheet. Code that looked for a
StyleSheet inside an app ScreenGui reads the StyleLink's `StyleSheet` instead.

The theme compile cache now hits on the default theme. The engine types table
was new on each call and the neutral theme was not frozen, so each
StyleSheet compiled every theme rule again and kept its own copy. A
StyleSheet now reuses the compiled rules: in Studio a mount went from about
605 to 297 KiB of Luau heap and from 3.0 to 1.5 ms. `themes.neutralPackage()`
still returns an editable copy. An editable package is cached by its contents,
so two copies with the same values share one compile and an edited copy
compiles again.

A Composition matches the heights of similar regions only. With the default
`rows = "match"`, every region in a row of the `top` or `bottom` zone took
the height of the tallest one, so a lap readout beside a standings list was
stretched to the list, 343 px in one game. A region under half the height
of the tallest now keeps its own height and matches the others of its size.
Readouts of similar heights still read as one row, and `rows = "fit"` is
unchanged.

`Facet.themes.define` says when a stated glow will not be seen. A `finish`
with a glow under 8 px or a strength under 0.4 draws nothing that shows in a
capture, and a theme could state one and stay flat. `report.advice` now has
a `finish.depth.glow` entry for it, and `Themes.finish` lists what an edge
and a glow of each size look like on a screen of 1080 lines.

A NavigationStack holds gameplay only while it is on the screen. In an app
with `suspendGameplay = true`, a stack with a nonempty path suspended play
for as long as the path stayed nonempty, also when the stack was hidden or
when the Sheet that showed it had closed. A game that kept its path between
openings then found its drive input off with no interface open. The hold now
needs the path and a stack that is visible under an enabled ScreenGui, and it
returns when the stack shows again.

A ColorPicker with a stated palette is a palette. With `modes = { "swatches" }`
and `swatches`, a press on a swatch proposed the colour after a conversion to
hue, saturation and brightness and back, so the Color3 that `onChange` got
differed from the palette's in the last bits, and a caller that looked the
colour up in its palette found nothing. The same form also showed the RGB, HSV
and Hex fields, where a player could type a colour outside the palette. A
swatch and a typed hex now propose the exact Color3, and that form has no
fields. It keeps them with `onSaveSwatch`, with `alpha`, with the generated
grid and with any other technique.

A plate's shadow arrives after its content. A theme with a glow puts a
bright shadow under the whole plate, and while a Callout, Sheet or Popover
faded in at the same rate as its shadow, the glow showed through the
half-transparent plate as a lit slab before any text could be read. The
shadow's strength now follows the cube of how much of the plate is shown, so
it is a fiftieth of its strength when the plate is a quarter in and an eighth
at half, and it leaves first on the way out. The resting look is unchanged.

A Composition also sets `FacetUnfit` for a region that opens its fullest form
in a Popover when that form is wider than the screen or than a 358 pixel
phone: the Popover cannot be narrower than a form with a pixel width, so it
ran past the edge and its Close button with it. `composition-unfit` names the
region. `mayDrop = true` no longer hides a form that is too wide.

On touch, `UI.Screen` and `UI.Composition` reserve less room for the dynamic
thumbstick. The band was as tall as the region that takes the drag, which is
two thirds of a phone in landscape: 228 of 331 pixels on an iPhone 14, so a
HUD kept 79 pixels and its regions were drawn over each other. The band is
now as tall as the stick where it rests, 111 pixels there, the same band that
the Jump button needs. A classic thumbstick, a thumbpad and a game's own
`touchReservations` are reserved as before.

A Composition whose regions do not fit the size it has now sets `FacetUnfit`
and names that size and the regions in `FacetUnfitDetails`, so `Facet.review`
reports `composition-unfit` on the device where the overlap shows. Before,
the review reported only the two phone areas from a larger screen, and an
overlap on the phone itself reached only the output as a warning.

When a `Facet.review` report has medium findings, its `text` ends the list
with their count and says what a new interface owes each one: a repair, or a
noted reason to keep the design.

The unknown-option error for `surface` says where the plate belongs: `A plate
belongs to a VStack, an HStack or a Screen: put this control in one that has
the surface.`

`Facet.review` has the rule `oversized-target`. It finds buttons that are
taller or wider than the scroll view that holds them, such as a record card
of 290 pixels in a list that has 170 pixels of room on a phone in landscape.
The player can scroll and can activate the part that shows, but never sees
one record whole. The finding names the count, the size and the room.

An unknown option on a control now names what the control takes. When no
known option is close to the name, the error lists the options of a control
that has 14 or fewer, and points to the reference of a control that has more:
`Facet UI.ZStack: unknown option 'surface'. Its options include alignH,
alignV, ground, height, padding, width.`

A theme states its edge and its depth as values. `finish` on a theme
definition takes `edge` (width, role, transparency) and `depth` (lift, blur,
side, glow, sheen, role, strength, controls), and `define` writes them into
the theme's stroke rule, its plate shadow and its plate gradient. The same
block gives a quiet interface with zeros, a neon one with a bright edge and
a wide glow, and a hard-edged one with a thick line and a hard shadow. A
definition without `finish` is accepted as before and gets a `finish` entry
in `report.advice`. `app.specimen(parent?)` mounts one screen of the theme
(type roles, actions in each state, a field and records) to capture beside
a concept before the first screen is built.

`Facet.review` reports `joined-facts` as high when the joined line has a
number and is the largest text of a HUD Region, such as
"P4 / 4 • LAP 1 / 2 • 0 km/h" alone on a plate. The player reads a HUD value
at a glance during play, and in that line no value leads. The same line under
a larger text in its region, and a joined line outside a Composition, stay
medium.

A Region takes `label` and `icon`. A region that the screen has no room for
showed as a "…" badge, and three of them on a phone in portrait said nothing
about what each one held. The region's `Reveal` badge and the zone's
`ZoneReveal` button now show the label and the icon that the region has,
and the Popover that holds several hidden regions puts each label above its
region. A region with neither keeps the "…" mark, and `Facet.review` has a
new medium rule, `unnamed-reveal`, for a mark that is on the screen.

A row with `width = "fill"` inside a parent that hugs keeps its content. A
Button with child content hugs it, so a row inside that asked to fill was as
wide as its fixed parts, and its `UI.fill()` child was 0 pixels wide: a
record of a thumbnail and two captions showed the thumbnail alone. The fill
child now takes the width of its content, with a wrapped text counted as one
line up to 320 pixels, and no more than the room that the nearest ancestor
with a width leaves. The same holds in a stack with no `width`. A row in a
parent with a width, and a parent in a list with `align = "stretch"`, are
sized as before. A stack with no `width` that held such a row beside a wider
child gave the row the width of that child; the row can now make the stack
wider.

`Facet.review` has a new rule. `collapsed-text` (high) finds a text that is
0 pixels wide inside a holder that is on the screen: the holder is as wide
as its content, and the content waits for a width from the holder.

A Popover stays inside the screen when its content has a pixel width that is
wider than the screen. The body carried a size constraint with the right
maximum, but the engine does not apply a maximum to an automatic size, so a
420 pixel child made a 420 pixel panel on a 389 pixel phone and the Close
button was drawn off the screen. The panel now takes the width of the safe
box, the header and its Close button stay in it, and the body scrolls
sideways to the rest of the content. Content that fits, and content that
fills, are sized as before.

A `UI.Text` with `wrap = true` in a parent that hugs its width no longer
collapses. In a stack with no width it had nothing to fill: in a VStack it
was 0 pixels wide, and in a HUD Region it wrapped to the narrowest slot that
the Composition ever gave it and stayed there, so a plate of "ION // RUN"
became 44 pixels wide and four lines tall. The text is now as wide as its
line, up to 320 pixels, and wraps past that. A wrapped text in a parent with
a width, in a bounded HStack and with its own `Size` is sized as before.

A `UI.Text` with `wrap = true` in an HStack that has a bounded width stays
inside the row. It took the full width of the row, whatever stood beside it:
after a 40 pixel Avatar in a 276 pixel row it ran 48 pixels past the end, and
the part after it was drawn outside the plate or off the screen. A long text
made the row spill, so the text dropped under the Avatar. Now the text takes
the size of its words and shrinks into the room that the other parts leave,
where it wraps. Two wrapped texts in one row share the shortage. A wrapped
text with its own `UI.fill()`, a wrapped text in a VStack and a wrapped text
in a row that hugs are sized as before.

`Facet.review` has a new rule. `offscreen-text` (high) finds a text with less
than half of its glyphs on the screen while the stack that holds it is on the
screen. A text inside a clip or a scrolling view does not count.

`UI.Screen` takes `ground`: one GuiObject, most often a `UI.Image` or a
`UI.ZStack` of images, that Facet draws behind the content and continues to
every edge of the glass, while the content stays in the safe area. `UI.Image`
takes `width`, `height` (`"fill"` or pixels, also as a cell or a function) and
`aspectRatio`. A stack `gap` can be a negative number of pixels, so that the
children overlap. `UI.Button { appearance = "bare" }` is a Button that is its
face: it has no plate, no padding and no label, and Facet still draws focus
and keeps the touch target.

`Facet.review` has four new rules. `overlapping-text` (high) finds two texts
that are drawn over each other. `covered-text` finds a text under a plate or
an image from another part. `escaped-text` finds a text that runs past the
plate or the image that it sits on, or that a clip cuts. `native-text` finds
labels that were not built with `UI.Text`. `floating-text` counts a large
image, such as a ground, as a plate. A part that is turned by a quarter turn
is read at its turned rectangle.

VStack, HStack and ZStack take `ground`: one GuiObject, most often a
`UI.Image` of a note, a card or a sign, that Facet draws behind the content
of the stack. The ground fills the stack and takes no space in it. When the
image has `paintRect`, the padding of the stack starts at the edge of the
paint, so a label on the art cannot sit on the transparent margin of the
file. `Facet.review.paintRect(image)` reads the painted bounds and the pixel
size of an image in Studio, in the form that `paintRect` takes. The review
counts the art of a ground as built beside the texts of its stack, and
`escaped-text` finds a text of that stack that runs past the paint of the
ground, also when most of the text is off the art. `floating-text` counts an
image as a plate when its paint is under the text.

An HStack that wraps by itself now also wraps when the content of a child
that fills does not fit beside the other children. The content counts by its
stacks with a `width` in pixels and its texts that do not wrap or truncate.
Before, the fill child took the room that was left, and such a part inside
it ran under the next child of the row.

`Facet.review` counts the art of a theme skin as built in the part that
wears the skin, so a skinned Sheet or panel hides the texts under it from
`overlapping-text` and `covered-text`.

`Facet.review` reads where an image is painted. `covered-text`,
`escaped-text` and the backing check of `overlapping-text` use the painted
bounds of an image: the smallest rectangle that holds its visible pixels. An
image with a transparent margin no longer covers a text that its paint does
not reach, and a label that runs over the edge of a shape painted inside its
image is found. In Studio, `review.collect` reads the pixels one time for
each asset and can yield on the first read. `UI.Image` takes
`paintRect = { x0, y0, x1, y1, width, height }` to declare the bounds for art
that Studio cannot read, such as an asset of another creator; the root module
exports `ImagePaintRect`. Without either source the rules use the rectangle
of the part, as before. A text that is mostly on the transparent margin of an
image is still measured against the rectangle, and a hole in the paint counts
as paint.

A disabled Button of a skinned theme no longer draws its own text under its
caption. The doubled text was hidden by opaque art and showed through
translucent art.

An `AdaptiveStack` without `axis` no longer flickers between a row and a
column while its width changes, such as during a window resize. It measures
its row the same way as a row and as a column: the widths of its children and
the gaps, with no width for a `Spacer`, a `Divider` or another filling child.
It turns back into a row only when the row fits with 8 pixels to spare, and
after a refused row it stays a column until its width holds the row that it
measured. An `AdaptiveStack` without `axis` and with `width = "hug"` warns
once, because it can never turn.

When the theme supplies no art for a standard icon that a control uses for its
own parts (close, the chevrons, checkmark, more, menu, increment, decrement,
search, the status and selection marks, clock and calendar), the icon draws as
native Path2D strokes in its styled tint. A Dialog close button, a disclosure
chevron or a checkbox mark is no longer blank in a game that supplies no icon
art. A Button caption next to an icon now uses the control type role, the same
size as a text-only Button label.

On touch, a Button with no text keeps its plate size. An icon, glyph, image or
circle Button no longer grows to `targetSizes.minimum`. An invisible
`HitTarget` around the plate meets that size instead. An empty `label` is the
same as no label, also when a reactive label changes to `""`. A Button with
text still grows its plate. The touch floor now follows the effective input
(`PreferredInput`), so a touch laptop that the player uses with a mouse has no
floor. A gamepad keeps the floor on text Buttons only.
Controls no longer read layout inside a layout change signal. In a game, the
geometry that controls observe (collection viewports and measured rows,
navigation chrome, pickers, popovers, Button `compactLabel`, level pickers,
focus rings, world markers and grid cells) is read on the next frame. Fast
resizes and scrolls no longer run these reads during the engine's layout pass.
A form, a placement or a title style can update one frame after its bounds
change. Feedback decoration still follows its host in the same frame.

`Facet.DesignStudioKit` is now the read-only form of the Compose design editor
kit type, so a kit built with the Compose design editor has this type.
`Facet.composeDesign` returns `Facet.DesignStudioEditorKit`, whose `edit`
returns the full `Facet.DesignStudioEditor`.
`environment.safeInsets` measures each side from the full screen to the core
UI safe area with `GuiService:GetInsetArea`. On Android, the bottom value now
includes the navigation bar; before, it was always 0. A core script also gets
the status bar, bottom bar, side bar and safe zone sizes. The value follows
orientation changes.

Controls under `CoreGui` move gamepad and keyboard focus through
`GuiService.SelectedCoreObject` when the script can write it. All selection
reads and writes go through one host seam, `ctx.selection`. The
`selection-seam` check rejects a direct `SelectedObject` use in `src`.
Text size comes from a type role. The base `facet-text` rule no longer sets
`TextSize`; each Facet text node carries one `facet-type-<role>` tag, `body`
by default. A Badge label and a ShortcutHint key use `caption`, and the text of
a Chip with leading, trailing or remove content uses `control`. A pixel
`textSize` on Text, Toggle or Picker sets the size with no role tag, so a size
of 14 (the engine default) is no longer replaced by the body size. NavBar
`titleSize` is a type role.

Text fills the width that its parent gives and grows only in height. It still
hugs its words in a horizontal stack, in a parent that hugs its width and at an
explicit position. `AutomaticSize = Enum.AutomaticSize.XY` is the opt-in to hug
everywhere. Collection rows keep the cell's cross-axis size and grow only on
the main axis; `contentOverflow = "grow"` is the opt-in for growth on both
axes. Card titles and captions show at most two lines and end with an
ellipsis, so a long title in a narrow grid cell keeps the card's size.
Theme and factory `icons` entries accept a font glyph
`{ font, codepoint, tintRole? }` beside image content. Each control that takes
an icon name draws the glyph at the short side of the icon box without
`TextScaled`. The glyph follows the image icon state colors and transparency,
and state maps can mix glyph and image entries. `themes.resolveIcon` returns
the content string or the glyph table. `themes.define` rejects a glyph without
a font or with an invalid codepoint. `Facet.IconEntry` and `Facet.IconGlyph`
type the entries.

ScrollView and stack containers accept `maxHeight` beside `maxWidth` through
one native size constraint. `ScrollView { height = "hug", maxHeight = limit }`
grows with short content and caps the window for long content. Compose Design
preserves the limits and their bindings. Horizontal ScrollView keeps room for
its scroll bar within the authored limits.

`Facet.Compose` includes `cubicBezier(x1, y1, x2, y2)` from the Compose pin.
It returns an easing function for Compose motion.

`Facet.review.screens(targets?, options?)` reviews all mounted Sheets or named
screen targets in one client call during Play. It opens and closes each target,
returns one text report and reports common build and runtime errors once.

Facet Design accepts consumer kinds through `DesignContext.extension`, using
Compose Design's library extension contract. `DesignKind`, `DesignResolved`
and `DesignExtension` type the registration and editor builder. `Path.points`
and `RadialMenu.skin` accept whole theme tokens. Inline token expressions in
plain point tables still need Compose Design support.

Menus use a short fade after layout is ready, with separate theme timing for
menus and sheets. Menu overlays share their preparation result, and successful
font preparation is reused when a menu opens again.

A help tooltip no longer breaks a short word across two lines, such as
"Paus / e". Its width rounds the measured text width up to a whole pixel.

Compose Design documents can author more Facet controls without code. A Text
node can own native constraint children such as `UISizeConstraint`. Dialog,
Sheet and DisclosureGroup content fields bind a prepared slot input, so the
control keeps creation and lifetime of lazy content. Sheet `detents`, overlay
`actions` and RowActions `leading` and `trailing` emit typed tables, for
example `{ Facet.SheetDetent }` and `{ Facet.DialogAction }`. Toggle offers the
`button` presentation. Design previews resolve native datatype tokens, for
example a `UDim2` with token components, with fewer allocations.

A named Alert call such as `UI.Alert "Confirm" { ... }` type-checks in strict
consumer code without an explicit `<<unknown>>` instantiation. The generated
Design source for an Alert document now type-checks as emitted.

A `DiegeticScreen` that unmounts while it is presented returns its layers and
their input contexts to the screen. Before, the app UI was destroyed with the
display surface.

A bottom tab bar with a fixed `textSize`, or with `sections`, shows its tab
titles. Before, the title of each tab could have zero width.

A row copied into its own reorderable collection no longer stops the drag with
an error when the pointer is past the last row.

`Grid` with `aspectRatio` sets the cell height from the cell width, as
documented. Before, the cells fitted inside the control height.
Compose Design documents can author more Facet controls without code. A Text
node can own native constraint children such as `UISizeConstraint`. Dialog,
Sheet and DisclosureGroup content fields bind a prepared slot input, so the
control keeps creation and lifetime of lazy content. Sheet `detents`, overlay
`actions` and RowActions `leading` and `trailing` emit typed tables, for
example `{ Facet.SheetDetent }` and `{ Facet.DialogAction }`. Toggle offers the
`button` presentation. Design previews resolve native datatype tokens, for
example a `UDim2` with token components, with fewer allocations.

A named Alert call such as `UI.Alert "Confirm" { ... }` type-checks in strict
consumer code without an explicit `<<unknown>>` instantiation. The generated
Design source for an Alert document now type-checks as emitted.

Named control builders type-check again in strict consumer code. A named call
such as `UI.Menu "Commands"` returns a generic builder, descriptor fields such
as `DialogAction` and `SheetDetent` are read-only, and `Facet.RadialMenuBuilder`
and `Facet.AlertBuilder` type the direct call of `UI.RadialMenu` and
`UI.Alert`.

Theme readers accept shallow-frozen packages without copying them. Native
property observations expose read-only values. Controls share these observations
without treating them as writable cells.

`Facet.controls(runtime)` now loads a control family when code first reads one
of its members. `require(Facet)` and `Facet.controls(runtime)` load 82 Facet
modules instead of 275. A game that uses only `UI.Button` loads 90. An
iteration over the controls object still loads all families. The first call to
`Facet.design()` loads the design kit. The public names and types do not change.

In a compact `NavigationSplitView` with a `transition`, the closing pane keeps
its size and screen position until its motion ends. A tab bar placement or a
header that changes with the push no longer reflows the closing pane.

A new theme token, `motion.frameLimit` (0 by default, off), lets a game absorb
a slow mount frame on a device. When it is above 0, the first frame of a
navigation transition adds at most `motion.frameLimit` seconds to its clock, and
the `motion.restLimit` readiness fallback starts after the first frame with
layout. Later frames run in real time. Keep it at 0 in fixtures that advance one
large step and expect the motion to finish.

A `TabView` placement change to `"none"` slides the bar out over the new theme
token `motion.durations.tabChrome` (0.3 seconds), and the content grows when the
bar is gone. A change back slides the bar in. A push that hides the tab bar no
longer removes it before the push motion starts.

A slot collection again creates new slot nodes before item watches that look
them up in the same settle. Compose 147835f keeps an equal-cut-off formula's
consumers in propagation order.

When the destination of `UI.Travel` changes to a node at the same position and
size as the content, the content lands in the new destination at once. It does
not start a flight. A tile that a reserved-slot preview moved into an empty slot
thus stays visible in place when the drop gives it that slot.

In a collection with `slots`, an accepted payload from another source now
parts the items at `info.insertion` while it hovers. The items between the
insertion and the nearest empty reserved slot move one slot toward that empty
slot. The items return when the payload leaves. The landing of a drop with
`travel` uses the same slot. Each node from `slotControls.nodeOfKey` follows the
displayed position of its item, so content that you place on a slot node moves
with the item.

A DiegeticScreen waits for a slow first room frame instead of returning to the
screen. A heavy scene that takes longer than `motion.restLimit` to settle now
enters the room.

A reorderable collection row with a `drag` `previewScale` now lifts when you
press it with a mouse or touch, as `UI.draggable` does. The lift uses the
`motion.durations.pressLift` theme token. The row settles when you release it
without movement. When a drag starts, the drag preview continues the lift.

In a collection with `slots`, an external payload whose first key names an
occupied slot now opens a gap at `info.insertion`. Only a key with an empty
reserved slot returns the payload to that slot.

A palette-only theme swap does no control work. Controls ignore a package change
that differs only in palettes. A StyleSheet writes only the color tokens that
changed and applies only the rules that changed. Compiled rules are shared by
every StyleSheet for the same frozen package. A swap across 200 buttons costs
about 15 us instead of about 950 us in the engine double.

Collection rows write LayoutOrder, Position and Size only when they change.
Text that a function supplies is written only when the result changes.

The `transition.scale` zoom no longer scales the page content, so text does not
step between sizes during motion. The content fades in at full size. A plate in
the color of the nearest opaque ancestor grows behind it. The plate and its
`TransitionScale` UIScale exist only during motion. Without an opaque ancestor,
and in a Sheet, the zoom is a fade. `scale = true` starts the plate at the
theme value `motion.materialize.zoom` (0.92 in Facet Neutral). The zoom uses
the new theme tokens `motion.durations.zoomPresent` (0.3 seconds),
`motion.easing.zoomFade` (`outCubic`) for opacity and `motion.easing.zoomScale`
(`outSine`) for the plate, so the fade leads. In a compact NavigationSplitView,
only the pane that opens zooms. The pane that closes only fades.

Auto-localization stays on for text that the author gives as a plain string,
also when a control reads it through a function. Only `UI.Text` and `UI.Badge`
text that the author binds to a readable or a function turns it off.

Unwrapped text given as a fixed string builds its font-metric size floor when
its text first changes or when the engine reports that the text does not fit.
Until then it uses the native automatic size. Bound text keeps its floor from
the start.

A negative pixel width or height, such as a computed extent before the first
measure, resolves to 0 instead of raising.

Text labels leave their first layout to the engine and read their geometry from
the `Changed` signal. Text floors apply directly from text, style and
measurement events instead of through watches. A bound Badge caption is
computed once per change.

Bound text, given as a readable or a function, sets `AutoLocalize` to false
unless you set it. Engine auto-localization of each change costs about 15 µs.
Text floors build without `Compose.show` or a separate measurement watch, and
text labels observe their geometry by signal instead of by a poll each frame.
A NavigationStack without transitions shows each page in a plain frame after it
is ready. `lute run tools/facet build studio-bench` builds a Studio place that
times the comparison workloads natively.

Facet pins Compose `d6592f9`, which allocates less per watch, shared
resource and observation. Text layout reruns only its measurement when text
changes, caches native measurements, and builds measurement parameters on
demand.

World drag sources use `UI.draggable` with `world` options and the shared drop
session. World targets supply `worldPlacement` through `DropInfo`. See
[world drag and drop](docs/reference/nodes/draggable-and-dropTarget.world.md).

`Facet.Compose` now includes `Compose.map` from Compose d74f653.
`Compose.map(source, transform)` returns a body that transforms the value of one
cell or formula. A property bound to it updates without dependency tracking.

## 0.12.0

Facet provides Roblox UI controls built on Compose and native engine APIs.
Use the [API reference](docs/reference/api.md) for public contracts and the
[architecture](docs/guide/architecture.md) for ownership and engine integration.
Use the [game UI design guide](skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md)
for composition, input, and device decisions.

`Facet.review` reports design patterns that make a screen look generic, on a
live screen or a saved dump; `facet critique` turns captures and those
findings into a packet for a fresh reviewer. `Facet.themes.define` adds
`report.advice` for a flat type scale and for a display family on only one
type role. `Facet.review` reports `stacked-choices`: short choices stacked one
per row in a wide space; `hollow-plate`, `lopsided-page`, `floating-text` and
`touch-control-overlap` report empty plates, one-sided pages, HUD text on the
world and controls over Jump. `Facet.SkinLayerPatch`, `Facet.ThemeRule` and
`Facet.ThemeRuleProperties` type a theme's `chrome` and `rules` tables.

ScrollView and card Collections keep room for the theme's plate glow and
edge, so plates at the canvas edge are not clipped. `UI.environment()` without
a source returns the app's shared camera environment, also from a property
function that reruns outside an owner. A NavigationStack page that fails to build
reports its error to `onError` or the output. RadialMenu sizes its ring from measured captions, paints bands wider than the
engine's 100-pixel Path2D limit as adjacent strokes so captions stay inside
their wedges, judges a measured caption by its real width and never lets an icon that several items share replace a
label.

The version in `src/init.luau` identifies the source package. A local build does
not publish it. Run `lute run tools/facet package status` for publication and
verification status. See [package operations](package/README.md).

The [verification scope](docs/guide/verification-scope.md) defines evidence
limits. The [evaluation protocol](eval/README.md) defines game comparisons;
`eval/latest` contains the latest saved submissions.
