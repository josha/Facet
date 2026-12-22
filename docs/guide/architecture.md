# Architecture

## The control factory

`Facet.controls(runtime, options)` makes the control constructors for one
Compose Roblox runtime. A control constructor uses the native constructors of
that runtime and returns an Instance. Compose owns the properties, events,
children and cleanup directly.

Without options, `Facet.controls(runtime)` first reads a Facet-owned
`Compose.createContext` for that Compose module. It returns the same controls
object that a provider supplies for the runtime. If none exists, it makes fresh
controls. Explicit options, including `{}`, always make fresh controls.

The controls object loads a control family when code first reads one of its
members. For example, the first read of `UI.Button` loads only the Button
modules. Families that the game does not read stay unloaded. An iteration over
the controls object loads all families. `require(Facet)` does not load the
design kit. The first call to `Facet.design()` loads it.

`UI.provide(body)` uses `context.provide` to supply the controls to `body()`
and its descendant owners. A nested provider replaces the controls for its
runtime. Other runtimes keep their provided controls. Compose owns the provider
scope and cleanup; Facet does not walk owners or native Instance parents.

`Facet.app(options)` prepares that runtime, the controls, native ScreenGuis
and one StyleSheet that all its mounts share. Its mounts use `runtime.mount`. It does not add a scene
graph or a scheduler. `app.dispose()` stops its mounts and disposes a runtime
only when the app created it. A caller-supplied runtime remains caller-owned.
The app provides `app.UI` around mounted components and presented content.
Consumers that mount with Compose directly call `UI.provide` inside their mount.
They still own StyleSheet installation.

## The data path

Data moves in one path: model cell, then Compose binding, then native Instance
property. Roblox does the layout and the paint. There is no intermediate Facet
node, dirty queue or renderer. Compose owns property observation, clocks,
scheduled work and readiness tracking. Facet supplies control policy to those
mechanisms, such as waiting for native text and overlay bounds before reveal.

Callbacks command model cells. Property functions read those cells through
`use`; a resize or model update changes the bound native properties without
rebuilding the screen. Direct native writes inside a control can apply input,
selection or scroll policy. Their subscriptions and work must have a Compose
owner; they must not create a second source of model state.

## Composition

- Use `Host = runtime.constructors` for engine objects. Examples are ScreenGui,
  SurfaceGui, BillboardGui, ViewportFrame, UIListLayout, UIGridLayout and
  constraints.
- Use `Compose.show`, `Compose.keyed`, `Compose.portal` and
  `Compose.LayerStack` for composition.
- Use the Compose animation APIs for motion.

UI and 3D content use the same runtime and the same ownership rules.

Create optional decoration with `Compose.show` when the theme first needs it.
Retain reusable art for later theme changes. A plain reactive theme must not
allocate image bounds and geometry subscriptions before it has image art.

Use known container width when a control first creates responsive content.
Keep that content while native bounds are zero during mounting. Native size
observations correct the layout when bounds arrive. In a game, Facet reads
geometry on the next frame through Compose frame observation. It does not read
layout inside a layout change signal, because the engine fires these signals
during its layout pass. `ctx.observe` frames the geometry properties, and
`ctx.afterLayout` moves the work of a raw signal handler to the next frame.
Overlay placement and responsive forms can change one frame after the bounds
change.

`UI.Composition` selects among the native forms supplied to `UI.Region`.
Roblox measures the forms. Facet uses their bounds and declared ranks to
choose a form, land a top-bar region or drop an optional region. This is HUD
adaptation policy, not a replacement for native layout or text measurement.
The model supplies the forms; it does not run a separate resize loop.

## First frame

Whatever Facet shows is at its styled, wrapped and measured size on its first
visible frame. Showing it moves nothing that was already on screen, except
where the layout gives it room.

The engine applies StyleSheet rules to a newly parented instance one frame
late when the instance arrives after the frame's style pass. Compose builds
reactive content on its frame signal, which is after that pass. Explicit
property writes take priority over StyleSheet rules, so Facet does not copy
theme values onto instances.

On a live client, `src/ui/first_frame.luau` holds each subtree that a screen
of `Facet.app` receives after it is live. It sets the root of the subtree to invisible and
adds a probe. The probe is an invisible Frame that has a rule in the theme
StyleSheet. The engine styles and measures hidden instances. When the probe
reads styled through `GetStyled`, the subtree is styled too, and Facet shows
the root again. The hold is one rendered frame at most. If no Facet StyleSheet
reaches the screen, the hold ends after `LIMIT` frames. The descendants of a
held root are not held separately. A node that moves inside the screen is not
held. A collection row is not held, because the collection controls its own
reveal. A selection request for a held target waits for the reveal.

A Composition region applies the same hold to itself when it becomes present,
and when content arrives while its shown form measures empty. The region is
hidden as one unit while its forms are styled and measured. When it shows, it
sets each form's size from the live measurement. Then the form choice and the
region size are correct on the first visible frame. While a region is held,
the layout leaves it out: the other regions keep their forms and places until
it shows, and then they move on the frame it appears, in one step.
While a region is dropped, its forms wait in the empty, visible `Dropped`
Frame of the composition. There the engine still measures them, so the region
comes back when a form fits again.
A zone is placed by its anchor from its own size. The engine settles an
automatic size one layout pass after the content changes, so each zone frame
also takes the size that its regions' chosen forms add up to. A region that
appears is placed at its settled position on its first visible frame.

