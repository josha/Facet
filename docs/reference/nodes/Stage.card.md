# Stage.card

Inspect a 3D object in a bounded area with a native ViewportFrame and WorldModel.

Inside an app mount, set `local UI = app.UI`. Bound both axes on the parent
(e.g. `height = 180`; keep it compact on landscape phones).

```luau
UI.Stage "Preview" {
    Size = UDim2.fromScale(1, 1),
    camera = CFrame.lookAt(Vector3.new(4, 3, 6), Vector3.zero),
    fieldOfView = 40,
    content = function(runtime, world)
        local Host = runtime.constructors
        Host.Part "Object" {
            Parent = Facet.Compose.static(world),
            Anchored = true,
            Size = Vector3.new(2, 2, 2),
            Color = Color3.fromRGB(40, 210, 230),
        }
        return nil
    end,
}
```

Compose owns scene parts built with the supplied runtime. Bind them to selection
or a draft. This camera frames the sample cube; adjust it for the real subject
and aspect ratio. Inspection art fills its bounded parent.

Open:

- [Stage.reference](Stage.reference.md)
- [Preview and color](Tasks.appearance.md)
