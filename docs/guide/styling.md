# Styling

Facet styles controls with native StyleSheets and StyleRules owned by Compose.

## Install the StyleSheet

`Facet.app` creates one StyleSheet and links all mounts to it:

```luau
local app = Facet.app({ theme = package })
app.mount(function()
    return app.UI.Button { label = "Continue", onActivate = onContinue }
end)
```

To install manually (e.g., in a SurfaceGui):

1. Create the sheet inside the mounted component.
2. Parent the sheet under the target root.
3. Add a sibling StyleLink referencing the sheet.

A StyleLink alone does not parent its sheet.

```luau
local sheet = Facet.themes.createStyleSheet(runtime, package)
return Host.ScreenGui {
    sheet,
    Host.StyleLink { StyleSheet = Compose.static(sheet) },
    UI.Button { label = "Continue", onActivate = onContinue },
}
```

## Where paint comes from

Controls publish semantic tags and attributes; native rules supply default colors, fonts, and decoration. Explicit Instance properties override stylesheet rules (properties left at class defaults, like `TextSize = 14`, remain unset so rules apply).

Each Facet text node carries one `facet-type-<role>` tag setting size, font, and line height; `facet-text` sets color and font only. Only roleless text takes pixel sizes.

Screen content can reuse these tags without setting painted properties: `facet-panel` (rounded panel with min `space.m` or skin inset padding), `facet-pane` (flush `surfaceStrong`), `facet-divider`, `facet-divider-strong`, `facet-path` (`Path2D` accent), and `facet-icon-{neutral,info,success,warning,error,accent}`. Font glyph icons inherit `TextColor3`/`TextTransparency` from their icon's styled `ImageColor3`/`ImageTransparency`. Theme inputs can be Compose readables; icons use image art or icon font glyphs, never substitute text.

## Theme transitions

Color and opacity changes animate via native StyleRule transitions (`metrics.motion.normal`; `:Press` uses `press`, `:Hover` uses `hover`, neither slower than `normal`; easing `metrics.motion.styles.paint`, Quad Out in Neutral). Palette switches update existing rules and retarget cleanly if interrupted; layout and typography apply immediately.

```luau
local selectedPalette = Compose.cell("dark")
local motionLevel = Compose.cell("normal")
local sheet = Facet.themes.createStyleSheet(runtime, package, {
    theme = selectedPalette,
    transition = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
    motionLevel = motionLevel,
})
return Host.ScreenGui {
    sheet,
    Host.StyleLink { StyleSheet = Compose.static(sheet) },
    UI.Button { label = "Continue", onActivate = onContinue },
}
```

`transition` and `motionLevel` accept Compose readables. `transition = false` or `motionLevel = "none"` disables transitions; `"limited"` (Reduce Motion) keeps color fades. Omitting `motionLevel` observes GuiService. Put custom paint in StyleRules so it transitions with controls. See the [API reference](../reference/nodes/Themes.md) and [Custom themes](themes.md).

## Game-specific rules

Use Roblox styling first; Facet's compiler resolves `{ role = ... }` and numeric `{ metric = ... }` references (scaled for viewing distance; literals stay fixed; use native values for `UDim`/`UDim2`/sequences):

```luau
local definition = Facet.themes.neutralPackage()
definition.metrics.strokes.outline = 3
definition.rules = {
    {
        selector = ".toy-button::UIStroke",
        properties = {
            Color = { role = "content" },
            Thickness = { metric = "strokes.outline" },
            ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
        },
    },
    {
        selector = ".facet-dialog >> .facet-role-cancel",
        properties = { BackgroundColor3 = { role = "surfaceStrong" } },
    },
}
```

Dialog actions carry `facet-role-default`, `facet-role-cancel`, and `facet-role-destructive`, and use action `id` as `Name` (e.g., `#RaceAgain`).

Roblox creates `::UIStroke`, `::UICorner`, `::UIGradient`, and `::UIPadding` pseudo-instances automatically. Facet mirrors `::UIStroke` rules onto its `facet-fade-stroke` child during fades; set `Thickness = 0` to hide a stroke in both states (`Enabled = false` does not suppress the fade child). Native rules also decorate `kind = "native"` skins.

## Press effects and game state

Use `:Press` selectors on a child `UIScale` (e.g., `.toy-button:Press >> #FaceScale`) inside a stable Button hit target so press animations do not alter hit bounds. Author geometry transitions on both rest and press rules via `StyleRule:SetPropertyTransitions` (Facet auto-transitions color and transparency only):

```luau
local theme = Compose.cell(package)
local sheet = Facet.themes.createStyleSheet(runtime, theme)
local rest = Host.StyleRule { Selector = ".toy-button >> #FaceScale", Parent = Compose.static(sheet) }
local pressed = Host.StyleRule { Selector = ".toy-button:Press >> #FaceScale", Parent = Compose.static(sheet) }
rest:SetProperties({ Scale = 1 })
pressed:SetProperties({ Scale = 0.94 })
local environment = UI.environment()
Compose.watch(function(use)
    local motion = use(theme).metrics.motion
    local duration = if use(environment.reducedMotion) then 0 else motion.press or motion.normal
    local transitions = { Scale = TweenInfo.new(duration) }
    rest:SetPropertyTransitions(transitions)
    pressed:SetPropertyTransitions(transitions)
end)
local button = UI.Button {
    label = "",
    name = "Drift",
    Size = UDim2.fromOffset(120, 64),
    Host.Frame "Face" {
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
        Host.UIScale "FaceScale" {},
        UI.Text { text = "DRIFT", Size = UDim2.fromScale(1, 1), textAlign = "center" },
    },
}
button:AddTag("toy-button")
return Host.ScreenGui {
    sheet,
    Host.StyleLink { StyleSheet = Compose.static(sheet) },
    button,
}
```

Prefer child scale over animating layout-owned `Size` or `Position`. If logic needs `GuiState`, observe `GetPropertyChangedSignal("GuiState")` with `Compose.cleanup` instead of mirroring pointer events.

Toggle semantic game tags with `Compose.watch` inside the mounted component:

```luau
local hasItem = Compose.cell(false)
local button = UI.Button { label = "Item" }
Compose.watch(function(use)
    if use(hasItem) then
        button:AddTag("has-item")
    else
        button:RemoveTag("has-item")
    end
end)
return button
```

For springs, call `runtime.spring` with `theme.metrics.motion.springs[name]` and reduced motion (motion metrics do not scale with distance; internal `ctx.motionSpring` adds no reduced-motion policy).

Native docs: [UI styling](https://create.roblox.com/docs/ui/styling), [StyleRule](https://create.roblox.com/docs/reference/engine/classes/StyleRule), [GuiObject](https://create.roblox.com/docs/reference/engine/classes/GuiObject), [UIStroke](https://create.roblox.com/docs/reference/engine/classes/UIStroke).
