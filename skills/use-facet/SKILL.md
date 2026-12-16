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

Facet owns the interface. Facet ships 47 standard icons that draw in theme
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

- **Build ALL `UI.*` controls inside `app.mount(function() ... end)`** (calling `UI.*` in helper modules outside `app.mount` throws `no owner`). Use `local C = Facet.Compose` and `local Host = Facet.host(app.runtime)` for native primitives.
- `C.cell(v)` (`use(c)` in prop fns, `c:peek()` in callbacks, `c:set(v)` / `c:update(fn)`), `C.formula(function(use: Facet.Use) ... end)`, `C.show(cond, build, fallback?)`, `C.switch(src, branches, fallback?)` (builders return one Instance or `C.fragment`, never a raw table), `C.fragment(function() return rows end)` (static, no `use`), `C.watch(fn)` (inside `app.mount`), `C.cleanup(fn)`, `C.static(obj)`, `C.keyed({ from = list, key = function(item) return item.id end, render = function(itemCell, indexCell, key) ... end })`.
- Call `UI.VStack "Card" { ... }` with string literals; computed names need parens: `UI.VStack(row.id) { ... }`. Put `table.unpack(rows)` last or use `C.fragment`. Keep durable state outside disposable pages. Type option lists explicitly (`local actions: { Facet.DialogAction } = { ... }`).
- `Facet.themes.define(spec)` validates synchronously in Edit (`theme, report`; `report.ok`, `report.errors`, `report.advice`). Metrics in `strokes`, `radii`, `iconSizes`, `targetSizes` and `metrics.controls` must be numbers.

### Core controls

Scalar/text/bool props accept static values or reactive fns/cells (`(cell)` takes `C.cell(...)`); `actions` on `Dialog`/`Sheet`/`Callout` must be a static array (bind reactive `label`/`enabled` per action). `Space`=num|`"xs"|"s"|"m"|"l"|"xl"` (not `"sm"`/`"md"`); `Size`=num|`"fill"`|`"hug"`; `Align`=`start|center|end|stretch`; `Dist`=`start|center|end|spaceBetween|spaceAround|spaceEvenly`; `Surface`=`surface|panel|pane`; `TextRole`=`caption|label|body|heading|title|control|strong|numeral`; `Zone`=`topLeft|top|topRight|left|center|right|bottomLeft|bottom|bottomRight|topbar|action`; `Placement`=`automatic|adaptive|bottom|side|center`; `Detent`=`medium|large|hug|{id,fraction|height}`; `Action`/`DialogAction`=`{id,label,role?:"default"|"cancel"|"destructive",enabled?,onActivate}` (no `appearance`/`primary`); `PickerOption`=`{value,label,icon?}`; `RadialItem`=`{id,label,icon?,onSelect}`.

