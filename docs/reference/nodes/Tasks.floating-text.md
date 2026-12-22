# Tasks.floating-text

Show short values, such as damage or a reward, that rise from a point and go.

Use a fixed pool of `UI.Text` labels in one `UI.ZStack` that fills the screen.
No floating-text control is needed.

- Build every label one time. To show a value, write the text and the point
  to the next label in the ring. A burst larger than the pool reuses the
  oldest label. Do not create an Instance for each value.
- Advance all labels from one `runtime.onFrame` listener. It returns at once
  while no label is live.
- Give viewport pixels from `Camera:WorldToViewportPoint` when the value
  appears; do not follow the target afterward. The block converts them with
  `UI.viewportPoint`, so the top bar, a notch and the place of the container
  do not move the label.
- Under reduced motion, `UI.environment().reducedMotion`, keep the label still
  and opaque for its life. Do not drop the value.
- Use the `numeral` type role. Keep damage numbers out of the focus area of
  the HUD, and do not use them as the only record of a change.

The [floating text block](../../../examples/blocks/floating_text.luau) is the
complete component. Mount it one time with the model
`{ runtime = app.runtime, controls = feedback, position = UDim2.fromOffset }`.
It sets `feedback.show`, and the game calls that function with a viewport
pixel:

```luau
local feedback: { show: ((text: string, x: number, y: number) -> ())? } = {}
local function showDamage(camera: Camera, at: Vector3, amount: number)
	local point = camera:WorldToViewportPoint(at)
	local show = feedback.show
	if point.Z > 0 and show then
		show(`-{amount}`, point.X, point.Y)
	end
end
```

- [Effect-sequences](Effect-sequences.md)
- [Tasks.hud](Tasks.hud.md)
- [Tasks.nameplates](Tasks.nameplates.md)
