# Facet examples

Facet supplies UI controls.

- Compose owns state, composition, collection identity, animation and lifetime.
- Roblox owns layout, input routing, focus, scrolling, styling and the scene.

Every example uses the entry path from
[Getting started](../docs/guide/getting-started.md):

1. Make an app with `Facet.app({ theme = package })`. The theme is optional.
2. Get the controls from `app.UI`.
3. Write a component that returns the controls and the layout constructors.
   Mount it with `app.mount`. The app adds the ScreenGui and a StyleLink to
   the one StyleSheet that it shares between its mounts.
4. Call `app.dispose()` when the client ends.

The gallery examples get the same controls from their page context. Their
host mounts them with the runtime pieces that `Facet.app` uses.

| Task | Example |
|---|---|
| Inspect and unlock a growing skill tree | [Ascent](gallery/examples/16_ascent.luau) |
| Interactive control catalog and device previews | [Facet Lab](facet-lab/README.md) |
| Small complete client | [Standalone consumer](consumer/src/screen.luau) |
| Editable local state | [Temperature converter](gallery/examples/01_temperature_converter.luau) |
| Shared model and table commands | [Playlist](gallery/examples/02_playlist_table.luau) |
| Server validation and optimistic state | [Settings sync](gallery/examples/03_settings_sync.luau) |
| Bound modal presentation | [Confirmation](gallery/examples/04_confirm_dialog.luau) |
| A game model with mounted views | [Word Guess](gallery/examples/05_word_game.luau), [crossword](gallery/examples/06_tile_game.luau) |
| Keyed rows and automatic coordinated motion | [Match 3](gallery/examples/07_match3.luau), [automatic motion](gallery/scenarios/component_motion.luau) |
| Motion values and activity indicators | [Progress](gallery/scenarios/progress_ring.luau) |
| Toast reflow, edge and width choices | [Toasts](gallery/scenarios/sponsor_toast.luau) |
| A shared model on a world surface | [Outpost terminal](gallery/examples/outpost_terminal/init.luau) |
| A complete multi-surface showcase | [Virtual monitors](virtual_monitors/README.md) |
| A farming game with crop growth, tools and a seed market | [Facet Farm](facet_farm/README.md) |

Run `lute run tools/facet build places` to build the maintained examples in
`examples/places`, including Virtual Monitors and Facet Farm.
Facet Flap is part of Virtual Monitors. The generated places are not tracked.

## Every example tree

[Maintained examples](../docs/guide/examples.md) describes the gallery, the
minimap and the virtual monitors. This table names each tree in this folder
and how to run it.

