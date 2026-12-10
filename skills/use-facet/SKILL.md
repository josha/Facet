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
local C = Facet.Compose
local Host = Facet.host(C) -- native Roblox primitives only: Host.Frame, Host.UIPadding, Host.UIStroke, etc.
local app = Facet.app({ name = "MyGame", theme = theme, suspendGameplay = true })
local UI = app.UI
app.mount(function()
	return UI.ZStack "Root" { width = "fill", height = "fill", hud, sheets }
end)
script.Destroying:Connect(app.dispose)
```

- `C.cell(v)` (`use(c)` in property functions, `c:peek()` in callbacks, `c:set(v)` / `c:update(fn)`), `C.formula(function(use: Facet.Use) ... end)`, `C.show(cond, build, fallback?)`, `C.switch(src, branches, fallback?)`, `C.fragment(function() return rows end)`, `C.watch(fn)`, `C.cleanup(fn)`, `C.static(obj)`. **Trap:** `use(...)` only accepts a `C.cell` or `C.formula` — never pass a plain function to `use(fn)` (call `fn(use)` or wrap in `C.formula`).
- `C.keyed({ from = list, key = function(item, i) return item.id end, render = function(itemCell, indexCell, keyCell) ... end })` (`key` is always a function on `C.keyed`; `VirtualList`/`VirtualGrid` also accept a field name string).
- Always use `app.UI` inside `app.mount(...)`. Put `table.unpack(rows)` last in a constructor or use `C.fragment`. Keep durable state outside disposable pages. Type option lists explicitly (`local actions: { Facet.DialogAction } = { ... }`) so Luau does not widen string literals.
- `Facet.themes.define(spec)` validates synchronously in Edit mode and returns `theme, report` (`report.ok`, `report.errors`, `report.advice`). Theme metrics in `strokes`, `radii`, `iconSizes`, `targetSizes` and `metrics.controls` must be numbers only.

### Core controls and exact options

| Control | Exact options & traps to avoid |
| --- | --- |
| `UI.Composition` / `UI.Region` | One `Composition` per HUD. `UI.Region "Name" { zone = "topbar"\|"topLeft"\|"top"\|"topRight"\|"bottomLeft"\|"bottom"\|"action", rank = 1..5, leading?, trailing?, mayDrop?, label?, icon?, Visible?, primaryChild, compactChild? }`. **Trap:** `primaryChild` and optional `compactChild` are **positional array children**, NOT named keys (`fullChild`/`shortChild` throw). Keep `topbar` `leading`/`trailing` compact children short (≤ 2 compact items) so narrow portrait phones never hit `FacetUnfit`. |
| `UI.VStack` / `UI.HStack` | `width`/`height` (`"fill"\|"hug"\|number`), `grow` (`number`), `maxWidth`, `gap`/`padding` (`"xs"\|"s"\|"m"\|"l"\|"xl"\|number`), `align` (`"start"\|"center"\|"end"\|"stretch"`), `distribute` (`"start"\|"center"\|"end"\|"spaceBetween"\|"spaceAround"\|"spaceEvenly"` — **NOT** `"between"`), `surface = "surface"\|"panel"\|"pane"`, `wrap = true` (requires `width = "fill"` on `HStack`). **Trap:** `surface` is `"surface"`, `"panel"`, or `"pane"` (NOT `"card"`; use `"pane"` for quiet nested cards inside a `Sheet` so the outer frame leads). `width`/`height` are container-only (`VStack`/`HStack`/`ZStack`/`AdaptiveStack`/`Grid`/`Screen`); leaf controls (`Button`, `Text`, `ProgressView`, `Slider`, `TextInput`) take native `Size`. |
| `UI.ZStack` | `width`/`height`, `padding`, `alignH` / `alignV` (`"start"\|"center"\|"end"\|"stretch"` — **Trap:** `ZStack` uses `alignH`/`alignV`, NOT `align`). Use `UI.Spacer {}` or `UI.fill()` inside bounded stacks. |
| `UI.AdaptiveStack` / `UI.Grid` | `AdaptiveStack { width = "fill", gap, childA, childB }` switches horizontal↔vertical automatically (two `width = "fill"` panes share width 50/50 on wide screens and stack vertically on compact screens). `Grid { width = "fill", minCellWidth, gap, ... }` adapts column count to width. |
| `UI.Sheet` | `{ title, isPresented, onPresentedChange, placement = "automatic"\|"adaptive"\|"bottom"\|"side"\|"center", width = "wide"\|"automatic"\|"narrow", detents?, actions?, closeButton?, content = function() ... end }`. **Trap:** side placement is `"side"`, NOT `"trailing"`. Centered sheets default to landscape proportions on wide desktops (`width = "wide"` expands up to `1080` px wide, clamped on tablets/phones) and `"large"` height; use `detents = { "hug" }` on short summary/results popups so they hug their content instead of leaving empty space below. Sheet owns scrolling, Back and Close — never add a second Close button. |
| `UI.Dialog` | `{ title, isPresented, onPresentedChange, content = function() ... end, actions: { Facet.DialogAction } }` (`{ id, label, role = "default"\|"cancel"\|"destructive", onActivate }`). |
| `UI.Popover` | `{ isPresented, onPresentedChange, trigger = button \| source = { node = mountedButton \| rect = { x, y, w, h } }, closeButton = true, content = function() ... end }`. **Trap:** supply **exactly one** of `trigger` or `source`; pass `source = { node = btn }` when `btn` is already mounted inside a parent (like a `UI.Region` compact form). |
| `UI.NavigationStack` | `{ path = C.cell({}), root = { title, content }, destinations = { [id] = { title, content } }, backLabel? }`. Clone `path:peek()` before pushing/popping. |
| `UI.Card` | `{ title, caption?, image?\|artwork?\|glyph?, badges? = { leading? = { label, status? }, trailing? = { label, status? } }, onActivate?, primaryAction? = { label, icon?, onActivate, enabled? }, reveal? = "automatic"\|"always" }`. **Trap:** `badges` must be a static table `{ leading?, trailing? }` (put reactive functions inside `label`/`status`, not on `badges` itself). |
| `UI.Stage` | `{ Size = function(use) return UDim2.new(1, 0, 0, if use(env.isShort) then 115 else 185) end, model = ..., ... }` (use a responsive height in `VStack` so controls remain visible on short landscape phones; keep `Ambient` and `LightColor` near white where players judge colors). |
| `UI.RadialMenu` | `{ label, items: { Facet.RadialItem<T> }, isPresented, holdAction?, launcher? = false }`. **Trap:** `RadialMenu` has **no** `onPresentedChange` option — bind `isPresented` directly. |
| `UI.Button` | `{ label?\|icon?, name?, appearance = "default"\|"emphasis"\|"utility"\|"bare", enabled?, selected?, shortcutHint?, onActivate }`. Always set `name` on icon-only buttons. |
| `UI.Text` / `UI.Label` | `UI.Text { text, textRole = "title"\|"heading"\|"numeral"\|"strong"\|"label"\|"body"\|"caption", wrap? }`. `UI.Label { icon, iconRole?, title }` — **Trap:** `title` is required and must never be empty (use `UI.Text` if text can be empty). |
| `UI.Badge` / `UI.badged` | `UI.Badge { label, status = "neutral"\|"info"\|"success"\|"warning"\|"error"\|"accent" }`; `UI.badged(host, countOrNil)` for corner dots. |
| `UI.Chip` / `UI.ProgressView` / `UI.Avatar` / `UI.TextInput` | `Chip { label, selected, onToggle }`; `ProgressView { value }`; `Avatar { name, userId?, icon? }`; `TextInput { value, placeholder?, presentation? = "search" }`; `Divider {}`. |

### Minimal `Facet.themes.define` skeleton & verified fonts

Verified `rbxasset://fonts/families/<Name>.json` families: `Sarpanch`, `TitilliumWeb`, `Michroma`, `Orbitron`, `FredokaOne`, `GothamSSm`, `SourceSansPro`, `Montserrat`, `Oswald`, `RobotoMono`, `PressStart2P`, `Bangers`.

