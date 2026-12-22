# Tasks.nameplates

Label world objects and point to the one the player can act on.

Use two native targets. A nameplate is a `BillboardGui` that the engine places
on its `Adornee` in every frame, filled through `UI.worldSurface`. A world
prompt is screen UI: `UI.worldAnchor` projects the target and `UI.WorldMarker`
shows a Badge there, or at the screen edge when the target is off screen. No
nameplate control is needed.

- Make one layer for each subject with `Compose.keyed`, so a changed name or
  health value updates in place and a removed subject releases its layer.
- Portal the layers to PlayerGui. Set `MaxDistance`, and change a label only
  when its displayed value changes: each change redraws that layer.
- Keep one prompt for the nearest target. The game owns proximity, the
  `ProximityPrompt` and server checks. The anchor follows the camera of the
  current frame; see [worldAnchor](worldAnchor.md#update-timing).

The [nameplates block](../../../examples/blocks/nameplates.luau) is the complete
component, with keyed subjects, a health bar and the prompt. One nameplate is:

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local function Nameplate(app: Facet.App, playerGui: PlayerGui, adornee: BasePart, name: string): Instance
	local UI, Host = app.UI, Facet.host(app.runtime)
	local layer = Host.BillboardGui "Nameplate" { Adornee = adornee, MaxDistance = 60,
		Size = UDim2.fromOffset(200, 56), StudsOffsetWorldSpace = Vector3.new(0, 3, 0) }
	return Host.Folder "Subject" {
		Facet.Compose.portal(playerGui, function() return { layer } end),
		UI.worldSurface(layer, function() return UI.Text { text = name, textRole = "label" } end) }
end
```

- [WorldMarker.reference](WorldMarker.reference.md)
- [Native-targets-and-boundaries](Native-targets-and-boundaries.md)
- [Tasks.hud](Tasks.hud.md)
