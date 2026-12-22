# Facet documentation

Start with the [documentation map](nodes/Map.md). It routes each task to a short
recipe or control node. With a shell, run `lute run tools/facet docs` to read the
map, or `lute run tools/facet docs --search TEXT` to find a name. This page
summarizes entry points and types that several nodes share.

In Facet `v0.22.20`, `Facet.VERSION` reports `0.22.20` and
`Facet.COMPOSE_COMMIT` reports the full commit of the pinned Compose `v0.9.1`
release and `Facet.COMPOSE_VERSION` reports `0.9.1`. Facet stops at load, and
`Facet.bind` stops, when the Compose that it runs on is older than Facet needs
or reports no `Compose.version`. It warns one time for a newer release line.
The [version check](nodes/Your-own-Compose.version.md) owns the rule. The pinned Compose adds `Compose.version` and
`Facet.Roblox.reducedMotion(guiService?, engine?)`, which returns a cell of
`GuiService.ReducedMotionEnabled` for the current owner.

Facet requires Compose from `vendor/compose/src` under its own module. A game
mounts its Compose's `src` there, so Facet and the game share one Compose and one set of types.
`require(Facet)` is the whole setup; a game does not need
`Facet.bind(Compose, ComposeRoblox, designs?)`, which remains for games that
already call it. `designs` is
`{ design = ComposeDesign, editor = function() return ComposeDesignEditor end }`.
`Facet.DesignModules` types it. An authoring project that is not bound calls
`Facet.designEditor(function() return ComposeDesignEditor end)` before
`Facet.composeDesign`, and mounts Compose's `design-editor` beside `src` in
`vendor/compose`. `Facet.DesignEditorModule` is Facet's own type for the
editor functions that it calls. The bound table runs no function of the bundled
copy. See [Your own Compose](nodes/Your-own-Compose.md).

`ScrollView`, `VStack`, `HStack`, `ZStack` and `AdaptiveStack` accept bound
`maxWidth` and `maxHeight` values in pixels. Each must be finite and at least
zero. They use a native `UISizeConstraint`. For a window that grows with short
content and then scrolls, use `ScrollView { height = "hug", maxHeight = limit }`.
The Design library preserves both limits, including input and token bindings.
See [ScrollView](nodes/ScrollView.reference.md).

`Text` and `Label` accept `grow`, `minWidth` and `maxWidth`; `Button`,
`AdaptiveStack` and `Pagination` accept `grow`; `VirtualList`, `VirtualGrid`
and `Outline` accept `grow`, `maxWidth` and `maxHeight`. `grow` is the weight
of a native `UIFlexItem` named `Grow`, as on stacks. It can be a number or a
readable. A weight of `0` or `nil` removes the flex item, so a readable `grow`
can turn growth on and off. A negative weight stops with an error. The limits
are bound finite pixels in a native `UISizeConstraint` named `SizeLimits`.
Design documents set them as fields, bind them to inputs and emit control
options. See [Text](nodes/Text.reference.md) and [fill](nodes/fill.md).

`VStack`, `HStack` and `ZStack` accept `accessibleLabel`, a string or a
readable string. It sets the native `AccessibleLabel` attribute and keeps the
other `Attributes`. Design documents can bind it to a text input.

Give `Facet.design().library` the game's theme package as `context.theme` so
that Design icon fields accept the icon names that the theme registers. With
`context.tokens`, icon fields also take a token, such as
`icon = T.icons.sparkle`. See
[Design consumer kinds and theme tables](nodes/Design-library.extensions.md).

A `VStack` or `HStack` with `surface = "panel"` takes `tail`, typed
`Facet.StackTail`: a `Facet.StackTailSide` (`"top"`, `"bottom"`, `"left"` or
`"right"`) or `{ side, at }`. See
[VStack-and-HStack.tail](nodes/VStack-and-HStack.tail.md).