```luau
-- Sample dark high-contrast skeleton (replace palette, fonts and finish from your direction card)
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
  instead of joining facts into one body sentence; clearly separate primary
  available (`appearance = "emphasis"`), owned/active (`appearance = "utility"`
  or badge), and unavailable (`enabled = false` + clear deficit/requirement)
  states; keep 3D world lighting bright enough that the scene and character
  behind the HUD read clearly rather than pitch black.
- **Text:** Reserve `wrap = true` for sentences; keep names, values, labels
  and headings on one line with explicit `textRole`.

Full construction layers and the three countable completion tests live in
[building, fitting and reviewing screens](references/screen-craft.md#build-the-first-screen)
and [know when it is done](references/screen-craft.md#know-when-it-is-done).

## 3. Make one build fit every screen

Adapt from room, not device names: call `local env = UI.environment()` once
and prefer `AdaptiveStack`, `Grid`, `NavigationSplitView`, `TabView` and
`Composition` regions before writing manual branches.

- **One `Composition` per HUD:** Put every HUD control inside one `Composition`
  (never float stray buttons outside `Composition` that can overlap active HUD
  corners; bind mode-specific regions via `Visible`, hiding non-active mode
  chrome so gameplay stays clear). Put primary status (currencies, level and
  progression) in `zone = "topbar"` (`leading = true`) with a compact second
  form for narrow phones. Put primary destinations in `zone = "topbar"`
  (`trailing = true`) as **labeled buttons in the primary form** (for desktop,
  tablet and console) and **compact icon buttons + overflow `menu` in the
  second positional form** (for narrow phones — never hide primary navigation
  behind unlabeled icons or a floating hamburger button on wide screens, and
  avoid wide multi-button docks in `zone = "bottom"` that collide with centered
  overlays or fail `FacetUnfit` on phones). Put frequent play actions in
  `zone = "action"`, showing keyboard `shortcutHint`s when `not env.touch` and
  touch action controls on touch devices. Give every non-essential region a
  compact second positional child, `mayDrop = true`, or a higher `rank`. Never
  draw duplicate touch thumbstick/jump buttons.
- **Keep controls in place:** Give transient toasts/tips their own zone or
  overlay so buttons never shift when they appear. Pass body content (such as
  `UI.Text`) to `app.presentToast(function(UI) return UI.Text { ... } end)`,
  never a nested `UI.Toast`.
- **Device previews & controller check:** Switch preview via
  `StudioDeviceSimulatorService:SetDeviceAsync("iphone_14" | "hd_1080" | "xbox" | "ipad_a16")`
  and `SetOrientationAsync(Enum.ScreenOrientation.Portrait | LandscapeLeft)`.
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
Use `local Host = Facet.host(C)` only for Roblox primitives Facet does not wrap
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
  batch related script writes into 4–6 cohesive multi-module calls instead of
  many tiny one-file edits or exploratory probes.
- Keep tool output short — everything returned stays in context for every
  subsequent turn.
- **Batch Play verification into 2–3 Play sessions** (not dozens of small
  single-check turns): inside one Play session, run a single verification script
  that opens every sheet and tab (catching runtime errors inside conditional
  tabs/views), checks `FacetUnfit`, `Facet.review.screens()`, multi-device
  previews (`hd_1080`, `iphone_14` Portrait & Landscape, `xbox` focus), and
  end-to-end functional routes, returning only a compact summary of
  failures/findings.
- Collect all build/option errors from one Play pass and patch them together
  before restarting Play; run main routes end-to-end in a fresh Play session
  and report what was tested and at which sizes. Full Studio guidance lives in
  [work in Studio](references/screen-craft.md#work-in-studio).
- For Compose Design modules, read
  [the design editing contract](../compose/references/design.md) and run
  `lute run tools/facet design check <module>`.
