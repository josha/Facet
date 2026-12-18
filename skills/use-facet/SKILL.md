---
name: use-facet
description: Design, build and refine Roblox game UI and Studio plugin interfaces with Facet, including touch, pointer and controller use. Load it before you build or change any Facet UI, a game HUD or a small edit included.
---

# Use Facet

**Design the interface first, then choose the controls that realize it.**

Facet supplies behavior: input, focus, navigation, adaptive layout, ten-foot scaling, scrims and state paint. The product supplies character through one authored theme and its own composition. Build one interface that fits this game across phone portrait, phone landscape, tablet, desktop and console.

## UI scope

- Facet owns UI. Use its 47 built-in theme-tinted icons first; generate art only for game-specific UI roles not covered. Keep gameplay HUDs transparent to the 3D world unless the brief asks for a covering surface. The game author owns the 3D world/models (`UI.Stage` merely previews them).
- Small edit: reuse existing decisions and check affected states. New interface / redesign: follow steps 1–5 below (for references, existing games or concept art, see [concept and art](references/concept-and-art.md) and [existing game](references/existing-game.md)).
- Keep context lean: rely on the Quick reference below first; only open deep `references/*` chapters or batch `FacetDocs` queries for options not listed here.

## Quick reference

### App mount, theme, Compose state & Host

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local theme = Facet.themes.quick({
	id = "my-game",
	surface = Color3.fromRGB(16, 20, 36),
	accent = Color3.fromRGB(0, 212, 255),
	font = "TitilliumWeb",
	displayFont = "Sarpanch",
	finish = "glow",
})
assert(theme.identity.id == "my-game")
```

```luau
local Facet = require(game.ReplicatedStorage.Packages.Facet)
local app = Facet.app({ name = "MyGame", theme = Facet.themes.neutralPackage() })
local UI, C = app.UI, Facet.Compose
app.mount(function()
	local modal = C.cell(nil :: string?)
	return UI.ZStack "Root" {
		width = "fill",
		height = "fill",
		UI.Card("Power") { title = "Power", glyph = "bolt", badges = { leading = { label = "New" } } },
		UI.Sheet "Shop" {
			isPresented = Facet.present(modal, "shop"),
			placement = "center",
			title = "Shop",
			content = function()
				return UI.Text { text = "Welcome", textRole = "body" }
			end,
		},
	}
end)
script.Destroying:Connect(app.dispose)
```

- **Build all `UI.*` inside `app.mount(function() ... end)`** (calling `UI.*` outside throws `no owner`). Use `C = Facet.Compose` and `Host = Facet.host(app.runtime)` for unwrapped Roblox primitives: `Host.Frame { Size = UDim2.fromOffset(18, 18), BackgroundColor3 = c, Host.UICorner { CornerRadius = UDim.new(1, 0) } }` (pass Roblox events directly as keys like `InputBegan = fn` — **`Compose.on` does not exist**; for press-and-hold buttons like gas/steer/drift/boost, use `UI.Button { label = "GAS", onPointerDown = fn, onPointerUp = fn }`).
- **Theme:** Use `Facet.themes.quick({ id, mode?, surface?, surfaceStrong?, content?, accent?, danger?, success?, warning?, font?, displayFont?, finish?, radii?, scrimOpacity? })` (`finish`: `"flat" | "raised" | "glow" | "hard"` or full `Finish` table; auto-derives contrast-safe `onAccent`/ink). Verified font families: `Sarpanch`, `TitilliumWeb`, `Michroma`, `Zekton`, `BuilderSans`, `GothamSSm`, `Montserrat`, `Nunito`, `FredokaOne`, `SourceSansPro`, `Oswald`, `RobotoCondensed`, `RobotoMono`, `Merriweather`, `Fondamento`, `Bangers`, `PressStart2P`. Use `Facet.themes.define(spec)` when you need custom rules, skins or extra palette tokens.
- **State:** `C.cell(v)` (`c:peek()` in callbacks, `c:set(v)` / `c:update(fn)`). **`use` is always the callback parameter** (`function(use) return use(c) end`, `C.formula(function(use) ... end)`, `C.watch(function(use) ... end)`, `C.show(function(use) ... end, build, fallback?)`) — **`C.use` does not exist**. **NEVER construct `UI.*`/`Host.*` nodes inside `C.formula`** (formulas are for pure data/text/filtered lists only and run without an owner); for reactive UI subtrees use `C.show`, `C.switch(src, branches, fallback?)` (return one Instance or `C.fragment`), or `C.keyed({ from = listOrFormula, key = fn, render = function(itemCell, indexCell, key) ... end })` (works directly inside `UI.VStack`/`UI.HStack`/`UI.Grid`). `C.fragment(function() return rows end)` is static. Also `C.cleanup(fn)`, `C.static(obj)`.
- **Modals:** Pass `Facet.present(activeModalCell, "shop")` to `isPresented` on `UI.Sheet` / `UI.Dialog` — no `onPresentedChange` guard needed, and direct switching between modals works safely. Both `UI.Dialog` and `UI.Sheet` include a theme-aware dimmed backdrop scrim (`scrim = false` to opt out), automatic gamepad `B` dismiss hints on console (auto-hidden on desktop and touch; `Esc` stays reserved for Roblox's system menu), and nested Dialog-over-Sheet ZIndex stacking. **Omit `detents` on centered `UI.Sheet`s**: centered sheets default to content-hugging height (`hug`) bounded by the safe area with automatic overflow scrolling, avoiding dead empty voids on settings, queues, livery, codes and results.
- **Formatting & Naming:** Use `Facet.format.grouped(n, { decimals? })`, `Facet.format.compact(n)` (`12.5K`), `Facet.format.duration(sec)` (`1:42`), or `UI.Stat` so raw floats never leak into HUD text. String literal `UI.VStack "Card" { ... }`; computed names need parens `UI.VStack(row.id) { ... }`. Layout containers (`VStack`/`HStack`/`ZStack`/`Grid`) safely ignore `nil`/`false` children and flatten nested child arrays.

### Core controls

Props accept static values or reactive fns/cells (`(cell)` takes `C.cell(...)`, including `actions` on `Dialog`/`Sheet`/`Callout`). `Space`=num|`"xs"|"s"|"m"|"l"|"xl"`; `Size`=num|`"fill"`|`"hug"`; `Align`=`start|center|end|stretch`; `Dist`=`start|center|end|spaceBetween|spaceAround|spaceEvenly`; `Surface`=`surface|panel|pane`; `TextRole`=`caption|label|body|heading|title|control|strong|numeral`; `Zone`=`topLeft|top|topRight|left|center|right|bottomLeft|bottom|bottomRight|topbar|action`; `Placement`=`automatic|adaptive|bottom|side|center`; `Detent`=`medium|large|hug|{id,fraction|height}`; `Scrim`=`bool|"dark"|"light"|"none"`; `Shortcut`=`KeyCode|{key?,gamepad?,showHint?}`; `Action`/`DialogAction`=`{id,label,role?:"default"|"cancel"|"destructive",enabled?,onActivate}`; `PickerOption`=`{value,label,icon?}`; `RadialItem`=`{id,label,icon?,onSelect}`.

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
| `UI.Sheet` | `title: Str?`, `isPresented: Bool`, `onPresentedChange: ((boolean) -> ())?`, `placement: Placement?`, `width: ("automatic" \| "narrow" \| "wide")??`, `detents: { Detent }?`, `scrim: Scrim?`, `actions: { Action }??`, `closeButton: (boolean \| Str)?`, `content: Gui \| () -> Child` |
| `UI.Dialog` | `title: Str?`, `isPresented: Bool`, `onPresentedChange: ((boolean) -> ())?`, `scrim: Scrim?`, `content: (() -> Instance)?`, `actions: { DialogAction }??` |
| `UI.Popover` | `isPresented: Bool`, `onPresentedChange: ((boolean) -> ())?`, `trigger: GuiButton?`, `source: (GuiObject \| { node: GuiObject } \| { rect: Rect })??`, `closeButton: boolean?`, `content: () -> Child` |
| `UI.Callout` | `anchor: GuiObject`, `title: Str?`, `content: Gui \| () -> Instance?`, `steps: { index: number, count: number }?`, `actions: { Action }??`, `closeButton: boolean?`, `onRetire: (reason: string) -> ()` |
| `UI.NavigationStack` | `path: Value<{ NavigationEntry<P> }>`, `root: NavigationDestination<P>`, `destinations: { [string]: NavigationDestination<P> }`, `backLabel: Str?` |
| `UI.Card` | `title: Str`, `caption: Str?`, `image: Str?`, `artwork: (() -> GuiObject)?`, `glyph: string?`, `badges: CardBadges?`, `onActivate: () -> ()?`, `primaryAction: CardAction?`, `reveal: ("automatic" \| "always")?` |
| `UI.Stage` | `content: (rt, world, live) -> (() -> ())??`, `camera: Camera \| CFrame?` |
| `UI.RadialMenu` | `label: Str?`, `items: Input<{ RadialItem<V> }>`, `isPresented: Value<boolean>?`, `holdAction: InputAction?`, `launcher: boolean?` |
| `UI.Button` | `label: Str?`, `icon: Str?`, `name: Str?`, `appearance: Str?`, `enabled: Bool?`, `selected: Bool?`, `shortcut: (KeyCode \| ShortcutBinding)?`, `onActivate: () -> ()?`, `onPointerDown: ((InputObject) -> ())?`, `onPointerUp: ((InputObject) -> ())?` |
| `UI.Text` | `text: Str`, `textRole: TextRole?`, `wrap: Bool?` |
| `UI.Stat` | `value: Num \| Str`, `label: Str?`, `icon: string?`, `format: ("grouped" \| "compact" \| "integer" \| "duration")?`, `decimals: number?`, `prefix: Str?`, `suffix: Str?`, `layout: ("stacked" \| "inline")?`, `surface: Surface?`, `status: Status??` |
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

Rows marked **cell** show the writable-cell variant (`C.cell(initial)`).

- **Topbar HUD (`UI.Composition` + `UI.Region`):** One `Composition` per HUD; rank 1–5; pass primary child then optional compact child (`reveal = false` is auto-set when the compact child is interactive). Keep Region children `width = "hug"` (never `width = "fill"`). `zone = "topbar"` stays inside Roblox's topbar strip when children are single-row `<= 44 px` tall: put compact high-contrast status in `leading = true` (1-value compact form) and concise nav + `menu` overflow in `trailing = true` (2-button compact form) so both fit 390 px phone portrait cleanly. Hide hub nav during active gameplay and hide secondary bottom/corner HUD cards while `use(env.gameplaySuspended)` is true. `app.presentToast("Saved!")` or `app.presentToast({ message = "...", status = "success", position = "top" })` automatically clears active `Composition` top/bottom HUD plates.
- **Layout:** Native `Size` on leaf controls (`UI.ProgressView` takes `value` + `Size = UDim2.new(1, 0, 0, 8)` — never `width`); `width = "fill"` on wrapping `HStack`s; `AdaptiveStack` for two-column panes that stack on narrow screens; `Grid` (`minCellWidth`) for responsive cards. On short landscapes (`use(env.isShort)`), place preview/filters beside cards/CTAs so buy/select actions stay above the fold.
- **Overlays & Navigation:** `UI.Dialog` is always centered for confirmations/alerts; `UI.Sheet { placement = "center", width = "wide" }` for multi-section tasks (`UI.Sheet` scrolls automatically on overflow — never nest `UI.ScrollView` inside `UI.Sheet` content). Close open modals on gameplay transitions. `UI.Popover` needs a mounted `trigger`/`source` GuiObject. `UI.Callout` takes a mounted `anchor`, static whole-number `steps = { index = 1, count = 3 }` (mount per step via `C.switch`), and at most 2 `actions`. Clone `NavigationStack` path before mutating.
- **Cards, Stages & Radials:** Prefer `UI.Card` for catalog/inventory/reward items. Inside `UI.Stage` `content = function(rt, world, live)`, parent 3D models to `world` and use `C.watch(...)` (never `rt:watch`). `UI.RadialMenu` items need unique non-reserved `id`s (never `"close"`/`"cancel"`); set `launcher = false` when triggered from your own button.
- **Buttons, Shortcuts & Pickers:** Use `appearance = "emphasis"` for the primary CTA per screen; name icon-only buttons; use `onPointerDown`/`onPointerUp` on `UI.Button` for press-and-hold touch controls (gas/steer/drift/boost). Pass non-reserved shortcuts (`shortcut = Enum.KeyCode.E` or `shortcut = { key = Enum.KeyCode.B, gamepad = Enum.KeyCode.ButtonX }`; never `Escape`/`Tab`) directly on key HUD/modal `UI.Button`s for automatic keyboard/gamepad badges (auto-hidden on touch; `showHint = false` to suppress). `UI.Picker` defaults to `sizing = "fill"` — use `style = "menu", sizing = "hug"` inside one wrapping `HStack` for compact filter/sort bars, `style = "segmented"` only for 2–4 short choices, and `style = "automatic"` for 5+ options.

### Valid `Icons.names` (47 public names)

`bag`, `bolt`, `calendar`, `car`, `chat`, `check`, `checkmark`, `chevron.down`, `chevron.first`, `chevron.last`, `chevron.leading`, `chevron.trailing`, `chevron.up`, `chevron.up.chevron.down`, `clock`, `close`, `coin`, `crown`, `decrement`, `edit`, `flag`, `gem`, `gift`, `heart`, `increment`, `lock`, `menu`, `more`, `mute`, `person`, `settings`, `speaker`, `star`, `status.error`, `status.info`, `status.success`, `status.warning`, `timer`, `trash`, `trophy`, `view.grid`, `view.list`, `view.table`, `volume`, `vote.down`, `vote.up`, `wrench`. Register custom icons in your theme.

## 1. Settle the concept, then the theme

### Write the card

Write a concise ~8-line direction card comment at the top of your theme module (premise, lead, ground, palette, type, finish, controls, signature) with concrete values and >=5 departures from Neutral. Build the theme with `Facet.themes.quick(...)` (or `Facet.themes.define(...)` when customizing rules/skins) and state `finish` explicitly ([Finish](references/finish.md)). When an image/capture viewer is available, compare `app.specimen()` beside the concept ([concept and art](references/concept-and-art.md)).

## 2. Build the screens with shared parts

Give every screen/modal a real Facet owner (`Composition`, `Sheet`, `Dialog`, `Popover`, `NavigationStack`, `TabView`) so Facet owns focus entry/return, gamepad `B` dismissal, scrims and `suspendGameplay = true`. Never swap screens with bare `C.show` or manually set `GuiService.SelectedObject`.

- **Wide & compact surfaces:** Keep search/filter/sort on one compact horizontal row (`HStack { wrap = true }` + `Picker { style = "menu", sizing = "hug" }`), arrange preview + controls in two columns (`AdaptiveStack`) and items in multi-column `Grid` (`minCellWidth = 170`). Stack separate editor sections (Body Color, Accent, Decal) vertically in a `VStack` so pickers never overlap.
- **Visual craft:** Give showcase/garage/editor screens a live 3D `UI.Stage` preview and compact cards with colored top accent strips (`Host.Frame` with item color) and rarity/stat badges — **never repeat the same stock white `glyph` (like `"car"` or `"bolt"`) on every card in a grid**. Pair color options with colored swatch frames. Use `UI.Avatar` rows (`userId` for players, distinct `icon` for NPCs — never one newline-joined text blob) in rosters/standings/results, with both replay and return CTAs. Use `UI.Stat` (`layout = "inline"` in topbar pills, `"stacked"` with `surface = "panel"` for peripheral currency/speed/rank/lap readouts) so primary values stand out cleanly with zero raw float leaks. Reserve `wrap = true` for sentences; keep names, values and headings single-line with explicit `textRole`.

## 3. Make one build fit every screen

Adapt from room, not device names: call `local env = UI.environment()` once and prefer `AdaptiveStack`, `Grid`, `NavigationSplitView`, `TabView` and `Composition`.

- Put every HUD region in one `Composition` (bind mode visibility with `Visible`). Keep navigation in `zone = "topbar"` (`trailing = true`) rather than wide bottom docks that collide on phones.
- Show touch-only gameplay buttons (left `bottomLeft` steer, right `action`/`bottomRight` gas/drift/boost) **only when `use(env.interactionClasses).touch` is true** (never on desktop or console, and never duplicate Roblox's thumbstick/jump).
- Keep key sub-screens reachable from the hub menu as well as detail panes so gamepad focus is never trapped inside a scroll list.
- See [screen craft](references/screen-craft.md) for full adaptive, topbar, ten-foot and review rules.

## 4. Look, then repair

Check Fit -> Lead -> Identity -> States -> Response -> Craft ([look and repair](references/look-and-repair.md)). When Play tools are enabled, run `Facet.review.screens()` and check `FacetFailed`/`FacetUnfit` across `hd_1080`, `iphone_14` Portrait/Landscape (`SetOrientationAsync` on mobile only) and `xbox` gamepad focus; fix every `empty-screen`, `build-failed`, `runtime-error`, `crushed-text` and `high` finding.

## 5. Build with Facet, not around it

Use Facet controls for layout, text, badges, avatars, progress, timers, chips, state and motion ([runtime](references/runtime.md)). Use `Host` only for unwrapped primitives (`UIPadding`, `UIGradient`, `UIStroke`, `UISizeConstraint`, 3D world parts).

## Find the implementation route

Query `FacetDocs` only for options not in the Quick reference (`loadstring(ServerStorage.FacetDocs["search.luau"].Value)()({ "A", "B" })` or `lute run tools/facet docs --search TERM`).

| Task | Reference |
| --- | --- |
| Screen craft, adaptive rules, review & Studio guide | [Screen craft](references/screen-craft.md) |
| Direction card, concept art & `app.specimen()` | [Concept and art](references/concept-and-art.md) |
| Adapting an existing game UI | [Existing game](references/existing-game.md) |
| Runtime, sizing, input & native-to-Facet map | [Runtime](references/runtime.md) & [details](references/runtime-details.md) |
| Control choice, navigation & game screens | [Choose](references/choose.md), [game screens](references/game-screens.md) |
| Theme `finish`, fonts & image skins | [Finish](references/finish.md), [game themes](references/game-themes.md) |
| Scene-led places, collections & display | [Place](references/place.md), [art](references/art.md), [patterns](references/patterns.md), [compact](references/compact-compositions.md), [info display](references/information-display.md) |
| Design principles & quick review | [Game UI design](references/GAME_UI_DESIGN_GUIDE.md), [look and repair](references/look-and-repair.md), [critique-ui](../critique-ui/SKILL.md#quick-review) |

## Work in Studio

1. **First call & safe edits:** Always call `list_roblox_studios` first (alone) to get `studio_id`, then one quick Edit inspect call. `execute_luau` takes `{ studio_id, code, datamodel_type }`. Use `[=====[ ... ]=====]` (never `[[ ... ]]`) when assigning `script.Source`, escape `%` as `%%` in `string.gsub`, and assert `loadstring(s.Source)` inside the same Edit call that writes each script.
2. **Cohesive, concise 4–5 turn build:** Keep code compact, data-driven, and helper-based using `Facet.themes.quick`, `Facet.present`, and Facet's high-level controls. Batch related work into cohesive Edit turns (1: Theme + GameData; 2: World with `workspace.StreamingEnabled = false`; 3: Server + Gameplay Controller; 4: Shared UI helpers + primary modals; 5: remaining modals + Main HUD). Skip `FacetDocs` queries for controls already in the Quick reference.
3. **Verification:** If Play tools (`start_stop_play`) are available, run one batched Client check covering `FacetFailed`/`FacetUnfit` (HUD + opening each modal), `Facet.review.screens()`, multi-device checks (`hd_1080`, `iphone_14` Portrait/Landscape, `xbox`), and core gameplay smoke tests, then stop Play. If running in single-pass Edit-only mode, verify syntax (`loadstring`), theme creation, and data integrity in Edit and finish cleanly.
