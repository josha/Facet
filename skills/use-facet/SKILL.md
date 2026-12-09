---
name: use-facet
description: Design, build and refine Roblox game UI and Studio plugin interfaces with Facet, including touch, pointer and controller use. Load it before you build or change any Facet UI, a game HUD or a small edit included.
---

# Use Facet

**Design the interface first, then choose the controls that realize it.**

Facet supplies behavior: input, focus, navigation, adaptive layout and state
paint. The product supplies character through one authored theme and its own
composition. Aim for one build that looks like this product and works on a
phone (portrait and landscape), a tablet, a desktop and a console.

## UI scope

Facet owns the interface. Facet ships 48 standard icons that draw in theme color
at every size — use those names before making icon art. The game author owns the
3D world, environments, characters, vehicles and their rendering; displaying
them in `UI.Image` or `UI.Stage` does not make their creation a UI task. Keep a
gameplay HUD transparent to the world unless the brief asks for a covering
surface.

## Size the work

| Request | Route |
| --- | --- |
| Small edit to an established interface | Reuse existing decisions; check affected states. See [Find the implementation route](#find-the-implementation-route). |
| New interface or visual redesign | Steps 1 to 5 below; settle theme + first screen before repeating patterns across remaining routes. |
| Reference from user, or open brief with image generation | Follow [concept and art](references/concept-and-art.md) for step 1, then steps 2 to 5. |
| Existing game UI to replace, improve or extend | Follow [adapting an existing game](references/existing-game.md), then steps 2 to 5. |
| Wireframe, functional spike or host-style tool | Stop at the stated scope; keep host conventions. |

Support touch, pointer, gamepad and both phone orientations unless restricted
(a Studio plugin supports only its host). Everything you read stays in context
for every subsequent turn: rely on the Quick reference below first, and search
`FacetDocs` in batched queries only for options not listed here.

## Quick reference

### App mount and Compose state

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local C = Facet.Compose
local app = Facet.app({ name = "MyGame", theme = theme, suspendGameplay = true })
local UI = app.UI
app.mount(function()
	return UI.ZStack "Root" { width = "fill", height = "fill", hud, sheets }
end)
script.Destroying:Connect(app.dispose)
```

- `C.cell(v)` (`use(c)` in property functions, `c:peek()` in callbacks, `c:set(v)` / `c:update(fn)`), `C.formula(function(use: Facet.Use) ... end)`, `C.show(cond, build, fallback?)`, `C.switch(src, branches, fallback?)`, `C.fragment(function() return rows end)`, `C.watch(fn)`, `C.cleanup(fn)`, `C.static(obj)`.
- `C.keyed({ from = list, key = function(item, i) return item.id end, render = function(itemCell, indexCell, keyCell) ... end })` (`key` is always a function on `C.keyed`; `VirtualList`/`VirtualGrid` also accept a field name string).
- Always use `app.UI` inside `app.mount(...)`. Put `table.unpack(rows)` last in a constructor or use `C.fragment`. Keep durable state outside disposable pages. Type option lists explicitly (`local actions: { Facet.DialogAction } = { ... }`) so Luau does not widen string literals.
- `Facet.themes.define(spec)` validates synchronously in Edit mode and returns `theme, report` (`report.ok`, `report.errors`, `report.advice`). Theme metrics in `strokes`, `radii`, `iconSizes`, `targetSizes`, and `metrics.controls` must be numbers only.

### Core controls and exact options

| Control | Exact key options & traps to avoid |
| --- | --- |
| `UI.Composition` / `UI.Region` | One `Composition` per HUD. `UI.Region "Name" { zone = "topbar"\|"topLeft"\|"top"\|"topRight"\|"bottomLeft"\|"bottom"\|"action", rank = 1..5, leading?, trailing?, mayDrop?, label?, icon?, Visible?, fullChild, shortChild? }`. Keep `topbar` `leading`/`trailing` `shortChild` ultra-compact (≤ 2 short items) so 358 px portrait phones never hit `FacetUnfit`. |
| `UI.VStack` / `UI.HStack` / `UI.ZStack` | `width`/`height` (`"fill"\|"hug"\|number`), `maxWidth`, `gap`/`padding` (`"xs"\|"s"\|"m"\|"l"\|"xl"\|number`), `align`, `distribute`, `surface = "surface"\|"panel"\|"card"`, `wrap = true` (requires `width = "fill"` on `HStack`). **Trap:** `width`/`height` are container-only (`VStack`/`HStack`/`ZStack`/`AdaptiveStack`/`Grid`/`Screen`) — leaf controls (`Button`, `Text`, `ProgressView`, `Slider`, `TextInput`) take native `Size`. Use `UI.Spacer {}` or `UI.fill()` inside bounded stacks. |
| `UI.AdaptiveStack` / `UI.Grid` | `AdaptiveStack { width = "fill", gap, childA, childB }` switches horizontal↔vertical automatically (use for wide two-pane desktop layouts that stack on phones). `Grid { width = "fill", minCellWidth, gap, ... }` adapts column count to width. |
| `UI.Sheet` | `{ title, isPresented, onPresentedChange, placement = "center"\|"bottom"\|"trailing", width = "wide"\|"automatic"\|"narrow", detents?, actions?, closeButton?, content = function() ... end }`. Centered sheets default to `"large"` height; use `width = "wide"` (`800` px max) for shops, garages, catalogs or two-pane editors, and `detents = { "hug" }` for short popups. Sheet owns scrolling, Back and Close — never add a second Close button. |
| `UI.Dialog` | `{ title, isPresented, onPresentedChange, content = function() ... end, actions: { Facet.DialogAction } }` (`{ id, label, role = "default"\|"cancel"\|"destructive", onActivate }`). |
| `UI.Popover` | `{ isPresented, onPresentedChange, source = { rect = { x, y, w, h } } \| anchor, closeButton = true, content = function() ... end }`. |
| `UI.NavigationStack` | `{ path = C.cell({}), root = { title, content }, destinations = { [id] = { title, content } }, backLabel? }`. Clone `path:peek()` before pushing/popping. |
| `UI.Card` | `{ title, caption?, image?\|artwork?\|glyph?, badges? = { leading? = { label, status? }, trailing? = { label, status? } }, onActivate?, primaryAction? = { label, icon?, onActivate, enabled? }, reveal? = "automatic"\|"always" }`. **Trap:** `badges` must be a static table `{ leading?, trailing? }` (put reactive functions inside `label`/`status`, not on `badges` itself). |
| `UI.Stage` | `{ Size = function(use) return UDim2.new(1, 0, 0, if use(env.isShort) then 115 else 185) end, model = ..., ... }` (give fixed/responsive height in `VStack` so controls stay visible on 389 px landscape phones too; keep `Ambient` and `LightColor` near white where players judge colors). |
| `UI.RadialMenu` | `{ label, items: { Facet.RadialItem<T> }, isPresented, holdAction?, launcher? = false }`. **Trap:** `RadialMenu` has **no** `onPresentedChange` option — bind `isPresented` directly. |
| `UI.Button` | `{ label?\|icon?, name?, appearance = "default"\|"emphasis"\|"utility"\|"bare", enabled?, selected?, shortcutHint?, onActivate }`. Always set `name` on icon-only buttons. |
| `UI.Text` / `UI.Label` | `UI.Text { text, textRole = "title"\|"heading"\|"numeral"\|"strong"\|"label"\|"body"\|"caption", wrap? }`. `UI.Label { icon, iconRole?, title }` — **Trap:** `title` is required and must never be empty (use `UI.Text` if text can be empty). |
| `UI.Badge` / `UI.badged` | `UI.Badge { label, status = "neutral"\|"info"\|"success"\|"warning"\|"error"\|"accent" }`; `UI.badged(host, countOrNil)` for corner dots. |
| `UI.Chip` / `UI.ProgressView` / `UI.Avatar` / `UI.TextInput` | `Chip { label, selected, onToggle }`; `ProgressView { value }`; `Avatar { name, userId?, icon? }` (use for player headshots + distinct bot icons); `TextInput { value, placeholder?, presentation? = "search" }`; `Divider {}`. |

### Minimal `Facet.themes.define` skeleton & verified fonts

Verified `rbxasset://fonts/families/<Name>.json` families: `Sarpanch`, `TitilliumWeb`, `Michroma`, `Orbitron`, `FredokaOne`, `GothamSSm`, `SourceSansPro`, `Montserrat`, `Oswald`, `RobotoMono`, `PressStart2P`, `Bangers`.

```luau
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
```

### Valid `Icons.names` (all 48 built-in names)

`bag`, `bolt`, `calendar`, `car`, `chat`, `check`, `checkmark`, `chevron.down`, `chevron.first`, `chevron.last`, `chevron.leading`, `chevron.trailing`, `chevron.up`, `chevron.up.chevron.down`, `clock`, `close`, `coin`, `crown`, `decrement`, `edit`, `flag`, `gem`, `gift`, `heart`, `increment`, `lock`, `menu`, `more`, `mute`, `person`, `settings`, `speaker`, `star`, `status.error`, `status.info`, `status.success`, `status.warning`, `timer`, `trash`, `trophy`, `view.grid`, `view.list`, `view.table`, `volume`, `vote.down`, `vote.up`, `wrench`. (Unknown names throw — use only these names or register custom icons in your theme.)

## 1. Settle the concept, then the theme

### Write the card

Write a concise ~8-line direction card as a comment at the top of your theme
module before building UI. State concrete quantities, not generic adjectives:

| Line | Decide |
| --- | --- |
| Premise & Lead | Where the player is, what leads the view and its share of the screen. |
| Ground | The 3D world (set `Lighting`/sky from the card) or UI surface material. |
| Palette | 5–7 role colors with values: ground, surface, ink, action, selection, accents. |
| Type | Display, reading and numeral families + sizes from [fonts that load](references/finish.md#type). |
| Shape, Edge & Controls | Radii, plate edge width/glow/sheen (`finish`), quieter inner control edges, strong emphasis on the primary action. |
| Signature & Response | One memorable visual detail and what visibly happens on commit. |

Check that at least 5 lines depart from Neutral (unless the brief asks for a
quiet host-style tool). Build the theme from the card with `finish` explicitly
stated (`references/finish.md`), validate with `Facet.themes.define(theme)` in
Edit (`report.ok == true`, fix `report.errors` and review `report.advice`).
When an image tool or visual viewer is available, follow
[concept and art](references/concept-and-art.md) for concepts and `app.specimen()`.
When no image viewer is available, validate `Facet.themes.define` in Edit and
proceed directly to the first playable screen.

## 2. Build the first screen

Mount the main screen with the authored theme, real data and working controls.
Give every modal or destination a real Facet owner (`Composition`, `Sheet`,
`Dialog`, `Popover`, `NavigationStack`, `TabView`) so Facet handles focus
entry/return, Back/Gamepad B and `suspendGameplay = true`. Never swap screens
with `C.show` without an owner, and never search descendants to set
`GuiService.SelectedObject` manually.

Design shared builders for your product (records, stat readouts, action rows,
swatches):
- **Wide-screen ergonomics:** On desktop/tablet (`width = "wide"` sheets),
  arrange preview + details/controls in two columns (`UI.AdaptiveStack` or
  `UI.HStack`) so collections and actions stay visible above the fold instead
  of stacking tall vertically.
- **Visual clarity:** Render real color swatches (colored tiles/dots with
  `BackgroundColor3`) for color pickers rather than uniform text-only pills;
  use `UI.Avatar` (`userId` for players, distinct `icon` for bots) in
  standings/rosters; use `numeral` role for key live stats instead of joining
  facts into one body sentence.
- **Text:** Reserve `wrap = true` for sentences; keep names, values and
  headings on one line with explicit `textRole`.

## 3. Make one build fit every screen

Adapt from room, not device names: call `local env = UI.environment()` once
and prefer `AdaptiveStack`, `Grid`, `TabView`, and `Composition` regions before
writing manual branches.

- **One `Composition` per HUD:** Put every HUD region in one `Composition`
  (bind mode-specific regions via `Visible`, hiding hub-only status/currency
  badges during active gameplay so play stays clean). Put compact status in
  `zone = "topbar"` (`leading = true`), put hub navigation commands in
  `zone = "topbar"` (`trailing = true`, 3–4 compact buttons + `menu` overflow —
  avoid wide multi-button docks in `zone = "bottom"`, which collide with
  centered Sheets and fail `composition-unfit` on phones), and put frequent
  play actions / primary CTA in `zone = "action"`. Give every non-essential
  region a shorter second child, `mayDrop = true`, or a higher `rank`. Never
  draw duplicate virtual thumbstick/jump buttons on touch.
- **Keep controls in place:** Give transient toasts/tips their own zone or
  overlay so buttons never shift when they appear.
- **Device previews in Studio:** Switch preview in Play/Edit via
  `StudioDeviceSimulatorService:SetDeviceAsync("iphone_14" | "hd_1080" | "xbox" | "ipad_a16")`
  and `SetOrientationAsync(Enum.ScreenOrientation.Portrait | LandscapeLeft)`.
  Restore desktop when done. On `xbox`, test controller entry (`GuiService:Select(playerGui)`),
  D-pad moves, Return activation and Back/Close return.

## 4. Look, then repair

Inspect every screen for: (1) **Fit** (no clip/overlap/`FacetUnfit`, touch
controls clear), (2) **Lead** (subject and main action dominate), (3) **Identity**
(theme finish, type hierarchy, non-generic surfaces), (4) **States** (selected,
focused, disabled clearly legible), (5) **Response** (real state effect), and
(6) **Craft**. See [look and repair](references/look-and-repair.md).

Run `Facet.review.screens()` (opens/reviews/closes mounted Sheets cleanly with
compact deduplicated findings) and `Facet.review.screen()` in Play across
`hd_1080`, `iphone_14` Portrait, `iphone_14` Landscape, and `xbox`. Fix every
`empty-screen`, `build-failed`, `runtime-error`, `crushed-text` and `high`
finding, plus `medium` findings (`hollow-plate`, `joined-facts`,
`flat-hierarchy`, `record-without-visual`, `competing-peaks`, `nested-surface`)
unless a one-line design reason applies.

## 5. Build the other screens

Build each remaining route from the shared theme, owners and builders, choosing
a layout suited to its task (not one uniform form). Before reporting done, run
the [critique-ui quick review](../critique-ui/SKILL.md#quick-review) when
captures can be viewed, and verify all main routes end-to-end in a fresh Play
session.

## Build with Facet, not around it

Use Facet for layout, text, images, badges, avatars, progress, timers, chips,
state and motion (`references/runtime.md#from-a-native-habit-to-facet`). Use
native `Host` only for Roblox primitives Facet does not wrap (`UIPadding`,
`UISizeConstraint`, `UIGradient`, `UIStroke`, `InputAction`, 3D world parts).
Check for stray `Instance.new`, `AnchorPoint` or `TweenService` in UI code
before delivery.

## Find the implementation route

Search `FacetDocs` in batched queries (`search({ "A", "B" })`, `search.read(path)`)
or `lute run tools/facet docs --search TERM` only when you need details beyond
the Quick reference:

| Task | Reference |
| --- | --- |
| Full runtime, sizing, input & native-to-Facet map | [Runtime essentials](references/runtime.md) & [runtime details](references/runtime-details.md) |
| Control choice, navigation & peer action groups | [Choose](references/choose.md), [game screens](references/game-screens.md) |
| Theme `finish`, fonts & image skins | [Finish](references/finish.md), [game themes](references/game-themes.md) |
| Scene-led places & native art | [Build a screen as a place](references/place.md), [art](references/art.md) |
| Collections, inspection, compact fit & stats | [Patterns](references/patterns.md), [compact compositions](references/compact-compositions.md), [information display](references/information-display.md) |
| Design principles & review | [Game UI design](references/GAME_UI_DESIGN_GUIDE.md), [look and repair](references/look-and-repair.md) |
| Local filesystem tooling | [Filesystem workflow](references/FILESYSTEM_WORKFLOW.md) |

## Work in Studio

- Edit persistent source in Edit mode; batch related script writes into cohesive
  calls instead of tiny one-file edits.
- Keep tool output short — everything returned stays in context for every
  subsequent turn.
- **Batch Play verification into 2–3 Play sessions** instead of one check per
  Play start/stop: inside one Play session, run a single verification script
  that checks `FacetUnfit`, `Facet.review.screens()`, multi-device previews
  (`hd_1080`, `iphone_14` Portrait & Landscape, `xbox` focus), and end-to-end
  functional routes, returning only a compact summary of failures/findings.
- Collect all build/option errors from one Play pass and patch them together
  before restarting Play.
- For Compose Design modules, read [the design editing contract](../compose/references/design.md)
  and run `lute run tools/facet design check <module>`.