| Control | Selected Facet props |
| --- | --- |
| `UI.Composition` | `gap: Space?`, `padding: (Space \| Sides)?`, `rows: ("match" \| "fit")?`, `topbar: Bool?` |
| `UI.Region` | `zone: Zone`, `rank: number`, `leading: boolean?`, `trailing: boolean?`, `mayDrop: boolean?`, `reveal: boolean?`, `label: string?`, `icon: string?` |
| `UI.VStack` | `width: Size?`, `height: Size?`, `maxWidth: Num?`, `gap: Space?`, `padding: (Space \| Sides)?`, `align: Align?`, `distribute: Dist?`, `surface: Surface?` |
| `UI.HStack` | `width: Size?`, `height: Size?`, `maxWidth: Num?`, `gap: Space?`, `padding: (Space \| Sides)?`, `align: Align?`, `distribute: Dist?`, `surface: Surface?`, `wrap: Bool?` |
| `UI.ZStack` | `width: Size?`, `height: Size?`, `padding: (Space \| Sides)?`, `alignH: ("start" \| "center" \| "end")?`, `alignV: ("start" \| "center" \| "end")?` |
| `UI.AdaptiveStack` | `width: Size?`, `gap: Space?`, `axis: "x" \| "y"?` |
| `UI.Grid` | `width: Size?`, `minCellWidth: number?`, `gap: Space?` |
| `UI.Spacer` | `minLength: Space?` |
| `UI.Sheet` | `title: Str?`, `isPresented: Bool`, `onPresentedChange: ((boolean) -> ())?`, `placement: Placement?`, `width: ("automatic" \| "narrow" \| "wide")??`, `detents: { Detent }?`, `actions: { Action }?`, `closeButton: (boolean \| Str)?`, `content: Gui \| () -> Child` |
| `UI.Dialog` | `title: Str?`, `isPresented: Bool`, `onPresentedChange: ((boolean) -> ())?`, `content: (() -> Instance)?`, `actions: { DialogAction }?` |
| `UI.Popover` | `isPresented: Bool`, `onPresentedChange: ((boolean) -> ())?`, `trigger: GuiButton?`, `source: (GuiObject \| { node: GuiObject } \| { rect: Rect })?`, `closeButton: boolean?`, `content: () -> Child` |
| `UI.Callout` | `anchor: GuiObject`, `title: Str?`, `content: Gui \| () -> Instance?`, `steps: { index: number, count: number }?`, `actions: { Action }?`, `closeButton: boolean?`, `onRetire: (reason: string) -> ()` |
| `UI.NavigationStack` | `path: Value<{ NavigationEntry<P> }>`, `root: NavigationDestination<P>`, `destinations: { [string]: NavigationDestination<P> }`, `backLabel: Str?` |
| `UI.Card` | `title: Str`, `caption: Str?`, `image: Str?`, `artwork: (() -> GuiObject)?`, `glyph: string?`, `badges: CardBadges?`, `onActivate: () -> ()?`, `primaryAction: CardAction?`, `reveal: ("automatic" \| "always")?` |
| `UI.Stage` | `content: (rt, world, live) -> (() -> ())??`, `camera: Camera \| CFrame?` |
| `UI.RadialMenu` | `label: Str?`, `items: Input<{ RadialItem<V> }>`, `isPresented: Value<boolean>?`, `holdAction: InputAction?`, `launcher: boolean?` |
| `UI.Button` | `label: Str?`, `icon: Str?`, `name: Str?`, `appearance: Str?`, `enabled: Bool?`, `selected: Bool?`, `shortcutHint: InputAction??`, `onActivate: () -> ()?` |
| `UI.Text` | `text: Str`, `textRole: TextRole?`, `wrap: Bool?` |
| `UI.Label` | `icon: string?`, `iconRole: Role?`, `title: Str` |
| `UI.Badge` | `label: string??`, `status: Status?` |
| `UI.Picker` | `options: Input<PickerOptions<V>>`, `selected: Value<V> \| Value<{ [V]: boolean }>`, `onChange: ((V) -> ())? \| (({ [V]: boolean }) -> ())?`, `style: PickerStyle?`, `sizing: "fill" \| "hug"?` |
| `UI.Slider` (cell) | `value: Value<number>`, `min: number?`, `max: number?`, `step: Num?`, `onChange: ((number) -> ())?`, `label: Str?` |
| `UI.Toggle` (cell) | `value: Value<boolean>`, `onChange: ((boolean) -> ())?`, `label: Str?`, `presentation: ("switch" \| "checkbox" \| "button")?` |
| `UI.Chip` (cell) | `label: Str?`, `selected: Value<boolean>`, `onToggle: ((boolean) -> ())?` |
| `UI.ProgressView` | `value: Num?` |
| `UI.Avatar` | `name: Str`, `userId: number??`, `icon: string??` |
| `UI.TextInput` (cell) | `value: Value<string>`, `placeholder: Str?`, `presentation: ("plain" \| "search")?` |
| `UI.Divider` | `axis: ("x" \| "y")?` |

### Using controls

Rows marked **cell** show the writable-cell variant. Use `C.cell(initial)` for a `Value<T>`. See each control’s props page for callback and range variants.