`Dialog.bodyHeight` offers a finite logical height or `"fill"` to a navigable
body. `Dialog.presentation = "inset"` keeps the panel inset on short screens.
`Facet.DialogBodyHeight` and `Facet.DialogPresentation` type these options.
See [Dialog sizing](nodes/Dialog.sizing.md) for resolution scaling and the
canonical Design sample.

`Facet.Compose.cubicBezier(x1, y1, x2, y2)` returns an easing function for
Compose motion. All control points must be finite. The x coordinates must be
in `[0, 1]`; the y coordinates can produce overshoot.

Theme readers accept `Facet.ReadOnlyThemePackage`, the shallow readonly view of
`Facet.ThemePackage`. Theme authoring keeps the mutable package type. A frozen
package does not need a copy before a control reads it.

`Facet.ThemeFinish` types the `finish` field of a `Facet.ThemeDefinition`:
the edge and the depth of every plate, as a named look or as values. See
[Themes.finish](nodes/Themes.finish.md),
[Themes.character](nodes/Themes.character.md) and
[Themes.plates](nodes/Themes.plates.md).

`UI.Group` returns a native CanvasGroup. Its `groupTransparency` option accepts
a readable number and fades the children together. `Facet.GroupProps` types
its properties. See [Group](nodes/Group.reference.md) for clipping, texture
costs and Design bindings.

Use `UI.shake(targets, options?)` for brief feedback on existing tile faces.
`targets` is a `{ GuiObject }` array or a readable array. `Facet.ShakeOptions`
accepts an optional nonnegative `intensity` multiplier, default `1`.
The returned `Facet.Sequence` has `play`, `cancel`, `finish`, `running` and
`completed`. See [effect sequences](nodes/Effect-sequences.md) for restoration,
motion policy and theme tokens.

`UI.draggable` accepts a GuiObject, BasePart, or Model. For world sources, use
`Facet.WorldDragOptions` in `spec.world`. Targets can supply `worldPlacement`,
which also appears in `DropInfo`. See [world drag and drop](nodes/draggable-and-dropTarget.world.md).
Set target `placement` to supply the same logical `DropInfo.placement` as SpatialGrid.
`UI.gestureArbiter` accepts an Instance surface for shared world and UI claims.

`Facet.design()` returns the design kit: `Design` (Compose Design), `library(context)`, `controls`, `seeds` and `motion(UI)`. `motion(UI)` gives a library context the `Facet.DesignMotion` that moves designed values and plays designed sequences with the theme's motion. `Facet.DesignSequence` and `Facet.DesignPlayer` type a designed sequence and its player.

`Facet.composeDesign(options?)` returns the `Facet.DesignStudioEditorKit` that the Compose Design Studio plugin opens. `Facet.DesignStudioKit` is the read-only kit type `{ name, edit }` of Compose's design editor, where `edit` returns a handle with `dispose`. A kit from the Compose design editor and the Facet kit both have this type. It loads the design editor on first use and gives the plugin the Facet controls, the theme StyleSheet around the staged design, the Compose device profiles, and Theme and Text size previews. Pass `Facet.DesignStudioOptions` with `registry`, `samples`, and optional `stages`, `themes`, `textSizes` and `capture` to open host Designs in that workspace. For linked documents, `slotSamples` maps each Design name to its slot preview factories. Pass `extension` and `tokens` to give the workspace the game's own design kinds and token references, as `Facet.design().library` takes them, and `resolveToken` and `tokenPaths` for the canvas values and inspector list, as Compose's editor takes them; a workspace without a `registry` opens any named Design. `kit.edit(parent, name, link?)` returns the Compose editor as `Facet.DesignStudioEditor`, with `execute`, `canvas`, `session`, `nested` and `dispose`. Commands and visible controls share selections and structured readback. See [host Design workspace](nodes/Design-workspace.md).

