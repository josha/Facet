# Components

A component is a function returning a native Instance.

- Create an app with `Facet.app()`; `app.UI` holds the controls.
- Mount with `app.mount(Component)` inside the mount's Compose owner.
- Use `Host = app.runtime.constructors` only when no control or layout constructor fits.
- In portable components, call `Facet.controls(runtime)` without options to inherit `app.UI` (theme, translator, motion level, text preference, viewport, overlay host).
- Put fixed semantic names right after the constructor: `UI.HStack "Toolbar" { ... }`, `UI.Button "Save" { ... }`. Use parentheses for computed names (`UI.VStack(row.id) { ... }`, never `UI.VStack row.id { ... }`), and `Name` only when computed.
- Use numeric children and native property names.

When mounting with Compose directly, provide controls inside the mount:

```luau
local UI = Facet.controls(runtime, { theme = Facet.themes.neutralPackage() })
local function Settings()
    local inherited = Facet.controls(runtime)
    return inherited.Button { label = "Save" }
end
local stop = runtime.mount(function()
    return UI.provide(Settings)
end, playerGui)
```

`UI.provide(body)` returns `body()` and supplies `UI` to descendant owners (nested providers override for the same runtime; it does not install a StyleSheet). Without a provider—or with explicit options including `{}`—`Facet.controls(runtime)` creates fresh controls.

## State and requests

Components run once per owner; reactive property functions rerun when read values change.

| Purpose | Compose API |
| --- | --- |
| Local state / shared calculations | `Compose.cell` / `Compose.formula` |
| External effects / teardown | `Compose.watch` / `Compose.cleanup` |

Using `Compose` and `UI` from [Getting started](getting-started.md):

```luau
local function Settings()
    local enabled = Compose.cell(true)
    local status = Compose.formula(function(use)
        return if use(enabled) then "Notifications are on" else "Notifications are off"
    end)
    return UI.VStack {
        gap = "s",
        UI.Toggle {
            label = "Notifications",
            value = enabled,
            onChange = function(nextValue) enabled:set(nextValue) end,
        },
        UI.Text { text = status },
    }
end
```

Read via `use` in reactive bodies, `:peek()` in callbacks (no subscription), `:set` to replace, and `:update` to derive from previous state. Input controls write writable cells automatically if no callback is passed; with a callback, update the model to accept. Navigation controls have write-then-notify contracts; see [Menus and navigation](../reference/nodes/Menus-and-navigation.md).

## Branches and keyed children

Use Compose structural operations as native children. `Compose.show` creates its branch when true and disposes it when false (resetting branch-local state; keep persistent state outside).

```luau
local detailsOpen = Compose.cell(false)
return UI.VStack {
    gap = "s",
    UI.Toggle { label = "Show details", value = detailsOpen },
    Compose.show(detailsOpen, function()
        return UI.Text { text = "Changes are saved to this session." }
    end),
}
```

Use `Compose.keyed` (`from`, key function, `render(current, index, key)`) for bounded non-interactive repeats, reading `current` inside property bindings.

For interactive collections (including short editable lists), use [VirtualList or VirtualGrid](../reference/nodes/VirtualList-and-VirtualGrid.md) or [Table](../reference/nodes/Table.reference.md) (accepting field names like `key = "id"`, windowed or `mode = "all"`). See [interactive collections](choosing-controls.md#interactive-collections). Keep durable edits and selection in the model; Compose `OrderedCollection` and `Pool` handle windowing.

Use `UI.ScrollView` for vertical pages. Manual `ScrollingFrame`s need a direct `UIListLayout` so full-width children fit beside the scrollbar.

## Layout

Layout constructors build native frames and layouts for Roblox to solve:

| Need | Constructor |
| --- | --- |
| Screen root with theme padding | `UI.Screen` |
| Vertical / horizontal / layered stack | `UI.VStack`, `UI.HStack`, `UI.ZStack` |
| Scrolling page / column grid / flex fill | `UI.ScrollView`, `UI.Grid`, `UI.fill()` |

- `gap` and `padding` take theme steps (`xs`, `s`, `m`, `l`, `xl`) or pixel numbers.
- Stacks with `surface = "panel"` or `"surface"` keep content clear of rounded corners: if both corner paddings are below the radius, the larger (or side, if equal) grows to the radius; `0` on both sides stays `0`. `corners` overrides radius; `corners = "pill"` grows long-side padding to half the short side.
- `status` (e.g., `"warning"`, or a cell) paints a status plate and sets readable inner text, icon, and bar colors.
- Containers assign `LayoutOrder` automatically; do not set it. `width`/`height` accept `"fill"`, `"hug"`, or pixels. Native properties go to the root.

```luau
local function Profile()
    local name = Compose.cell("")
    return UI.Screen "Profile" {
        gap = "m",
        UI.Text { text = "Profile", textRole = "title" },
        UI.ScrollView "Form" {
            gap = "s",
            UI.TextInput { value = name, placeholder = "Name" },
            UI.HStack { gap = "s", UI.Button { label = "Save" }, UI.Button { label = "Cancel" } },
        },
    }
end
```

`ScrollView` adds a `UIListLayout` and automatic canvas sizing. Use `Host` for custom layouts. See the [layout reference](../reference/nodes/Layout.md).

## Ownership and native references

`ref` receives the native root Instance; borrowed Instance properties (e.g., `StyleLink.StyleSheet`) use `Compose.static(instance)`. Ownership comes from parenting, not references.

- Bind native events with `runtime.connect`; register external disconnects with `Compose.cleanup`.
- `app.mount`'s stop function releases that mount; `app.dispose()` releases all mounts and app-created runtimes.
- With `runtime.mount`, stop mounts before `runtime:dispose()`. Keep durable cells outside the screen component.

## Portals, retained content and motion

Use `Compose.portal` for alternate parents and `Compose.LayerStack` for retained content (navigation/presented controls manage their own). Animate with `runtime.spring`, `runtime.tween`, and `runtime.timeline`, obeying reduced motion; StyleRule transitions own theme paint.

Navigation and presented controls animate automatically—do not layer extra motion: NavigationStack slides trailing, TabView crossfades, Sheet slides up, Alert/Dialog/CollapsibleView scale and fade, Callout/Button `help`/Menu/Popover scale and fade from anchor, action Toasts slide up and fade, and DisclosureGroup/Notice expand height. Exits play faster in reverse; presented surfaces appear after the first styled frame. Reduced motion removes motion; override NavigationStack/TabView with `transition` tween options or `transition = false`. See the [motion table](../reference/nodes/Motion.md).

```luau
local path = Compose.cell({})
return UI.NavigationStack {
	path = path,
	root = { title = "Library", content = UI.VStack {} },
	destinations = { game = { title = "Game", content = UI.VStack {} } },
	transition = { seconds = 0.25, ease = Compose.easing.outCubic },
}
```

Use `UI.shake(faces, { intensity = 1 })` and call `play()` for brief rejection feedback on tile faces in stable slots with rotation room. Rotations restore on completion, cancel, replay, and cleanup; target changes cancel, and limited/none motion stays still. Keep the reason in text. See [effect sequences](../reference/nodes/Effect-sequences.md).

`pressHaptic` plays only on state- or value-changing controls (e.g., Toggle, Stepper); set `haptic = true` on game Buttons. See the [native API contract](../reference/nodes/Constructor-contract.md), [adaptive composition](../../skills/use-facet/references/compact-compositions.md), and [task recipes](../reference/nodes/Map.md).
