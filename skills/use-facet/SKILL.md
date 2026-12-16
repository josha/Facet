---
name: use-facet
description: Design, build and refine Roblox game UI and Studio plugin interfaces with Facet, including touch, pointer and controller use. Load it before you build or change any Facet UI, a game HUD or a small edit included.
---

# Use Facet

**Design the interface first, then choose the controls that realize it.**

Facet supplies behavior: input, focus, navigation, adaptive layout and state
paint. The product supplies character through one authored theme and its own
composition. Aim for one build that looks like this product and works on a
phone, a tablet, a desktop and a television.

## UI scope

Facet owns the interface. Facet ships 48 standard icons that draw in theme
color at every size — use those names before making icon art. Generate art for
UI roles the set does not cover (game-specific icons, control surfaces,
textures, selection marks). The game-building agent owns the world,
environments, characters, vehicles and their rendering; displaying that
content in `UI.Image` or `UI.Stage` does not make its creation a Facet task.
Keep a gameplay HUD transparent to the world unless the brief asks for a
covering surface; abstract UI backgrounds and control materials remain UI art.

## Size the work

| Request | Route |
| --- | --- |
| A small edit to an established interface | Reuse its decisions and check affected states. Go to [Find the implementation route](#find-the-implementation-route). |
| A new interface or visual redesign | Steps 1 to 5 below. Settle theme + first screen before repeating patterns across remaining routes. |
| A new interface with a reference from the user | [Start from the reference](references/concept-and-art.md#start-from-the-reference) says how much the reference fixes. Then do steps 2 to 5. |
| A game that already has an interface: replace, improve or extend | [An existing game](references/existing-game.md) says how much of its look is fixed. Then do steps 2 to 5, one screen at a time. |
| Open brief with image generation or concept exploration | Follow [concept and art](references/concept-and-art.md) and [rendered alternatives](references/game-themes.md#resolve-the-whole-composition) for step 1, then steps 2 to 5. |
| A wireframe, functional spike or host-style tool | Stop at the stated scope; keep the host's conventions. |

Identify the user's decision, accepted outcome and return path. Preserve the
brief, existing behavior, art direction and working routes. Support touch,
pointer, gamepad and both phone orientations unless restricted (a Studio
plugin supports only its host). Report the sizes and inputs you tested; a
limited test is not general coverage. Everything you read stays in context for
every subsequent turn: rely on the Quick reference below first, read deep
reference sections only when needed for the step in hand, and batch
`FacetDocs` searches for options not listed here.

## Quick reference

### App mount, Compose state and native Host

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local app = Facet.app({ name = "MyGame", theme = Facet.themes.neutralPackage() })
local UI = app.UI
app.mount(function()
	return UI.ZStack "Root" {
		width = "fill",
		height = "fill",
		UI.Card("Power") { title = "Power", glyph = "bolt", badges = { leading = { label = "New" } } },
	}
end)
script.Destroying:Connect(app.dispose)
```

- Use `local C = Facet.Compose` for state and `local Host = Facet.host(app.runtime)` for native constructors.
- `C.cell(v)` (`use(c)` in property functions, `c:peek()` in callbacks, `c:set(v)` / `c:update(fn)`), `C.formula(function(use: Facet.Use) ... end)`, `C.show(cond, build, fallback?)`, `C.switch(src, branches, fallback?)`, `C.fragment(function() return rows end)` (static builder, no `use`), `C.watch(fn)` (call inside `app.mount`), `C.cleanup(fn)`, `C.static(obj)`.
- `C.keyed({ from = list, key = function(item, i) return item.id end, render = function(itemCell, indexCell, key) ... end })` (omit `key` for item identity or supply a function on `C.keyed`; `VirtualList`/`VirtualGrid` also accept a field name string).
- Call a control as `UI.VStack "Card" { ... }` only with a string literal; a computed name needs parentheses, `UI.VStack(row.id) { ... }`.
- Always use `app.UI` inside `app.mount(...)`. Put `table.unpack(rows)` last in a constructor or use `C.fragment`. Keep durable state outside disposable pages. Type option lists explicitly (`local actions: { Facet.DialogAction } = { ... }`) so Luau does not widen string literals.
- `Facet.themes.define(spec)` validates synchronously in Edit mode and returns `theme, report` (`report.ok`, `report.errors`, `report.advice`). Theme metrics in `strokes`, `radii`, `iconSizes`, `targetSizes` and `metrics.controls` must be numbers only.

### Core controls

| Control | Selected Facet props |
| --- | --- |
| `UI.Composition` | `gap: (number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string)?`, `padding: ((number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string) \| Sides)?`, `rows: Input<("match" \| "fit")>?`, `topbar: ValueBoolean?` |
| `UI.Region` | `zone: ("topLeft" \| "top" \| "topRight" \| "left" \| "center" \| "right" \| "bottomLeft" \| "bottom" \| "bottomRight" \| "topbar" \| "action")`, `rank: number`, `leading: boolean?`, `trailing: boolean?`, `mayDrop: boolean?`, `reveal: boolean?`, `label: string?`, `icon: string?` |
| `UI.VStack` | `width: Input<(number \| "fill" \| "hug")>?`, `height: Input<(number \| "fill" \| "hug")>?`, `maxWidth: ValueNumber?`, `gap: Input<(number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string)>?`, `padding: Input<((number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string) \| Sides)>?`, `align: Input<("start" \| "center" \| "end" \| "stretch")>?`, `distribute: Input<("start" \| "center" \| "end" \| "spaceBetween" \| "spaceAround" \| "spaceEvenly")>?`, `surface: ("surface" \| "panel" \| "pane")?` |
| `UI.HStack` | `width: Input<(number \| "fill" \| "hug")>?`, `height: Input<(number \| "fill" \| "hug")>?`, `maxWidth: ValueNumber?`, `gap: Input<(number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string)>?`, `padding: Input<((number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string) \| Sides)>?`, `align: Input<("start" \| "center" \| "end" \| "stretch")>?`, `distribute: Input<("start" \| "center" \| "end" \| "spaceBetween" \| "spaceAround" \| "spaceEvenly")>?`, `surface: ("surface" \| "panel" \| "pane")?`, `wrap: ValueBoolean?` |
| `UI.ZStack` | `width: Input<(number \| "fill" \| "hug")>?`, `height: Input<(number \| "fill" \| "hug")>?`, `padding: Input<((number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string) \| Sides)>?`, `alignH: Input<("start" \| "center" \| "end")>?`, `alignV: Input<("start" \| "center" \| "end")>?` |
| `UI.AdaptiveStack` | `width: Input<(number \| "fill" \| "hug")>?`, `gap: Input<(number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string)>?`, `axis: Input<"x" \| "y">?` |
| `UI.Grid` | `width: Input<(number \| "fill" \| "hug")>?`, `minCellWidth: number?`, `gap: Input<(number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string)>?` |
| `UI.Spacer` | `minLength: Input<(number \| ("xs" \| "s" \| "m" \| "l" \| "xl") \| string)>?` |
| `UI.Sheet` | `title: ValueString?`, `isPresented: ValueBoolean`, `onPresentedChange: ((boolean) -> ())?`, `placement: ("automatic" \| "adaptive" \| "bottom" \| "side" \| "center")?`, `width: Input<("automatic" \| "narrow" \| "wide")?>?`, `detents: { read [number]: ("medium" \| "large" \| "hug" \| { read id: string, read fraction: number, read height: nil } \| { read id: string, read fraction: nil, read height: number }) }?`, `actions: { read [number]: Action }?`, `closeButton: (boolean \| ValueString)?`, `content: (Instance \| (GuiObject \| (GuiButton \| TextButton \| ImageButton) \| GuiLabel \| TextLabel \| ImageLabel \| Frame \| ScrollingFrame \| CanvasGroup \| TextBox \| ViewportFrame \| VideoFrame) \| (() -> Instance)) \| (() -> Child)` |
| `UI.Dialog` | `title: ValueString?`, `isPresented: ValueBoolean`, `onPresentedChange: ((boolean) -> ())?`, `content: (() -> Instance)?`, `actions: { read [number]: DialogAction }?` |
| `UI.Popover` | `isPresented: ValueBoolean`, `onPresentedChange: ((boolean) -> ())?`, `trigger: (GuiButton \| TextButton \| ImageButton)?`, `source: (GuiObject \| { node: GuiObject } \| { rect: Rect })?`, `closeButton: boolean?`, `content: (() -> Instance) \| (() -> Child)` |
| `UI.Callout` | `anchor: (GuiObject \| (GuiButton \| TextButton \| ImageButton) \| GuiLabel \| TextLabel \| ImageLabel \| Frame \| ScrollingFrame \| CanvasGroup \| TextBox \| ViewportFrame \| VideoFrame)`, `title: ValueString?`, `content: (Instance \| (GuiObject \| (GuiButton \| TextButton \| ImageButton) \| GuiLabel \| TextLabel \| ImageLabel \| Frame \| ScrollingFrame \| CanvasGroup \| TextBox \| ViewportFrame \| VideoFrame) \| (() -> Instance))?`, `steps: { index: number, count: number }?`, `actions: { read [number]: Action }?`, `closeButton: boolean?`, `onRetire: (("featureUsed" \| "seen" \| "dismissed" \| "tapAway" \| "action")) -> ()` |
| `UI.NavigationStack` | `path: Value<{ NavigationEntry<P> }>`, `root: NavigationDestination<P>`, `destinations: { [string]: NavigationDestination<P> }`, `backLabel: ValueString?` |
| `UI.Card` | `title: ValueString`, `caption: ValueString?`, `image: ValueString?`, `artwork: (() -> GuiObject)?`, `glyph: string?`, `badges: CardBadges?`, `onActivate: ((input: InputObject?) -> ())?`, `primaryAction: CardAction?`, `reveal: ("automatic" \| "always")?` |
| `UI.Stage` | `content: (( runtime: Runtime, world: WorldModel, live: ReadOnlyValue<boolean> ) -> (() -> ())?)?`, `camera: Camera \| Input<CFrame>?` |
| `UI.RadialMenu` | `label: ValueString?`, `items: Input<{ RadialItem<V> }>`, `isPresented: Value<boolean>?`, `holdAction: InputAction?`, `launcher: boolean?` |
| `UI.Button` | `label: ValueString?`, `icon: ValueString?`, `name: ValueString?`, `appearance: (ValueString \| Input<string?>)?`, `enabled: ValueBoolean?`, `selected: ValueBoolean?`, `shortcutHint: Input<InputAction?>?`, `onActivate: ((InputObject?, number?) -> ())?` |
| `UI.Text` | `text: ValueString`, `textRole: Input<("caption" \| "label" \| "body" \| "heading" \| "title" \| "control" \| "strong" \| "numeral")>?`, `wrap: ValueBoolean?` |
| `UI.Label` | `icon: string?`, `iconRole: ("info" \| "success" \| "warning" \| "error" \| "accent" \| "neutral" \| "contrast")?`, `title: ValueString` |
| `UI.Badge` | `label: Input<string?>?`, `status: Input<("neutral" \| "info" \| "success" \| "warning" \| "error" \| "accent" \| "voice" \| "contrast")>?` |
| `UI.Picker` | `options: Input<PickerOptions<V>>`, `selected: Value<V> \| Value<{ [V]: boolean }>`, `onChange: ((V) -> ())? \| (({ [V]: boolean }) -> ())?`, `style: ("automatic" \| "menu" \| "navigationLink" \| "segmented" \| "inline" \| "radioGroup" \| "cards")?` |
| `UI.Slider` (cell) | `value: Value<number>`, `min: number?`, `max: number?`, `step: ValueNumber?`, `onChange: ((number) -> ())?`, `label: ValueString?` |
| `UI.Toggle` (cell) | `value: Value<boolean>`, `onChange: ((boolean) -> ())?`, `label: ValueString?`, `presentation: ("switch" \| "checkbox" \| "button")?` |
| `UI.Chip` (cell) | `label: ValueString?`, `selected: Value<boolean>`, `onToggle: ((boolean) -> ())?` |
| `UI.ProgressView` | `value: ValueNumber?` |
| `UI.Avatar` | `name: ValueString`, `userId: Input<number?>?`, `icon: Input<string?>?` |
| `UI.TextInput` (cell) | `value: Value<string>`, `placeholder: ValueString?`, `presentation: ("plain" \| "search")?` |
| `UI.Divider` | `axis: ("x" \| "y")?` |

### Using controls

Rows marked **cell** show the writable-cell variant. Use `C.cell(initial)` for a `Value<T>`. See each control’s props page for callback and range variants.

- Use one Composition per HUD. Pass Region its primary child and optional compact child in that order. Use a rank from 1 to 5. Set `reveal = false` when the compact child handles interaction itself.
- Use native `Size` on leaves. For a wrapping HStack, fill the width. Use `alignH` and `alignV` on ZStack. Use AdaptiveStack for panes that stack on narrow screens and Grid for a responsive column count.
- **Touch sheets** can show a drag handle instead of an X. Set `closeButton = true` on a dismissible Sheet with a visible header for a visible Close target in place of the handle. Keep the built-in Back and scrim dismissal paths. Use a hug detent for short sheets.
- Give Popover exactly one trigger or source. Anchor Callout to a GuiObject and put actions such as Skip in its actions list. Clone the NavigationStack path before changing it.
- Card badges need media. Pass a built-in icon name as a string, as in the mount example. Keep the badges table static and bind the label or status inside each badge.
- Size Stage responsively for short landscapes. Give each RadialMenu entry a unique string ID and bind the menu's presentation directly.
- Name icon-only buttons. Use a native InputAction for a shortcut hint. Use Text when a title can be empty. Use a writable selection cell with a segmented Picker.

### Minimal `Facet.themes.define` skeleton & verified fonts

Verified `rbxasset://fonts/families/<Name>.json` families: `Sarpanch`, `TitilliumWeb`, `Michroma`, `Orbitron`, `FredokaOne`, `GothamSSm`, `SourceSansPro`, `Montserrat`, `Oswald`, `RobotoMono`, `PressStart2P`, `Bangers`.

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local function rgb(r: number, g: number, b: number)
	return { r = r / 255, g = g / 255, b = b / 255 }
end
local display = "rbxasset://fonts/families/Sarpanch.json"
local reading = "rbxasset://fonts/families/TitilliumWeb.json"
local theme, report = Facet.themes.define({
	base = Facet.themes.neutralPackage(),
	identity = { id = "my-theme", displayName = "My Theme" },
	style = {
		defaultTheme = "Dark",
		themes = { {
			name = "Dark",
			colors = {
				surface = rgb(14, 18, 34), surfaceStrong = rgb(24, 30, 54), content = rgb(242, 246, 255),
				accent = rgb(0, 212, 255), onAccent = rgb(8, 12, 24),
				success = rgb(34, 211, 138), onSuccess = rgb(8, 22, 16),
				warning = rgb(250, 189, 47), onWarning = rgb(26, 18, 6),
				danger = rgb(248, 81, 110), onDanger = rgb(18, 10, 14),
			},
			extra = {
				control = rgb(30, 38, 68), controlHover = rgb(40, 50, 88), controlPressed = rgb(22, 28, 52),
				controlSelected = rgb(0, 212, 255), onSelected = rgb(8, 12, 24),
				contentSecondary = rgb(168, 184, 214), hairline = rgb(62, 80, 126),
			},
		} },
	},
	metrics = {
		radii = { panel = 12, control = 8, pill = 999 },
		typography = {
			title = { size = 32, font = { family = display, weight = "Bold" } },
			heading = { size = 22, font = { family = display, weight = "Bold" } },
			numeral = { size = 30, font = { family = display, weight = "Bold" } },
			strong = { size = 16, font = { family = reading, weight = "Bold" } },
			label = { size = 15, font = { family = reading, weight = "Bold" } },
			body = { size = 16, font = { family = reading, weight = "Regular" } },
			caption = { size = 13, font = { family = reading, weight = "Regular" } },
		},
	},
	finish = {
		edge = { width = 2, role = "accent", controls = { width = 1, role = "hairline" } },
		depth = { lift = 0, glow = 14, sheen = 0.16, role = "accent", controls = { lift = 0, glow = 0 } },
	},
})
assert(report.ok and theme)
```

### Valid `Icons.names` (47 public names)

`bag`, `bolt`, `calendar`, `car`, `chat`, `check`, `checkmark`, `chevron.down`, `chevron.first`, `chevron.last`, `chevron.leading`, `chevron.trailing`, `chevron.up`, `chevron.up.chevron.down`, `clock`, `close`, `coin`, `crown`, `decrement`, `edit`, `flag`, `gem`, `gift`, `heart`, `increment`, `lock`, `menu`, `more`, `mute`, `person`, `settings`, `speaker`, `star`, `status.error`, `status.info`, `status.success`, `status.warning`, `timer`, `trash`, `trophy`, `view.grid`, `view.list`, `view.table`, `volume`, `vote.down`, `vote.up`, `wrench`. Register custom icons in your theme.

## 1. Settle the concept, then the theme

### Write the card

Write a concise ~10-line direction card as a comment at the head of your theme
module before any other UI code (premise, lead, ground, palette, type, shape
and edge, controls, signature, response). State concrete quantities rather than
adjectives, replace generic genre defaults, and verify at least 5 departures
from Neutral (unless the brief asks for a quiet host-style tool). Full rules
for references, concept art, image vs native decisions, theme construction and
`app.specimen()` comparison live in
[concept, art and theme specimen](references/concept-and-art.md).

State `finish` explicitly in every theme ([Finish](references/finish.md)),
validate with `Facet.themes.define(theme)` in Edit (`report.ok == true`, fix
`report.errors` and review `report.advice`). When an image tool or capture
viewer is available, compare `app.specimen()` beside the concept/reference
before building screens; when no capture viewer is available, validate the
theme in Edit and proceed directly to the first playable screen.

## 2. Build the first screen

Mount the primary playable task with the authored theme, real data and working
controls. Give every modal or destination a real Facet owner (`Composition`,
`Sheet`, `Dialog`, `Popover`, `NavigationStack`, `TabView`) so Facet handles
focus entry/return, Back/gamepad B and `suspendGameplay = true`. Never swap
screens with `C.show` without an owner, and never search descendants to set
`GuiService.SelectedObject` manually.

Design shared builders for your product (records, stat readouts, peer action
groups, visual swatches/previews):
- **Use wide surfaces well:** On wide screens (`width = "wide"` sheets or
  full destinations), arrange preview + details/controls in two columns
  (`UI.AdaptiveStack` or `UI.HStack`) or a `UI.Grid` so collections and actions
  stay visible above the fold instead of stacking tall in one corner.
- **Visual clarity:** Render real color swatches (colored tiles/dots with
  `BackgroundColor3`) for color pickers rather than uniform text-only pills;
  use `UI.Avatar` (`userId` for players, distinct `icon` for non-player rows)
  in rosters/standings; use `numeral` role with a caption for watched values
  instead of joining facts into one body sentence.
- **Text:** Reserve `wrap = true` for sentences; keep names, values, labels
  and headings on one line with explicit `textRole`.

Full construction layers and the three countable completion tests live in
[building, fitting and reviewing screens](references/screen-craft.md#build-the-first-screen)
and [know when it is done](references/screen-craft.md#know-when-it-is-done).

## 3. Make one build fit every screen

Adapt from room, not device names: call `local env = UI.environment()` once
and prefer `AdaptiveStack`, `Grid`, `NavigationSplitView`, `TabView` and
`Composition` regions before writing manual branches.

- **One `Composition` per HUD:** Put every HUD region in one `Composition`
  (bind mode-specific regions via `Visible`, hiding non-active mode badges so
  gameplay stays clear). Put compact status in `zone = "topbar"`
  (`leading = true`), put navigation commands in `zone = "topbar"`
  (`trailing = true`, compact icon buttons + `menu` overflow — avoid wide
  multi-button docks in `zone = "bottom"` that collide with centered overlays
  or fail `FacetUnfit` on phones), and put frequent play actions in
  `zone = "action"`. Give every non-essential region a compact second
  positional child, `mayDrop = true`, or a higher `rank`. Never draw duplicate
  touch thumbstick/jump buttons.
- **Keep controls in place:** Give transient toasts/tips their own zone or
  overlay so buttons never shift when they appear.
- **Device previews & controller check:** Switch preview via
  `StudioDeviceSimulatorService:SetDeviceAsync("iphone_14" | "hd_1080" | "xbox" | "ipad_a16")`
  and `SetOrientationAsync(Enum.ScreenOrientation.Portrait | LandscapeLeft)`
  (mobile devices only — never call `SetOrientationAsync` on `hd_1080`/`xbox`).
  Restore desktop when done. On `xbox`, verify controller entry, D-pad moves,
  activation and Back/Close return.

Full adaptive layout, topbar, icon, close-ownership and phone-portrait rules
live in [make one build fit every screen](references/screen-craft.md#make-one-build-fit-every-screen).

## 4. Look, then repair

Check every screen in order: (1) **Fit** (no clip/overlap/`FacetUnfit`, touch
controls clear), (2) **Lead** (subject and main action dominate),
(3) **Identity** (theme finish, type hierarchy, non-generic surfaces),
(4) **States** (selected, focused, disabled legible in stills),
(5) **Response** (real state effect, controls stay put), and (6) **Craft**.
See [look, then repair](references/look-and-repair.md) and
[full review rules](references/screen-craft.md#look-then-repair).

Run `Facet.review.screens()` and `Facet.review.screen()` in Play across
`hd_1080`, `iphone_14` Portrait, `iphone_14` Landscape and `xbox`. Fix every
`empty-screen`, `build-failed`, `runtime-error`, `crushed-text` and `high`
finding, plus each `medium` finding (`hollow-plate`, `joined-facts`,
`flat-hierarchy`, `record-without-visual`, `competing-peaks`, `nested-surface`)
unless a specific one-line design reason applies to that part.

## 5. Build the other screens

Build each remaining route from the shared theme, owners and builders, giving
each task its own appropriate composition (not one uniform form). Re-check
affected states after shared builder or HUD edits, run the
[critique-ui quick review](../critique-ui/SKILL.md#quick-review) on desktop,
phone-landscape and phone-portrait captures before reporting done, and verify
all main routes end-to-end in a fresh Play session. See
[build the other screens](references/screen-craft.md#build-the-other-screens).

## Build with Facet, not around it

Build layout, text, images, badges, avatars, progress, timers, chips, state
and motion with Facet (`references/runtime.md#from-a-native-habit-to-facet`).
Use `local Host = Facet.host(app.runtime)` only for Roblox primitives Facet does not wrap
(`UIPadding`, `UISizeConstraint`, `UIGradient`, `UIStroke`, `InputAction`, 3D
world parts). When Facet lacks a control, write a project component from Facet
following [Components](../../docs/guide/components.md) and report the library
gap. Before delivery, search the source for `Host.`, `Instance.new`,
`AnchorPoint` and `TweenService`, replace what Facet covers, and report any
justified remainders. See
[build with Facet, not around it](references/screen-craft.md#build-with-facet-not-around-it).

## Find the implementation route

Read a control's contract before its first use when passing options beyond the
Quick reference. With a shell, run `lute run tools/facet docs --search TERM`;
in Studio with `FacetDocs`, batch
`loadstring(ServerStorage.FacetDocs["search.luau"].Value)()({ "A", "B" })` and
use `search.read(path)` for a complete contract.

| Task | Reference |
| --- | --- |
| Full step-by-step screen craft, adaptive rules, review & Studio guide | [Screen craft](references/screen-craft.md) |
| References, direction card, concept art & `app.specimen()` | [Concept and art](references/concept-and-art.md) |
| Adapting or porting an existing game UI | [Existing game](references/existing-game.md) |
| Full runtime, sizing, input & native-to-Facet map | [Runtime essentials](references/runtime.md) & [runtime details](references/runtime-details.md) |
| Control choice, navigation & peer action groups | [Choose](references/choose.md), [game screens](references/game-screens.md) |
| Theme `finish`, fonts & image skins | [Finish](references/finish.md), [game themes](references/game-themes.md) |
| Scene-led places & native art | [Build a screen as a place](references/place.md), [art](references/art.md) |
| Collections, inspection, compact fit & stats | [Collection](examples/collection.luau), [inspection](examples/inspection.luau), [exploration](examples/exploration.luau), [patterns](references/patterns.md), [compact compositions](references/compact-compositions.md), [information display](references/information-display.md) |
| Design principles & review | [Game UI design](references/GAME_UI_DESIGN_GUIDE.md), [look and repair](references/look-and-repair.md) |
| Local filesystem tooling | [Filesystem workflow](references/FILESYSTEM_WORKFLOW.md) |

## Work in Studio

- Edit persistent source in Edit mode (Play-only edits are not delivered);
  batch related script writes into cohesive calls instead of tiny one-file edits.
- Keep tool output short — everything returned stays in context for every
  subsequent turn.
- **Batch Play verification into 2–3 Play sessions** instead of one check per
  Play start/stop: inside one Play session, run a single verification script
  that opens each modal/route and checks `FacetFailed` placeholders,
  `FacetUnfit`, `Facet.review.screens()`, multi-device previews (`hd_1080`,
  `iphone_14` Portrait & Landscape, `xbox` focus), and end-to-end functional
  routes, returning only a compact summary of failures/findings.
- Collect all build/option errors from one Play pass and patch them together
  before restarting Play; run main routes end-to-end in a fresh Play session
  and report what was tested and at which sizes. Full Studio guidance lives in
  [work in Studio](references/screen-craft.md#work-in-studio).
- For Compose Design modules, read
  [the design editing contract](../compose/references/design.md) and run
  `lute run tools/facet design check <module>`.