| Path | Content | Run or read |
|---|---|---|
| [`blocks/`](blocks/README.md) | Starter components to copy: HUD, store, inventory, settings, nameplates, floating text and others. | Each block is one function. `tests/blocks.verify.luau` and `tests/world_blocks.verify.luau` mount them. |
| [`consumer/`](consumer/README.md) | A small complete client with its own Rojo project. | `rojo build examples/consumer/default.project.json -o build/Facet-Consumer.rbxl` |
| [`facet-lab/`](facet-lab/README.md) | The control catalog with device previews. | `lute run tools/facet build lab` |
| [`facet_farm/`](facet_farm/README.md) | A farming game. | `lute run tools/facet build places` |
| [`facet_home/`](facet_home/README.md) | A playable home: furniture, a room plan and a memory activity. | `lute run tools/facet build home` |
| `gallery/`, `gallery.project.json`, `showcase.project.json` | The showcase demos, the numbered examples and the regression scenarios. | [Showcase](#showcase) |
| [`minimap/`](minimap/README.md) | A standalone project for the Lab's minimap component. | `rojo build examples/minimap/default.project.json -o build/Facet-Minimap.rbxl` |
| `performance/`, `performance.project.json` | The performance lab and the world-surface scene that `lute run tools/facet perf run` measures. | `lute run tools/facet build standalone` |
| `reference/` | Four reference applications (`p1_glade`, `p2_cartwheel`, `p3_sipworks`, `p4_foyer`) that the gallery pages and `tests/native_reference_apps.verify.luau` mount. `view.luau` holds their shared layout helpers. | `lute run tools/facet build reference` |
| `themes/` | The maintained theme packages and the theme fixtures of the tests. See [Custom themes](../docs/guide/themes.md#maintained-packages). | `lute run tools/facet build themes` |
| [`virtual_monitors/`](virtual_monitors/README.md) | Four apps on world surfaces. | `lute run tools/facet build places` |
| `dialog.project.json`, `dialog_sample.client.luau` | A place that mounts the [navigable dialog block](blocks/navigable_dialog.luau) with a theme that follows the viewport resolution. | `rojo build examples/dialog.project.json -o build/Facet-Dialog.rbxl` |
| `standard_icons.luau` | The image content ids of the standard game icons, as a theme `icons` table that the example places load. | Read it with [Coverage and icons](../docs/guide/themes.md#coverage-and-icons). |
| `types.luau` | The page context type that the gallery examples receive. | Type only. |

## Patterns in the examples

- Keep durable state in Compose cells.
- Read current values in property functions through `use`.
- Use `Compose.keyed` for bounded keyed children. Use the virtual controls for
  large collections.
- Use `runtime.spring` and `runtime.tween` for animation.
- Use native `UIListLayout`, `UIGridLayout`, `UIPadding`, `CanvasGroup` and
  `StyleRule` for the presentation.

## Tests

The showcase has six main demos: Ascent, Garage, Sipworks, Screen-anchored HUD,
Playlist and Arcade. Arcade contains Word Guess, Crossword,
Match 3 and Outpost. Control, collection and motion fixtures are available
for the lab and regression tests. `tests/native_gallery.verify.luau` mounts those pages. It exercises the
games, the settings, the playlist and the standalone consumer. Additional
regression fixtures and the virtual monitors have separate native tests and
Studio evidence.

## Showcase

Build `examples/showcase.project.json` with Rojo and open the resulting place
in Studio. Garage is the opening demo. The existing Demos / Settings panel
keeps theme and palette switching, forced device and input previews,
orientation and reduced-motion choices. The navigation button switches roomy
layouts between sidebar and top tabs without resetting the current demo.

| Demo | First thing to try | Source |
|---|---|---|
| Ascent | Inspect an upgrade, unlock it, then explore the new branch | [Ascent](gallery/examples/16_ascent.luau) |
| Garage | Change the car, paint and wheels, then save and restore a preset | [Garage](gallery/examples/08_garage.luau) |
| Sipworks | Open a recipe, check ingredients, follow a botanical to related blends, then go Back | [Sipworks](gallery/examples/14_sipworks.luau) |
| Screen-anchored HUD | Resize the screen, reveal tucked-away zones, change equipment and open HUD actions | [HUD](gallery/scenarios/hud.luau) |
| Playlist | Sort, rate and reorder tracks | [Playlist](gallery/examples/02_playlist_table.luau) |
| Arcade | Choose Word Guess, Crossword, Match 3 or the Outpost power puzzle | [Arcade](gallery/examples/13_arcade.luau) |

Each main demo has a distinct role: Ascent is a growing skill tree with direct tile
inspection and unlock actions; Garage is a live 3D configurator with
anchored preset naming and inline saved cars; Sipworks is a searchable recipe
library with animated drill-down and checklists; Playlist demonstrates sortable,
editable, reorderable data; Arcade contains playable games and Outpost's world
terminal and radial actions; the HUD demonstrates screen anchoring and recovery
of commands when space is limited. Sipworks and Arcade retain sidebar/top
navigation. Sipworks uses NavigationStack at both widths and keeps its history
and ingredient checks across layout changes.

The demos use local state. Leaving a demo starts a fresh visit on return.
Outpost lives inside Arcade and retains its screen controls and native
SurfaceGui terminal.

[Showcase artwork](../assets/showcase/README.md) records the generated G-rated
illustrations, their original files and Roblox asset IDs. No purchases or
account sign-in are needed to try the showcase.

### Ascent composition

Ascent uses `ZoomView` for the camera, keyed Compose children for stable tile
identity, and Facet `Button` controls for inspection and purchase. Native frames
form the hex artwork and connectors. `Path` draws the emblems. Compose tweens
animate branch reveals and selection. `UI.sequence` runs accepted-unlock
feedback. Motion and colors come from the active theme.

The [model](gallery/examples/skill_tree/model.luau) owns positions, prerequisites,
points and purchases. It is a local demonstration. A game must validate purchases
on its server and show pending and rejected requests. The UI must reveal a branch
only after an accepted purchase. The example's keyed English copy builds a
native `LocalizationTable`; add translated entries for the supported locales.

The map takes the available space, with a compact benefit and cost strip below.
Tap a tile to inspect it, then activate its visible unlock action to spend points.
Gamepad focus inspects; A unlocks. Directional selection links use the authored
tile positions. Inspection and purchase preserve the view. Focus moves the
camera only to reveal an offscreen tile, without changing scale or spending points.
Rapid tile activation does not invoke the background double-tap zoom gesture.
Canvas bounds include all authored nodes, so revealing a branch does not shift
the board's centered margins.
The artwork is larger than each native button's hit rectangle, so adjacent tiles do not steal input. Check target size
at the minimum zoom when changing tile artwork or spacing.

## Word Guess

Guess a six-letter word in seven attempts. Blue with `v` means the letter is in
the exact spot. Purple with `~` means it belongs in a different spot. Neutral
with `x` means it is absent. The example uses Facet controls and its own code,
copy and presentation. The vocabulary comes from licensed SCOWL data; see
[the source and required notices](gallery/examples/words/PROVENANCE.md).

Inspired by Wordle, created by Josh Wardle. This independent Facet UI example
is not affiliated with or endorsed by Wordle or The New York Times.
