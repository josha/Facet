# Composition.regions.visible

Show a region in one mode of a screen only.

`Visible` is the native property of a Region. It can be a boolean, a cell or a function. While it
is false, the region is hidden and takes no part in the layout: it takes no
room, claims no zone and gives no fit warning. Use it for a region that
exists in one mode of a screen only, in the one Composition of that screen.
Facet also hides the region while it gives way or yields its zone. A region
whose forms measure zero, such as one whose `Compose.show` content is
absent, also takes no room.

Open:

- [Composition.regions](Composition.regions.md)