`Facet.DesignStudioSampleBindings` types a sample's `bindings(UI, stage)` factory.
It returns resolved slots, readables and cells under the preview owner. Set
`DesignStudioOptions.theme` to a host theme package. `themes` accepts its palette
names or `Facet.DesignStudioTheme` entries: `{ name, theme }` for full packages.
Theme selection preserves mounted instances and editor history.
Set `resolution = { X, Y }` for one canvas instead of device `stages`.
Sample selection changes preview state and preserves authored source.

`Facet.DesignField` types one field of a design kind. `Facet.tag(instance, tags)` adds style tags to an instance and returns it; Compose Design emits it for a node's style tags. A game's own design tokens reach the library through `Facet.design().library({ ..., tokens = { path = "T.", require = 'local T = require(...)' } })`: colors, numbers, gaps, padding, widths and heights accept `{ token = "space.md" }`, and the source writes `T.space.md` with the require in its prelude.
See [Design library](nodes/Design-library.md).

`Facet.StyleTags` types fixed or live style tags: a string, a string list,
a readable value or a formula. `Facet.tag` replaces its own live tags and
keeps other tags on the instance. Compose owns the live subscription.
`Design.document.bindTags` binds a string or named string list input or row field.

For a native `UIGradient`, bind `Color` to a `ColorSequence` input and
`Transparency` to a `NumberSequence` input. Use `kind = "value"` and
`type = "record"` for each input. Set `luauType` to the sequence type.

`Facet.DesignContext.space = "3d"` selects Compose Design's 3D stage and an
`Instance` return type for scene documents. With `context.host`, the library
includes native `Model`, `Part`, `PointLight`, `SurfaceLight`, `Texture` and
`Decal` kinds. `Pagination` accepts
positional children, including `UIFlexItem`.

`ZoomView.preferredSelection` sets its optional console entry target. D-pad
or A on the root enters that visible selectable or the selectable nearest
the viewport centre. NavigationSplitView's divider is pointer-only.

`Facet.DesignContext.extension` accepts a `Facet.DesignExtension`. It uses
Compose Design's `extend` API to add consumer kinds and their source prelude.
`Facet.DesignKind` types a kind and its fields. `Facet.DesignResolved` types
the props that its editor builder receives. Pass the same extended library to
emit, parse, render and the Design editor. Existing kind names cannot be replaced.