The hold uses no work on each frame when nothing is held. One
`DescendantAdded` and one `DescendantRemoving` connection exist for each
screen. A frame connection exists only while a hold is active.

## Virtual collections

The virtual controls give native viewport facts and measured content sizes to
`Compose.OrderedCollection`. Compose calculates placement, extent, identity and
anchor adjustments. The control applies `desiredOffset` to `CanvasPosition`.
Compose pools own the reusable row containers. Facet has no separate prefix
index or anchor algorithm.

## Control-specific policy

Facet keeps an algorithm only when the platform has no equivalent. Examples are
radial choices, value validation and adaptive presentation. Native selection
and input contexts apply these policies. There is no general Facet focus graph.

## Host seams

Facet reads and writes the native selection only through `ctx.selection` in
`src/ui/host_selection.luau`. `get` returns `GuiService.SelectedCoreObject`
when it holds an object, else `GuiService.SelectedObject`. `set` writes
`SelectedCoreObject` for a target under `CoreGui`, and `SelectedObject` for
other targets. `changed` and `observe` follow both properties. A script that
cannot read or write `SelectedCoreObject` (a game script or a plugin) uses
`SelectedObject` for all targets. The `selection-seam` check rejects a direct
use of either property in `src`.

`environment.safeInsets` is the one value for code that needs the safe area
as numbers. Its sources are `GuiService:GetInsetArea`, and for a core script
the bar sizes and the safe zone offsets. Layout uses the native
`ScreenGui.ScreenInsets` instead.

## Input routes

Facet takes keys, buttons, sticks, pointer and touch through the Input Action
System (IAS) or through the events of its own GuiObjects. A control does not
connect `UserInputService` input events or poll its input state.

Under Server Authority, an InputContext inside a Player is that player's
simulation input. The engine sends its state to the server, and the server
logs an error for each context that the client made. Facet's input is local UI
input. Thus every context that Facet makes goes in one client-made Folder,
`ReplicatedStorage.FacetInput`, outside the Player. There, a context fires,
sinks lower priorities and sends nothing to the server. Code that looks for a
Facet context looks in `FacetInput`, not in the PlayerGui.

A control uses these shared modules instead of `UserInputService`:

- `ctx.action` (`context_actions.luau`) makes the control's InputActions in
  `FacetInput`, available while the control's node is visible and
  interactable.
- `pointer_service.luau` shares one `FacetPointer` context for each control
  context. It gives mouse and touch positions and the mouse presses that
  begin on the world.
- `pointer_follow.luau` follows a press that began on a control: a mouse press
  through its InputObject and `FacetPointer`, a touch through its InputObject
  and `multi_touch` contacts.
- `activation.luau` keeps one press from activating two controls: a control
  that consumes a press marks it, and the mark clears at the next press.
- `outside_press.luau`, `multi_touch.luau`, `reserved_keys.luau` and
  `selection_keys.luau` are the measured fallbacks below. Each one keeps one
  set of connections per `UserInputService` and shares it among its
  listeners.
- `listener_calls.luau` calls every listener of a shared dispatch, also when
  one fails, and reports the failures after the last call.

The measured fallbacks are the only `UserInputService` input routes. Each one
exists because a Studio measurement showed that IAS does not deliver that
input:

- `reserved_keys.luau`: Escape never reaches an InputAction, because the Roblox
  menu takes it. Tab reaches one only while the PlayerList CoreGui is off.
- `selection_keys.luau`: while a GuiObject is selected, native navigation
  takes arrows, Return, W/A/S/D, the D-pad, the stick, ButtonA and ButtonR2
  before IAS, and no sink stops it. The module also reads live key and stick
  state, which is correct when `SelectedObject` changes.
- `outside_press.luau`: a press or touch that begins on an Active GuiObject,
  a button or a TextBox never reaches IAS. IAS gives the mouse wheel only as
  a rate, the delta divided by the frame time, so the amount of a notch or a
  trackpad scroll is lost. The module gives the wheel's `Position.Z`.
  `FacetPointer` does not run in a plugin host, so there a followed mouse
  press takes its movement from this module.
- `multi_touch.luau`: a touch that begins in a ScrollingFrame or on an Active
  GuiObject never reaches IAS. A second finger sets every Touch position and
  Bool action to (-1, -1) and false. IAS gives a pinch only as a rate, without
  its centre or ratio. `GuiObject.TouchLongPress` fires only on Active
  objects, so a help anchor that is not a button uses the engine-wide
  `TouchLongPress`.

`preferred_input.luau` also reads `UserInputService` input. It is not a
control's route: it holds back a `PreferredInput` change to keyboard while
only modifier keys are down. IAS cannot see a mouse button that is held over
a control.

Other `UserInputService` members are not input routes, and any module can use
them. Examples are `GetFocusedTextBox`, `GetLastInputType`, `PreferredInput`,
`TouchEnabled`, the TextBox and window focus events, the gamepad connection
events, the on-screen keyboard properties and `GetStringForKeyCode`.

A new `UserInputService` input route needs three things: a Studio measurement
that shows IAS does not deliver the input, a function in a fallback module,
and a row in `FALLBACKS` in `tools/facet/checks/input_routes.luau` with the
exact count and the measured reason. The `input-routes` check enforces this
in `src`. It fails on a route outside the list, on a use over a row's count
and on a row whose count is higher than the uses. It also fails on a
`ContextActionService` binding anywhere in `src`.
