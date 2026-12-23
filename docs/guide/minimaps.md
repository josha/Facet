# Minimap patterns

Use a minimap when players need live spatial context (race circuit, proximity radar, exploration map); otherwise a compass or objective label suffices.

Facet provides layout, input, navigation, and pan/zoom controls; the game owns drawing, coordinates, orientation, detection, visibility, and markers. There is no `UI.Minimap` control—compose existing controls around native content.

## Choose the views

Treat these decisions independently:

| Choice | Examples |
| --- | --- |
| HUD size | Normal map, compact map, Map button |
| World coverage | Entire circuit, nearby area, radar range |
| Orientation | North up, player heading up, fixed course |
| Interaction | Passive display, open map, select marker, place ping |
| Larger presentation | Larger HUD view, contextual panel, full-screen page |

Compact HUD views can drop minor labels while keeping world coverage. Keep markers and touch targets readable; use `UIScale` for artwork rather than shrinking controls and labels. If tapping selects a marker or ping, add a separate Open map button. Passive radars need no expansion route; plugins can reuse the drawing and `ZoomView` directly.

## Place the HUD

Put the map in the shared HUD `Composition` with stable native forms, richest first. Give each form an intrinsic or pixel size (fill-sized forms cannot report required room), and track the active renderer with `form`:

```luau
UI.Region "Map" {
    zone = "topRight", rank = 2, reveal = false, form = mapForm,
    normalMap,
    compactMap,
    UI.Button { label = "Map", shortcutHint = mapAction, onActivate = openMap },
}
```

Choose corner, rank, and form sizes for the game's sight lines. Reduced regions open their richest form (or `expand` factory) in a Popover by default; set `reveal = false` when forms provide their own full-map route, and keep that route in every reduced form. Avoid `mayDrop = true` unless another command opens the map.

For a tap-to-open display map, layer a transparent Facet `Button` (`BackgroundTransparency = 1`) over the art and keep selectable markers out of it (passive artwork is not selectable). Because HUD `Composition` is passive for gamepads, bind a game-owned `InputAction` to open the map (`shortcutHint` only displays it) and enable it only while the HUD is active (e.g., M and gamepad Y in the example).

## Open a full map and return

Use one root `NavigationStack` (HUD at root; map destination with `Screen`, NavBar + Close, bounded `ZoomView`, hidden stack chrome). Keep route and shared map state outside the destination; the stack still handles Escape, gamepad B, edge Back, and focus restoration.

Expand the map out of the HUD using `transition = { zoom = 0.25 }` or a custom transition from HUD bounds with the theme's `zoomPresent` timing (reduced motion fades). Keep both drawings mounted until departure finishes so full-map art does not vanish mid-close. See [custom transitions](../reference/nodes/Custom-transitions.md) and the [page recipe](../reference/nodes/Tasks.pages.md). Use a Sheet or Popover for small temporary inspections.

Set `suspendGameplay = true` and pass gameplay `InputContext`s to [`UI.gameplayInput`](input.md#ui-versus-gameplay-input) to disable gameplay input while open (does not pause simulation/server). Never bind Escape or gamepad Start.

`ZoomView` handles native pan/zoom (`contentSize`, `content`, optional writable `zoom` cell, `fit`, `zoomAt`, `zoomTo`). See the [ZoomView contract](../reference/nodes/ZoomView.reference.md). Keep constant-size controls outside scaled content, and do not share the full map's `zoom` cell with the HUD unless they should sync. Define a return policy: preserve radar range, orientation, and zoom, and use `ZoomView`'s `focus` contract if preserving manual pan.

## Draw only what the game needs

Use `ImageLabel` for prepared art, native GUI for schematics, or `ViewportFrame` for scenes—never clone a whole live world for a small HUD. Projection, marker filtering, fog, pings, elevation, and routes stay in game logic.

Use `ClipsDescendants` for rectangles. For circular masks, use a `CanvasGroup` with `UICorner` and `ZIndexBehavior = Sibling` (watch intermediate texture memory, quality, and rotation limits). See [Roblox clipping](https://github.com/Roblox/creator-docs/blob/main/content/en-us/includes/ui/clipping.md) and [CanvasGroup](https://create.roblox.com/docs/reference/engine/classes/CanvasGroup).

Keep static artwork stable and update only moving markers. Hidden forms and some closed surfaces retain bodies; use `Compose.show` inside forms to mount only active drawings, own updates with `Compose.cleanup`, and avoid per-marker or per-form world subscriptions.

## Try the example

Open **Minimap patterns** in Facet Lab (Race course schematic, heading-up/range-filtered Radar, and passive radar):

- [Composition and interaction source](../../examples/facet-lab/src/minimap_demo.luau)
- [Replaceable drawing source](../../examples/facet-lab/src/minimap_art.luau)
- [Standalone project](../../examples/minimap/default.project.json)

```sh
rojo build examples/minimap/default.project.json -o build/Facet-Minimap.rbxl
open -a RobloxStudio build/Facet-Minimap.rbxl
```

Press Play to test Race course and Radar, resize the viewport, open/close the map, and use Run/Pause/Advance (reduced motion pauses auto-movement). Verify pointer, touch, controller open, B/Escape, focus return, pan/zoom, hidden updates, gameplay input return, phone rotation, large text, circular mask, and shape-distinct markers (white arrow, round contacts, diamond checkpoint). Verify movement-control clearance in the consumer game.
