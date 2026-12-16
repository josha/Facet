# VirtualList-and-VirtualGrid.selection

VirtualList-and-VirtualGrid.selection option values and behavior.

- `selection` is a writable key-set map.
- `selectionMode` defaults to single when you supply `selection` or its
  callback. Otherwise it defaults to none.
- `onSelectionChange(nextMap)`, `onActivate(item, key)` and `onReachEnd`
  connect control events to domain behavior.
- With `onSelectionChange`, the caller must write `selection:set(nextMap)` to
  accept the proposal. Without it, the collection updates the selection cell.
- Outside Edit mode, when the selection mode is not `none`, one mouse click selects a row. A
  double click, Return, a gamepad press or a touch tap runs `onActivate`. A
  double click keeps the selection. When the mode is `none`, each activation
  runs `onActivate`. Table rows follow the same rule.
- In Edit mode with selection enabled, activation changes eligible row selection instead of
  calling `onActivate`. Selection is not a game commitment such as Buy or Equip.
- A selected row paints the theme's selected color. A [Card](Card.title.md)
  row shows it on the card's own plate, and the collection paints no plate
  under the card.
- Use `rowLabel(item, key)` to name an interactive row. For example,
  `rowLabel = function(item, key) return tostring(key) .. " " .. item.title end`
  puts the result in the focus button's `label` attribute. It follows item
  updates and recycled keys. Empty reserved slots have no row button.
  This metadata adds no visible text and does not enable speech.
- `selectable(item)`, `reorderable`, `movable(item)`, `dragLabel` and
  `onReorder(keys, insertionSlot)` use the same zero-based insertion contract
  among the remaining rows as Table.
- A keyboard or gamepad move steps along the scrolling axis. A vertical
  collection uses Up and Down. A horizontal collection uses Left and Right.
- PageDown and PageUp, or RT and LT on a gamepad, move about one viewport at
  a time and skip disabled and collapsed rows. A grid pages within the
  column; from the row above a short last row, a page reaches the last item.
  Home and End reach the first and last row. While a row holds the selection,
  the collection takes RT and LT, so a game that uses the triggers releases
  the selection before play resumes.
- A reorder that would move a row that is not movable does not occur.

Native properties and children stay available.

In strict Luau, give the spec a type on a local and pass the local to the
constructor. `Facet.KeyedCollectionSpec<Item, Key>` is a spec with `key`.
`Facet.IdentityCollectionSpec<Item>` is a spec without `key`. Outline and
Table use `Facet.KeyedOutlineSpec`, `Facet.IdentityOutlineSpec`,
`Facet.KeyedTableSpec` and `Facet.IdentityTableSpec`. The type gives `render`,
`current` and `use` their types, so they need no annotation. A key function, a
positional child such as `UI.fill()` or an unannotated `render` in an inline
spec makes the type checker report `None of the overloads ... are compatible`
without the cause. Put the type on the spec to see the cause.

```luau
type Item = { id: string, title: string }

local rows = Compose.cell({ { id = "a", title = "Amber" } } :: { Item })
local spec: Facet.KeyedCollectionSpec<Item, string> = {
    UI.fill(),
    from = rows,
    key = function(item, _index) return item.id end,
    itemSize = 52,
    render = function(current)
        return UI.Button {
            label = function(use) return use(current).title end,
            onActivate = function() inspect(current:peek().id) end,
            Size = UDim2.new(1, 0, 0, 52),
        }
    end,
}
local list = UI.VirtualList "Rows" (spec)
```
