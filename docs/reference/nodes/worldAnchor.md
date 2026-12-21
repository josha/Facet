### worldAnchor

<!-- aliases: worldAnchor | worldanchor -->

`UI.worldAnchor(options) -> { anchor, dispose }` projects a world object to a
screen anchor for a `RadialMenu` `anchor` or a `WorldMarker`. It creates no
Instances. [Update timing](#update-timing) says when it reads the camera.

| Option | Meaning and default |
|---|---|
| `target` | Required. A `BasePart`, a `Model` or a `Player`, or a readable of one. A `Player` resolves its current `Character`. A nil value makes the anchor invisible until the target comes back. |
| `padding` | A fraction from 0 to 1 of the measured radius. The default is 0.15. |
| `offscreen` | `"hide"` (the default) or `"retain"`. `"retain"` projects the center for a marker, also in a direction past the viewport for a target behind the camera. A retained anchor has `onscreen` and `clearance = 0`. |
| `occlusion` | `false` by default. When `true`, one `Workspace:Raycast` from the camera to the target center hides a target behind another object. |
| `camera` | A `Camera` or a readable of one. The default is the workspace camera. |

`anchor` is a readable `{ x, y, clearance, visible, onscreen?, occluded? }` in
viewport pixels. `x` and `y` are the center of the projected bounding box.
`clearance` encloses the eight projected corners, times `1 + padding`. A
missing, removed, empty, offscreen or near-plane target has `visible = false`,
and an open `RadialMenu` closes. An unknown option, a padding out of range and
a missing target are errors before the frame hook starts. `dispose()` sets
`visible = false` and disconnects the hook. The owner that creates the binding
also disposes it.

The game owns the `ProximityPrompt`, the proximity rules and the server checks.
Open the menu from the prompt:

```luau
local function CrateActions(crate, prompt, actions)
	local binding = UI.worldAnchor({ target = crate })
	local open = Compose.cell(false)
	local triggered = prompt.Triggered:Connect(function()
		open:set(true)
	end)
	Compose.cleanup(function()
		triggered:Disconnect()
	end)
	return UI.RadialMenu "CrateActions" {
		items = actions,
		anchor = binding.anchor,
		isPresented = open,
		launcher = false,
	}
end
```

#### Update timing

The anchor takes one sample when you create it. After that it samples the
target and the camera on each `RunService.Heartbeat`, after the simulation of
the frame. All bindings of one controls table share one connection. An
unchanged sample writes nothing. A changed sample is written in one Compose
batch, so each reader runs in that Heartbeat.

The engine draws the result in the next frame. Roblox moves the camera at
render step, before that frame is drawn and after the sample. Thus, while the
camera or the target moves, the anchor is one frame behind the world. This is
correct for a prompt, a marker or a menu. Compose runs springs, tweens and
`runtime.onFrame` on `PreRender` on the client; the anchor does not use that
clock.

For content that must stay on its target in every frame, such as a nameplate,
use a native `BillboardGui` with `UI.worldSurface`. The engine places that
layer when it renders. See [Tasks.nameplates](Tasks.nameplates.md).

Without a `RunService` in the `services` option, as in a headless mount, the
anchor keeps its first sample.
