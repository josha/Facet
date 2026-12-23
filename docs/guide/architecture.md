# Architecture

## The control factory

`Facet.controls(runtime, options)` creates control constructors for a Compose Roblox runtime, returning native Instances whose properties, events, children, and cleanup Compose owns directly.

Without options, `Facet.controls(runtime)` reads a Facet-owned `Compose.createContext` and returns the provided controls (or creates fresh ones if none). Explicit options (including `{}`) always create fresh controls. Control families lazy-load on first member read; iterating loads all families. `require(Facet)` does not load the design kit until `Facet.design()` runs.

`UI.provide(body)` supplies controls to `body()` and descendant owners via `context.provide` (nested providers override for the same runtime). `Facet.app(options)` prepares runtime, controls, ScreenGuis, and one shared StyleSheet via `runtime.mount`, providing `app.UI`. `app.dispose()` disposes the runtime only if `Facet.app` created it. Direct Compose mounts call `UI.provide` and manage their own StyleSheet.

## The data path

Data flows one way: model cell -> Compose binding -> native Instance property. Roblox handles layout and paint with no Facet node tree, dirty queue, or renderer. Compose owns observation, clocks, scheduling, and readiness; Facet adds control policy (e.g., waiting for text/overlay bounds before reveal).

Callbacks update cells; property functions read via `use` without rebuilding screens. Direct native writes for input, selection, or scroll policy must have a Compose owner and never duplicate model state.

## Composition

- `Host = runtime.constructors` for engine objects (ScreenGui, SurfaceGui, BillboardGui, ViewportFrame, UIListLayout, UIGridLayout, constraints).
- `Compose.show`, `Compose.keyed`, `Compose.portal`, `Compose.LayerStack` for structure.
- Compose animation APIs for motion.

UI and 3D content share one runtime and ownership model. Create optional theme art lazily with `Compose.show` and retain reusable art for theme switches so plain themes avoid unnecessary subscriptions.

Use known container widths initially, keep content while bounds are zero, and update on the next frame via `ctx.observe` and `ctx.afterLayout` (never read layout inside a layout change signal; overlay placement and responsive forms can settle one frame later). `UI.Composition` picks `UI.Region` forms from Roblox-measured bounds and ranks without a separate resize loop.

## First frame

Facet reveals content at its styled, wrapped, measured size on its first visible frame without shifting existing UI (beyond layout room).

Because Roblox applies StyleSheets one frame late to nodes parented after the style pass (where Compose runs), `src/ui/first_frame.luau` hides post-live subtrees in `Facet.app` screens with an invisible styled probe Frame until `GetStyled` confirms styling (at most 1 frame, or `LIMIT` frames without a StyleSheet). Descendants, moved nodes, and collection rows are not held separately; selection requests wait for reveal.

`Composition` regions hold themselves when appearing or measuring empty, applying live form sizes before showing; while held, other regions ignore them and move in one step on reveal. Dropped regions wait in the visible `Dropped` Frame so Roblox keeps measuring them. Zone frames sum their regions' chosen form sizes so appearing regions land at settled positions. Idle screens have zero per-frame cost (one `DescendantAdded` and `DescendantRemoving` connection per screen; frame connection only while held).

## Virtual collections

Virtual controls pass viewport facts and measured sizes to `Compose.OrderedCollection` and reuse rows via Compose `Pool`, applying `desiredOffset` to `CanvasPosition`.

## Control-specific policy

Facet keeps algorithms only where Roblox lacks equivalents (radial choices, validation, adaptive presentation), applied through native selection and input contexts with no custom focus graph.

## Host seams

Facet reads/writes selection only through `ctx.selection` (`src/ui/host_selection.luau`): `get` prefers `GuiService.SelectedCoreObject` over `SelectedObject`; `set` targets `SelectedCoreObject` under `CoreGui` (when permitted) else `SelectedObject`; `changed` and `observe` follow both. The `selection-seam` check bans direct use in `src`.

`environment.safeInsets` provides numeric safe areas from `GuiService:GetInsetArea` (plus core bar/safe-zone offsets for core scripts). Layout uses `ScreenGui.ScreenInsets`.

## Input routes

Facet receives input via the Input Action System (IAS) or GuiObject events—controls never connect or poll `UserInputService` directly. Under Server Authority, contexts inside `Player` replicate and error on the server, so Facet places all UI contexts in client-made `ReplicatedStorage.FacetInput` (outside `Player`).

Shared input modules:
- `ctx.action` (`context_actions.luau`): creates control InputActions in `FacetInput` while visible and interactable.
- `pointer_service.luau`: shared `FacetPointer` context for mouse/touch positions and world mouse presses.
- `pointer_follow.luau`: tracks presses begun on controls via `InputObject`, `FacetPointer`, and `multi_touch`.
- `activation.luau`: prevents one press from activating two controls.
- `listener_calls.luau`: invokes all shared-dispatch listeners even if one errors, reporting failures after.
- Measured fallbacks (one shared `UserInputService` connection set each) for inputs Studio proved IAS does not deliver:
  - `reserved_keys.luau`: Escape (taken by Roblox menu) and Tab (only reaches IAS when PlayerList CoreGui is off).
  - `selection_keys.luau`: arrows, Return, W/A/S/D, D-pad, stick, ButtonA, ButtonR2 (consumed by native navigation while a GuiObject is selected), plus live key/stick state.
  - `outside_press.luau`: presses/touches on Active GuiObjects, buttons, or TextBoxes; mouse wheel `Position.Z` (IAS gives rate only); plugin mouse movement (`FacetPointer` does not run in plugins).
  - `multi_touch.luau`: touches in ScrollingFrames or Active GuiObjects; second-finger zeroing of IAS Touch/Bool actions to `(-1, -1)`/false; pinch center and ratio (IAS gives rate only); engine-wide `TouchLongPress` for non-Active help anchors.

`preferred_input.luau` also reads `UserInputService` to hold back keyboard `PreferredInput` switches while only modifiers are held. Non-route members (`GetFocusedTextBox`, `GetLastInputType`, `PreferredInput`, `TouchEnabled`, TextBox/window focus, gamepad connections, on-screen keyboard, `GetStringForKeyCode`) are unrestricted.

Adding a `UserInputService` route requires a Studio measurement proving IAS misses it, a fallback function, and an exact-count `FALLBACKS` row in `tools/facet/checks/input_routes.luau`. The `input-routes` check enforces exact counts and bans `ContextActionService` in `src`.
