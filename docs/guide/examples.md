# Maintained examples

All examples share one entry path: a Compose Roblox runtime, `Host = runtime.constructors`, and `UI = Facet.controls(runtime)`. Components return native Instances for the caller to mount. Read [Getting started](getting-started.md) first.

## Gallery

The showcase has five interactive demos: Garage, Sipworks, Screen-anchored HUD, Playlist, and Arcade (three games plus the Outpost power puzzle). Facet Lab browses controls individually.

The showcase retains theme, device, input, and motion settings. Sipworks and Arcade adapt between sidebar and top-bar navigation; Sipworks preserves recipe history across wide and compact stacks. See the [demo map](../../examples/README.md#showcase) for sources and interactions.

Inspect the native Instance tree alongside visuals; parentage and sizes are engine properties. Scenarios receive runtime, controls, and Host from their caller—no app facade, private requires, or separate render target.

Build and run from the repo root:

```sh
rojo build examples/showcase.project.json -o artifacts/gallery.rbxl
open -a RobloxStudio artifacts/gallery.rbxl
```

Press Play. Gallery settings switch theme, palette, motion, and viewing-distance preview (which scales controls). Use Studio emulators for real viewport and input checks.

## Minimap

See the [minimap example](minimaps.md#try-the-example) for a race course HUD, proximity radar, and full map. Its standalone project and Lab's Minimap patterns page share the same component and replaceable drawing.

## Virtual monitors

Uses the same composition path for UI and 3D scenes:
- Discover: filterable, sortable catalog and saved state.
- Avatar: controls and 3D content.
- Assistant: streaming conversation and end-following.

Spatial and flat modes rearrange native targets while durable state stays in the model. See the [Virtual Monitors README](../../examples/virtual_monitors/README.md) for build commands and map. Verify filtering/sorting after scroll, mode switching, scene rendering, streamed replies, keyboard/gamepad access, and teardown.

## Made with Facet

[Made with Facet](made-with-facet.md) catalogs how [Word Amigos](made-with-facet.md#word-amigos) (two-player word game) and [Realms of Artinel](made-with-facet.md#realms-of-artinel) (online RPG) build screens as Facet designs over stock controls with Facet themes.

## What to copy

Copy state flow, native composition, stable keys, current-item readables, and Compose cleanup. Never copy test drivers into game UI. Pair live visual checks with headless behavior checks for visible changes.