`Facet.DesignContext.designs` maps kind names to `Facet.DesignRegistered`
entries. Each entry supplies a registered Design contract, source call and
builder. The builder receives the same controls, resolved props and node name.
See [registered Designs](nodes/Design-library.extensions.md#registered-designs).

`Path.points` and `RadialMenu.skin` accept whole theme tokens. A points token
can hold a list whose curve handles come from theme values. A skin token holds
the public RadialMenu skin table. Inline token expressions inside these tables
need Compose Design support; use a whole token for the table.

`Facet.review.screen(options?)` reads the live screen and reports design
patterns that make it look generic, such as facts joined in one text and
items without a visual. `review.analyze(snapshot)` is the pure form. See
[Review](nodes/Review.md).

`Facet.review.screens(targets?, options?)` opens, reviews and closes each target
in name order and returns one text report. With no targets, it finds mounted
Sheets. Pass `{ Name = presentedCell }` or targets with `open()` and optional
`close()` functions for other screens. Run it on the client during Play.
`options.root` selects the review root; `options.settle` sets the wait after
opening, in seconds (default `0.5`). Common build and runtime errors appear
once across the screens. Each target is closed after review.

`Facet.controls(runtime, options?)` returns controls for a Compose Roblox runtime.
Without options, it returns the controls provided for that runtime in the
current Compose owner or a parent owner. If no provider exists, it makes fresh
controls. Explicit options, including `{}`, always make fresh controls.

`UI.provide(body)` provides `UI` while `body()` runs and to its descendant
Compose owners. It returns the results of `body()`. A nested provider replaces
the controls for the same runtime within its scope. Controls for other runtimes
stay available. The provider uses the Compose module that made `UI`.

An editor host can set `Facet.controls(runtime, { compositionScope = stage })`
for each device stage. `compositionScope` is an optional Instance identity for
Composition region registration, separate from the LayerCollector. Compositions
in different scopes do not produce duplicate-zone warnings. Compositions in the
same scope still warn when they place regions in the same zone of one screen.
Without a scope, the screen checks keep their normal behavior. This option does
not change layout or the overlay parent.

`Facet.app` provides `app.UI` to mounted components and presented content.
`Facet.app` and `Facet.controls` accept `toastParent`, `toastMaxVisible`,
`toastQueueCapacity` and `toastPaused` to place passive notices in one stable
native host, set visible and waiting capacity, and pause reading time. These settings keep the same controls
context and do not move other overlays. See [Toast placement](nodes/Toast.position.md).
`Facet.ToastReading` supplies a renewable reading period for `UI.Toast` and
`app.presentToast`. Changed content can get full reading time while its row
keeps its queue position. See [Toast lifetime](nodes/Toast.Toast.md).
For a direct Compose mount, call the provider inside the mount:

```luau
local UI = Facet.controls(runtime, { theme = Facet.themes.neutralPackage() })
local function PortablePanel()
    local inherited = Facet.controls(runtime)
    return inherited.Button { label = "Continue" }
end
local stop = runtime.mount(function()
    return UI.provide(PortablePanel)
end, playerGui)
```

`PortablePanel` can call `Facet.controls(runtime)` to get the same controls
object, with its theme, translator, motion level, text preference, viewport
and overlay host configuration. The provider does not install a StyleSheet.

`Facet.MenuCommand` types a command menu item. `Facet.RadialAction<V>` types a
radial command. See [menu items](nodes/Menu-and-SplitButton.items.md) and
[radial items](nodes/RadialMenu.items.md).

`Facet.RadialMenuBuilder` and `Facet.AlertBuilder` type the direct call of
`UI.RadialMenu` and `UI.Alert`. Luau cannot give an explicit type argument to
an overloaded function, so assign the control to its builder type first:
`local RadialMenu: Facet.RadialMenuBuilder = UI.RadialMenu`, then call
`RadialMenu<<string>>(spec)`.

Move an existing live application onto a world surface with
[DiegeticScreen](nodes/DiegeticScreen.reference.md).

Use [cameraRig](nodes/cameraRig.reference.md) for bounded room camera input,
reset and focus presets. `Facet.CameraRigOptions`, `Facet.CameraPose` and
`Facet.CameraRig` type its options, pose and Compose-owned handle.

Use [SpatialGrid](nodes/SpatialGrid.reference.md) for keyed inventory items
with explicit cell footprints. `Facet.SpatialGridSpec<V, K>` types the control;
`Facet.SpatialPlacement` types both item positions and `DropInfo.placement`.

Use [custom transitions](nodes/Custom-transitions.md) to bind native transforms
to retained presentation progress. `Facet.Transition` and
`Facet.TransitionContext` type the options and callback context.
For pointer-driven transitions, bind a nullable Compose cell to
`Transition.progress`; native drag input holds it and clearing it resumes
the control's settlement.

Use [ButtonGuide](nodes/ButtonGuide.reference.md) for a console button legend
of commands that have no control of their own. `Facet.ButtonGuideProps` types
the control and `Facet.ButtonGuideEntry` types one entry. The Sheet `guide`
option places one on the sheet's bottom edge, and the `buttonGuides` app
option lets players hide every guide.

Theme authoring types: `Facet.RGB` types a color as `{ r, g, b }`,
`Facet.Gradient` types a theme gradient, `Facet.ThemeRule` types one StyleSheet
rule, and `Facet.ThemeRuleProperties` types the properties of that rule.
`Facet.WorldAnchorPoint` types one point of a world anchor.
`Facet.SplitColumn` names a NavigationSplitView column: `"sidebar"` or
`"detail"`.

For an action slot, use `UI.Button` with `cooldown = { remaining, total }` and
optional `charges`. `Facet.Cooldown` accepts bound numbers. `total` must be
finite and positive; `remaining` must be finite. A button with a label shows
a recharge bar along its bottom edge and takes the theme's disabled look while
it recharges with no charge left. An icon-only button shows a clockwise wipe
of the remaining fraction in the theme's scrim paint. Both follow model
updates with `motion.fast` and `motion.easing.trail`, and snap with reduced
motion. The button does not run a game timer or block the action. Bind
`enabled` to the game's availability rule. `charges` accepts a bound
nonnegative integer, including zero, and shows as a corner badge. Use `icon`,
`glyph`, and `shortcutHint` for the subject and native InputAction hint.
`icon` takes a theme icon name, an `rbx` asset, or an emoji or short symbol
that Facet draws as text.
`shortcutHint` takes an InputAction, or a cell or a function that gives one
or nil. Theme
rules can target `.facet-cooldown-track`, `.facet-cooldown-bar`,
`.facet-cooldown` (the wipe) and `.facet-charges` for separate paint.

`Facet.HelpSpec` adds optional `rows = { { label, value, tone } }`, `cost`,
`cooldown`, `flavour` and `titleTone` to the existing `title`, required `body`,
`shortcut`, `edge`, and `align`. `Facet.HelpRow` names a row. A row with an
empty `value` shows its label only. Text fields accept bound strings. A tone is
a name: the help line gets the StyleSheet tag `facet-tone-<name>`. The stock
theme colors `accent`, `positive`, `warning`, `negative` and `muted`; a game
adds rules for its own tones, such as item rarity. Include
units and labels in cost and cooldown strings. Button Help uses one pattern
for pointer dwell, native selection, and touch long-press. It uses the existing
tooltip theme, safe overlay bounds, edge flipping, and touch clearance.
Keep details brief enough for the viewport; use a Popover or Sheet for long
or interactive content.

`UI.worldSurface(layer, content)` returns a Folder to include in the mounted
tree. `layer` is a native BillboardGui or SurfaceGui. `content` builds one
Instance in a Compose portal to that layer. The portal shares Compose ownership
and the controls provider. Its StyleLink follows the nearest mounted
StyleLink, including StyleSheet replacement. The layer is borrowed: removing
the Folder removes the portal content and link, and leaves the layer standing.
Create a layer through Host in the same tree to give it the same lifetime.
Keep interactive layers in PlayerGui and set Adornee to a world target.
SurfaceGui input also requires the target's CanQuery to be true.

```luau
local Host = runtime.constructors
local layer = Host.BillboardGui {
    Adornee = Compose.static(target), Size = UDim2.fromOffset(220, 48),
    MaxDistance = 80, Active = true,
}
return Host.Folder {
    Compose.portal(playerGui, function() return { layer } end),
    UI.worldSurface(layer, function()
        return UI.Button { label = "Interact", onActivate = interact }
    end),
}
```

Use this inside the existing app mount. Native layers own world projection,
occlusion, distance limits, and input. No Facet projection loop is added.
`examples/performance/world_surfaces.luau` builds a configurable number of
nameplates under one mount and supplies a shared update command. The HUD spec
runs 64 layers and checks teardown. This is a resource and lifecycle scene;
it does not establish a device frame-time budget. Native BillboardGui and
SurfaceGui cache unchanged content; frequent text updates invalidate that
cache. Use bounded distance and update only when the displayed value changes.
[Tasks.nameplates](nodes/Tasks.nameplates.md) is the recipe for nameplates and
a world prompt. `UI.worldAnchor` projects a target after the camera moves in
each frame, and `UI.viewportPoint(container)` converts a viewport pixel to an
offset inside a container; see [worldAnchor](nodes/worldAnchor.md) and
[viewportPoint](nodes/viewportPoint.md).

`UI.gameplayInput(target, options?)` turns a gameplay `InputContext` off while
UI owns input and restores it. `UI.environment().ownsInput` is the readable
behind it. See [gameplayInput](nodes/gameplayInput.md).

## Optional consumer lint

Add `checks/lint-rules/facet_boundaries.luau` under the installed package root to Lute's `rulepaths` for components outside your host setup. The rule flags fresh `Facet.bind`, `Facet.app`, explicit controls options and manual focus or selection links. Reuse `app.UI`, or call `Facet.controls(runtime)` inside the provider. Use `UI.Dialog`, `UI.NavigationStack` or `UI.Composition` to manage navigation and Back.

Findings carry `facet-bind`, `facet-app`, `facet-controls` or `focus` as their `category`. This checks syntax. Confirm focus return and controller navigation on the mounted interface.

## Headless Lute loading

Facet requires Compose from `vendor/compose/src` under its own module. The
package that `lute pkg install --vendor` writes has no `vendor` folder: Lute
installs Compose beside Facet, for example at `.lpm/compose@v0.9.1`. A headless
Lute loader must map `<facet>/vendor/compose` to that package. `compose_mount.luau`
under the installed package root gives this mapping. It requires no other
module, so plain Lute can require it:

```luau
local fs = require("@std/fs")
local Lute = require("@verify/src/lute")
local ComposeMount = require("@facet/compose_mount")

local FACET, COMPOSE = ".lpm/facet@<commit>", ".lpm/compose@v0.9.1"
local paths = Lute.corpus.discover({
	listDir = fs.listDirectory,
	rules = { { root = FACET, pattern = "%.luau$" }, { root = COMPOSE .. "/src", pattern = "%.luau$" } },
})
local sources = ComposeMount.preload(paths, { exists = fs.exists, readFile = fs.readFileToString })
local loader = Lute.loader.new({ files = ComposeMount.files(FACET, COMPOSE, sources) })
local Facet = loader.require(FACET)
```

`ComposeMount.preload(paths, files)` reads each path one time and returns
`exists` and `readFile` functions that answer from memory. Use it for any run
that builds controls: Facet loads control families and its review module at
their first use, and a file read at that point yields inside a metamethod,
which Lute refuses. A path that was not preloaded does not exist for the
loader, and `readFile` names it in its error.

`ComposeMount.files(facet, compose, files)` wraps the `exists` and `readFile`
functions of any path-based loader. A module under `<facet>/vendor/compose`
forwards to the same module of the installed Compose, so Facet, your code and
the Compose design editor load one Compose. `ComposeMount.resolve(facet, compose)`
returns the path function alone, and `ComposeMount.rojoTree(facet, compose)`
returns the Rojo `default.project.json` subtree that maps `vendor/compose/src`
under Facet for sibling `lpm` installs. Facet's own tests load Facet through this
mapping.

`headless.luau` under the same root gives the simulated engine and a smoke
test, with Verify as the engine. It requires no other module:

- `Headless.world(verify, options?) -> World`. `verify` is
  `{ lute = require("@verify/src/lute"), roblox = require("@verify/src/roblox") }`.
  The world has `engine` (for `Facet.Roblox.createRuntime`), `types` (for the
  `types` option), `environment` (Verify's environment: `poke`, `step`,
  `childrenOf` and its other members), `new(className)`, `step(seconds, frames?)`,
  which runs the frame phases and the frame clock, `stepPhase(name, seconds)`
  for one named phase such as `"RenderStep"`, `census() -> { live, connections }`
  and `services()`, which returns one `GuiService` and one `UserInputService`
  for the world.
- `Headless.mountEach(Facet, world, screens, options?) -> MountReport` mounts
  each `(UI, presented, app) -> Instance` function, opens and closes it,
  records each surface that fails to build and checks that teardown leaves no
  object and no connection.

[Test a screen without Studio](../guide/getting-started.md#test-a-screen-without-studio)
has a complete script and the report fields.

Lute resolves `@self/` and `../` requires only on disk, so `require("@facet")`
in a plain `lute run` cannot reach Compose without such a loader. This mapping
is not necessary when Lute can install a dependency inside the package that
requires it, at a path that the package declares.