- **Topbar HUD (`zone = "topbar"`):** Use one Composition per HUD; pass Region primary and optional compact child in that order; rank 1–5; **keep Region children hugging their content (`width = "hug"`, never `width = "fill"` inside a `UI.Region`)**; **always set `reveal = false` on any Region with an interactive compact second child** (especially wide `topbar` nav bars — otherwise Composition marks `FacetUnfit = true` whenever the primary child exceeds `358 px` phone portrait width); give every `mayDrop = true` region a `label` and `icon` (never `"..."`). `zone = "topbar"` rides inside Roblox's topbar strip (right of Roblox's top-left controls) only while children stay **single-row `<= 44 px` tall** and narrow enough — taller `VStack` plates or wide multi-button rows drop below the topbar. Keep `leading = true` to compact single-row high-contrast status (`label`/`strong` text, not dim tiny captions, with a 1-value compact second child and `reveal = false`) and `trailing = true` to concise nav + `menu` overflow (with a **2-button compact second child**, e.g. primary CTA + `menu` icon, and `reveal = false`) so BOTH stay inside the topbar strip on 390 px portrait with `FacetUnfit = 0`. Hide hub navigation (`Visible` bound to hub mode) during active gameplay/races.
- **Layout:** Native `Size` on leaves (`UI.ProgressView` takes `value` + native `Size = UDim2.new(1, 0, 0, 8)` — never `width`); `width = "fill"` on wrapping HStacks; `alignH`/`alignV` on ZStack; `AdaptiveStack` for panes that stack on narrow screens; `Grid` for responsive columns. On short landscape screens (`use(env.isShort)`), place preview/filters and cards/CTAs side-by-side (`AdaptiveStack`/`HStack`) with compact padding so primary items and Buy/Save/Select CTAs stay above the fold.
- **Dialogs vs. Sheets:** `UI.Dialog` is always centered — use one shared reactive `UI.Dialog` for confirmations/alerts with a **static** `actions` array (never `actions = function(use)`; bind reactive `label`/`enabled` per action). `UI.Sheet` defaults to `placement = "bottom"` (`"adaptive"` uses a narrow side drawer on desktop and bottom sheet on tablet/phone), and **requires `onPresentedChange` whenever `isPresented` is a reactive function/formula** (guard `if not open and active:peek() == id then active:set(nil) end` so switching directly from one sheet to another never closes the new sheet!). For full-task modals (shops, garages, editors, queues, results), use a small shared helper with `placement = "center"`, `width = "wide"`, `closeButton = true`, `onPresentedChange` (use `detents = { "hug" }` on compact/fixed-height modals like queues, results, livery, settings and codes so there is no dead empty void below controls, and put tall/scrollable interiors in `UI.ScrollView` so buttons never clip on console or short screens). Always close open modals on gameplay transitions.
- **Popovers, Callouts & Navigation:** Give `Popover` one mounted `trigger` or `source` GuiObject (construct the anchor button first!). Anchor `Callout` to a mounted GuiObject (`closeButton = true` for Skip/Dismiss; `steps` must be static whole numbers `{ index = 1, count = 3 }` — mount one `Callout` per step via `C.switch`; **at most 2** `actions` using `{ id, label, role?: "default" | "cancel" | "destructive", onActivate }` — no `appearance`, no `role = "primary"`). Clone `NavigationStack` path before mutating.
- **Cards, Stages & Radials:** Prefer `UI.Card` for catalog/inventory/reward items instead of hand-rolling nested frames; Card badges need media (built-in icon string; static badges table with reactive label/status). Size `Stage` responsively for short landscapes; inside `Stage` `content = function(rt, world, live)`, parent 3D models to `world` and use `C.watch(...)` (never `rt:watch`) for reactive updates. `RadialMenu` items are `{ id, label, icon?, onSelect }` with unique non-reserved IDs (e.g. `"chat_1"`, never `"close"`/`"cancel"`); bind `isPresented` directly and set `launcher = false` when triggering from your own HUD button (otherwise a stray top-left launcher overlaps HUD plates).
- **Buttons, Pickers, Labels & Text:** Use `appearance = "emphasis"` for the primary CTA on each screen; name icon-only buttons; use native `InputAction` for shortcut hints. **`UI.Label` requires a non-empty `title` (NEVER `title = ""` — throws `FacetFailed`!)**; use `UI.Text` when empty is possible. `UI.Picker` options are `{ value, label }` with a writable `selected` cell; `Picker` defaults to `sizing = "fill"`, so use `style = "menu", sizing = "hug"` inside one `UI.HStack { wrap = true }` for compact single-row filter/sort bars, `style = "segmented"` ONLY for 2–4 short choices, and `style = "automatic"` for 5+ tabs/options (auto-collapses cleanly on portrait phones).

