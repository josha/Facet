# Sheet.card

Show temporary modal details.

Inside an app mount, set `local UI = app.UI`.

```luau
UI.Sheet "Sheet" { title = "Details", isPresented = Facet.Compose.cell(true), content = function() return UI.Text { text = "Ready" } end }
```

Key options: `detents`, `placement`, `width`, `actions`, `onPresentedChange`.

For a centered task panel, use `placement = "center"` (Close, no grabber) and
`width = "wide"` (`800` px standard, expanding up to `1080` px on wide desktop
screens and clamped on phones) for shops, garages, catalogs, or two-column
panels. Use `hug` for short content, or a bounded height for a collection. Dock
at an edge when dragging heights helps.

The content factory runs once on build; use Compose branches inside ([State](State.md)).
Sheet owns scrolling and Back. Use `onPresentedChange` to guard unsaved drafts.

Related controls: [Controls](Controls.md).

Open:

- [Sheet.reference](Sheet.reference.md)
- [Sheet.dismissal](Sheet.dismissal.md)
