# Rich skinning

Skins replace control artwork while keeping input, focus, and state behavior. Declare skins in a theme package's `chrome` slots; Facet creates their native image children through the same Compose runtime.

## Recipes

- `nineSlice`: stretchable artwork; declare the image and `sliceCenter` in `assets`.
- `layered`: fill/frame, tiled center, corners, edges, or plaque.

Native ImageLabel scaling handles drawing.

```luau
local definition = Facet.themes.neutralPackage()
definition.assets.panel = {
    contentId = ownedPanelAsset,
    sliceCenter = { x0 = 12, y0 = 12, x1 = 52, y1 = 52 },
}
definition.chrome.panel = {
    kind = "nineSlice",
    asset = "panel",
}
local package, report = Facet.themes.define(definition)
assert(report.ok)
```

`ownedPanelAsset` must be accessible to the experience. Keep source images, upload manifests, and provenance with the theme package.

## Slots and states

Semantic slots: `control`, `field`, `panel`, `badge`, `barTrack`, `barFill`. `native` or `none` recipes add no image layers; `shadow` on `native` adds a `UIShadow`. `panel` styles Dialog, Alert, and `surface = "panel"` stacks (e.g., `chrome.panel = { kind = "native", shadow = "raised" }`).

`barFill` defaults to full-track art clipped by fill. Set `span = "fill"` to size art to the filled length so tapered ends always show. State-dependent assets select hover, pressed, disabled, and selected art; native rules still style content and engine properties.

Callout and Popover support theme arrow art via `chrome.panelTail`: `kind = "fill"`, `asset`, `size = { w = 32, h = 20 }`, `overhang = 12`, `margin = 30`. Draw the arrow pointing up with transparent exterior and matching panel edge bands/fill at the join (`overhang` extends outside; the rest overlaps the frame). Do not use nine-slice. Facet rotates it onto each edge, clamps width away from corners using `margin`, uses depth for anchor spacing, and matches panel scale, fade, `artTint`, pixel rendering mode, and live theme/palette switches. It sits below text/controls, narrows only width on short edges (keeping depth/overlap fixed), hides if corners leave no room, and suppresses the native tail outline. Fantasy Ornate, Fantasy Parchment, and Pixel Quest include this art.

Without `panelTail`, native arrows use `.facet-tail-floating` (`BackgroundColor3`) and `.facet-outline-floating` (`Color3`). Skinned panels outline only the two exposed tail edges; native panels outline panel and tail. Tooltips use `.facet-tail-tooltip` and `.facet-outline-tooltip`. Defaults are `surfaceStrong` and hairline.

## The skin helper

Control authors call `themes.skin(runtime, package, slot, options)` (state readable, target, label, ZIndex, injected datatypes) for declared slots. Consumers configure the theme package instead.

## Checks

Keep artwork transparent over content. Verify min/max control sizes, long labels, selected/disabled states, clipping, text insets, and theme switching. Declare pixel rendering and resampling explicitly for pixel art. Do not duplicate hit testing, drag handling, or state logic in skins.