### Minimal `Facet.themes.define` skeleton & verified fonts

Verified `Font.new("rbxasset://fonts/families/<Name>.json")` families (use `Font.new`, NOT `Enum.Font.<Name>`): `Sarpanch`, `TitilliumWeb`, `Michroma`, `Zekton`, `BuilderSans`, `GothamSSm`, `Montserrat`, `Nunito`, `FredokaOne`, `SourceSansPro`, `Oswald`, `RobotoCondensed`, `RobotoMono`, `Merriweather`, `Fondamento`, `Bangers`, `PressStart2P`.

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local function rgb(r: number, g: number, b: number) return { r = r / 255, g = g / 255, b = b / 255 } end
local D, R = "rbxasset://fonts/families/Sarpanch.json", "rbxasset://fonts/families/TitilliumWeb.json"
local theme, report = Facet.themes.define({
	base = Facet.themes.neutralPackage(),
	identity = { id = "my-theme", displayName = "My Theme" },
	style = { defaultTheme = "Dark", themes = { { name = "Dark",
		colors = {
			surface = rgb(14, 18, 34), surfaceStrong = rgb(24, 30, 54), content = rgb(242, 246, 255),
			accent = rgb(0, 212, 255), onAccent = rgb(8, 12, 24), success = rgb(34, 211, 138), onSuccess = rgb(8, 22, 16),
			warning = rgb(250, 189, 47), onWarning = rgb(26, 18, 6), danger = rgb(248, 81, 110), onDanger = rgb(18, 10, 14),
		},
		extra = {
			control = rgb(30, 38, 68), controlHover = rgb(40, 50, 88), controlPressed = rgb(22, 28, 52),
			controlSelected = rgb(0, 212, 255), onSelected = rgb(8, 12, 24),
			contentSecondary = rgb(168, 184, 214), hairline = rgb(62, 80, 126),
		},
	} } },
	metrics = { radii = { panel = 12, control = 8, pill = 999 }, typography = {
		title = { size = 32, font = { family = D, weight = "Bold" } }, heading = { size = 22, font = { family = D, weight = "Bold" } },
		numeral = { size = 30, font = { family = D, weight = "Bold" } }, strong = { size = 16, font = { family = R, weight = "Bold" } },
		label = { size = 15, font = { family = R, weight = "Bold" } }, body = { size = 16, font = { family = R, weight = "Regular" } },
		caption = { size = 13, font = { family = R, weight = "Regular" } },
	} },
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
- **Use wide surfaces & compact filters well:** On wide screens (`width = "wide"`
  sheets or full destinations), keep search/filter/sort controls on **one compact
  horizontal row** (`UI.HStack { wrap = true }` with `UI.Picker { style = "menu", sizing = "hug" }`
  — never stack 3–4 full-width filter rows above a grid), and arrange
  preview + details/controls in two columns (`UI.AdaptiveStack` or `UI.HStack`)
  with a multi-column `UI.Grid` (`minCellWidth = 170`) or compact rows so all
  items, prices and actions stay visible above the fold. In editors (e.g.
  livery/color/decal), stack each option section (`Body Color`, `Accent Color`,
  `Shade`, `Decal`) on its own vertical row in a `VStack` — never place two
  `UI.Picker`s side-by-side where a menu picker can overlap a segmented picker.
- **Visual clarity:** Avoid repeating one generic white `glyph` (or oversized
  single-column `UI.Card` stock icons) or empty flat solid-color rectangles
  across catalog cards — give showcase/garage/editor screens a live 3D
  `UI.Stage` preview and put a crisp colored header banner with class/rarity
  label inside compact multi-column cards (never `UI.Label { title = "" }`); pair
  each color picker option with a small colored `Host.Frame` swatch dot
  (`BackgroundColor3`); use `UI.Avatar` rows (`userId` for players, distinct
  `icon` for non-player rows — never one newline-joined `UI.Text` blob) in
  rosters, standings and results screens (with both replay and return actions);
  use large peripheral `numeral` readouts with a caption for watched gameplay
  telemetry (e.g. rank/lap at top, speed/boost bottom-right — never cram all
  race telemetry into one tiny top pill).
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
  (bind mode-specific regions via `Visible`, **hiding hub navigation and
  non-active mode badges during active gameplay/races**, and hiding secondary
  bottom/corner HUD cards while `use(env.gameplaySuspended)` is true so HUD
  plates never overlap behind open modals on console or tablet). Put compact high-contrast status in `zone = "topbar"`
  (`leading = true`), put navigation commands in `zone = "topbar"`
  (`trailing = true`, compact icon buttons + `menu` overflow — avoid wide
  multi-button docks in `zone = "bottom"` that collide with centered overlays
  or fail `FacetUnfit` on phones), and split touch-only steering/play controls
  ergonomically across left (`zone = "bottomLeft"` for steer) and right
  (`zone = "action"` / `zone = "bottomRight"` for gas/drift/boost) thumbs —
  **show touch steering/gas buttons ONLY when `use(env.interactionClasses).touch`
  is true** (never show touch arrows on desktop or console). Keep key sub-screens (e.g. customization
  editors) reachable from the hub menu as well as detail panes so gamepad
  navigation is never trapped inside a scroll list. Give every non-essential
  region a compact second positional child (`reveal = false` when interactive),
  `mayDrop = true`, or a higher `rank`. Never draw duplicate touch
  thumbstick/jump buttons.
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

- **Fast, lean, zero-retry delivery (target ~12–15 total turns):** Everything written and returned stays in context for every later turn — every extra turn at full context costs ~75–100K tokens and slows later turns.
  1. **First call & safe Studio calls (zero retries):** **ALWAYS call `list_roblox_studios` FIRST (alone)** to get `studio_id` before any `execute_luau` call, then do one quick Edit inspect call (checking `Workspace` / `ReplicatedStorage`). `execute_luau` takes `{ studio_id, code, datamodel_type = "Edit" | "Client" | "Server" }` (no `script` field); `start_stop_play` takes `{ studio_id, is_start = true | false }`. Use `[=====[ ... ]=====]` (never `[[ ... ]]`) when assigning `script.Source` so indexed expressions like `a[b[i]]` never fail to parse; avoid unescaped `%` in `string.gsub` replacements (slice with `string.find(..., 1, true)` or escape `%%`); validate syntax (`assert(loadstring(s.Source))`) inside the same Edit call that writes each script.
  2. **Cohesive, concise 5-turn build (~50–60K output total):** Keep code **compact, data-driven, and helper-based** — avoid verbose comments or hand-rolled UI boilerplate that Facet controls (`UI.Card`, `UI.Dialog`, `UI.Badge`, `UI.ProgressView`, `UI.Avatar`, `UI.Picker`, `UI.Sheet`, `UI.Stage`, `UI.Composition`) already handle. Group related work into **5 cohesive Edit turns** (1: Theme validated synchronously + compact GameData; 2: World with `workspace.StreamingEnabled = false` so client scripts always see distant stations/checkpoints; 3: Server + Gameplay Controller; 4: Shared UI helpers + primary modals; 5: remaining modals + Main HUD). Skip `FacetDocs` queries for controls already in the Quick reference.
  3. **Strict 1-pass Play verification (5–6 fast turns, NOT 12+):**
     - Start Play (`start_stop_play(is_start = true)`).
     - Run `get_console_output` + **ONE** batched `execute_luau(datamodel_type = "Client")` that: (a) checks `FacetFailed`/`FacetUnfit` (+ `FacetUnfitDetails.Value`) on HUD **and while opening each modal** so lazy `UI.Sheet` errors are caught immediately, (b) runs `Facet.review.screens()`, (c) checks multi-device previews (`hd_1080`, `iphone_14` Portrait & Landscape, `xbox` focus), and (d) runs core functional smoke tests — returning one short pass/fail summary.
     - Do **not** call `screen_capture` when you have no image-viewer/file-read tool, and do **not** run redundant extra workspace/script listings once checks pass.
     - Stop Play (`start_stop_play(is_start = false)`). Only patch and re-verify if a real failure occurred. End with a concise summary (<= 15 lines).
- Full Studio guidance lives in [work in Studio](references/screen-craft.md#work-in-studio). For Compose Design modules, read [the design editing contract](../compose/references/design.md) and run `lute run tools/facet design check <module>`.
