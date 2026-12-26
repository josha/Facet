# Review.hud

Review rules for a HUD `Composition` and the overlays it opens.

| Rule | Finds |
|---|---|
| `composition-unfit` | A Composition whose regions do not fit its size now, or a reference size (see [Composition.layout.fit-report](Composition.layout.fit-report.md)). High. The detail names the regions and what each overlaps. Medium when the regions are only too close and nothing overlaps. |
| `region-hidden` | A region with `mayDrop = true` and `reveal = false` that has no room, so it is not on the screen and no mark shows. Medium when it hides at the size it has now, low when it hides only at a reference size. The detail gives its size and what it is short of. Studio only. |
| `worded-command` | A Button in a Composition region whose text is a standard command or a destination that players know, such as Settings, Menu, Shop, Inventory or Lifetime Stats. Medium. The detail names the icon to use, or says to drop the label of a Button that shows its icon. A Button in a Sheet, Dialog or page does not count. |
| `top-row-stacked` | A Composition whose top-center regions sit below a corner region, because the top row has no room beside it. Medium. Every region below them moves down too; compact status and commands belong in `zone = "topbar"`. |
| `duplicate-close` | A Close, Done, Dismiss, Cancel, OK or Exit button, or one whose label starts with Close, Dismiss or Exit, in a Sheet, Dialog or Popover panel that also shows its own Close in the header. Medium. |

Back to [Review](Review.md).
