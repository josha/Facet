# Minimap example

This project runs the minimap component of the Facet Lab alone: a race course
HUD, a proximity radar and a full map that opens from either.

It has no source of its own beyond the client script. The project maps two
modules of the Lab, so the Lab page and this place always run the same code:

- [`minimap_demo.luau`](../facet-lab/src/minimap_demo.luau) is the composition
  and the interaction: `Composition`, `Region`, `NavigationStack` and
  `ZoomView`.
- [`minimap_art.luau`](../facet-lab/src/minimap_art.luau) is the replaceable
  drawing.
- [`client.client.luau`](client.client.luau) makes the app with
  `suspendGameplay = true` and mounts the demo.

## Run

From the repository root, write the pinned Compose under `src/vendor/compose`
one time, then build and open the place:

```sh
lute run tools/facet sync compose
rojo build examples/minimap/default.project.json -o build/Facet-Minimap.rbxl
open -a RobloxStudio build/Facet-Minimap.rbxl
```

Press Play. Try Race course and Radar. Resize the viewport, open the map from
the picture or the button, change the radar settings, then close and reopen
it.

The [minimap guide](../../docs/guide/minimaps.md) owns the composition, the
drawing boundary, input and lifetime contracts.
[Tasks.minimap](../../docs/reference/nodes/Tasks.minimap.md) is the short
recipe.
