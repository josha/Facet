### viewportPoint

<!-- aliases: viewportPoint | viewportpoint | viewport point | WorldToViewportPoint -->

`UI.viewportPoint(container) -> (x, y) -> (x, y)` converts a viewport pixel to
an offset inside `container`. Use it to put your own content at a point that
`Camera:WorldToViewportPoint` or a `UI.worldAnchor` gives. Call it in a
component or a Compose owner.

A ScreenGui does not start at the viewport origin. The top bar moves it down,
and a notch or a rounded corner moves it sideways. The returned function
removes three things, as `UI.WorldMarker` does:

- the inset of `GuiService:GetGuiInset()`, when the container is in a
  ScreenGui;
- the `AbsolutePosition` of the container;
- the scale of the `UIScale` ancestors of the container.

It reads these values at each call, so call it when you place the content.

```luau
local function Layer(UI, camera: Camera, at: Vector3): Instance
	local dot = UI.Badge "Dot" { label = "Here" }
	local layer = UI.ZStack "Layer" { UI.fill(), dot }
	local toLocal = UI.viewportPoint(layer)
	local point = camera:WorldToViewportPoint(at)
	local x, y = toLocal(point.X, point.Y)
	dot.Position = UDim2.fromOffset(x, y)
	return layer
end
```

The binding adds one invisible frame, `ViewportUnit`, to the container to
measure the scale. A container that is not a `GuiObject` is an error.

Back to [worldAnchor](worldAnchor.md).
