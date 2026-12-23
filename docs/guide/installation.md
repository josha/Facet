# Installing without Rojo

1. Run `lute run tools/facet package build` to build the local distributable.
2. Insert `build/Facet.rbxm` into ReplicatedStorage in Studio.
3. Set `Workspace.PlayerScriptsUseInputActionSystem` to true for native action controls.
4. Add a LocalScript in StarterPlayerScripts. See [Getting started](getting-started.md).

Keep the full module tree together (pinned Compose snapshot and license notice). Never copy private files into an app.

`Facet.app` mounts a ScreenGui into PlayerGui. For custom ScreenGui properties (safe areas, display order), mount with `runtime.mount`. See [Mounting](../reference/nodes/Mounting.md).

```luau
local Facet = require(game.ReplicatedStorage:WaitForChild("Facet"))
local app = Facet.app()
app.mount(function()
    return app.UI.Button { label = "Ready", onActivate = function() print("Ready") end }
end)
script.Destroying:Connect(app.dispose)
```

`app.mount` adds a StyleLink referencing the app StyleSheet (created once in PlayerGui or `parent` and shared across mounts). Keep game models, remotes, and assets outside the Facet tree.

## The official Roblox Package

No official Roblox Package asset exists until package metadata declares it. Never invent an asset id or publish from a pull request. See [package maintainer instructions](../../package/README.md) for local builds, status, and release publishing.
