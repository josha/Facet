# Region.card

Rank a HUD group at a screen edge.

Inside an app mount, set `local UI = app.UI`.

```luau
UI.Region "Region" { zone = "topRight", rank = 1, UI.Text { text = "Ready" } }
```

Key options: `zone`, `rank`, `mayDrop`, `label`, `icon`, `Visible`.

Bind `Visible` to show a region in one mode of a screen only. A hidden region
takes no room and gives no fit warning. See
[Composition.regions.visible](Composition.regions.visible.md).

Give a region that can hide a `label` or an `icon`: its mark shows them.

Put Region inside Composition.

Related controls: [Controls](Controls.md).

Open:

- [Composition.reference](Composition.reference.md)
