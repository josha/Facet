# Custom themes

A game-owned theme package supplies semantic colors, typography, metrics, icons
and optional artwork. Facet compiles the theme package into native StyleRules.
A StyleLink applies those rules to the target tree. To change the look, change
the theme package. Do not add repeated paint overrides to each screen.

A rule can refer to the theme in two ways only: `{ role = name }` for a palette
color and `{ metric = path }` for one finite number. A metric reference cannot
make a `UDim`, a `UDim2`, a `Vector2` or a sequence. The
[design-system walkthrough](#design-system-walkthrough) shows what to do for
those types.

## Choose the visual direction

Choose the direction before building a shared panel helper. The skill's
[direction card](../../skills/use-facet/SKILL.md#write-the-card)
turns the brief into visible decisions, and [finish](../../skills/use-facet/references/finish.md)
maps each decision to a theme value. A professional tool can use quiet,
familiar styling; a game should express its world beyond an accent color.
See [theme direction](../../skills/use-facet/references/game-themes.md#choose-a-direction)
for a target chosen from concepts or supplied by the user, and
[rich skinning](skinning.md) for image surfaces.

## Upload original art

Follow the [asset upload route](../../skills/use-facet/references/asset-upload.md)
for authored illustrations, icons and theme surfaces.

## Define and validate

Plan one complete task and its visual states. Reserve quiet live-text areas
and stable space for changing status within its visual direction. Include
choices, actions and return paths when the task uses them.

1. Choose a base package that supports the direction, or use the neutral package for its complete defaults.
2. Implement the type, control surfaces, state treatment and needed artwork.
3. Validate the complete definition, then build that task in Studio.
4. Inspect and repair its rendered states before applying the theme across more screens or making the first delivery.

Check its initial and accepted states at the supported device sizes, including
short landscape layouts. A valid definition cannot prove that art loads,
controls build, or the composition fits. Compare the actual capture with the
visual references before delivery. A palette and hero illustration alone do
not prove that the controls and composition express the game.
For choices, inspect selection and focus together. For actions, compare
placement before and after feedback. Preserve the chosen materials and type
hierarchy during repairs.
The skill's [look and repair step](../../skills/use-facet/SKILL.md#4-look-then-repair)
includes these checks in the initial build; the user should not need to request
a separate polish pass.

RGB values in a theme package use normalized channel tables. Native code still
uses Roblox datatypes for explicit properties.
This small example shows the definition contract, not a finished visual direction.

```luau
local definition = Facet.themes.neutralPackage()
definition.identity.id = "my-game"
definition.identity.displayName = "My Game"
definition.metrics.controlSizes.regular.height = 48
definition.metrics.typography.title.size = 28
local package, report = Facet.themes.define(definition)
assert(report.ok, "Invalid game theme")
```

`report.advice` names type roles that are too close to `body` to lead, such
as a `numeral` that reads as body text. The definition stays valid.
Inspect those roles against the task and chosen direction. A dense table can
use a restrained scale; a deciding value can need stronger emphasis.

If validation fails, `define` returns `nil` and a report. It validates the RGB
channels and the semantic foreground and background contrast pairs. A
neutral-package fallback can hide a rejected custom theme. Repair the report
instead, then verify the intended paint on actual controls. A
successful numeric contrast check does not prove that every image background or
selected state is readable. Examine the actual controls in Studio.
For labels over artwork, [protect the text area](../../skills/use-facet/references/game-themes.md#protect-labels-from-artwork)
with a quiet region or a stable backing. Inspect selection and focus together
at the smallest supported presentation; do not infer readability from a clean
geometry report or a successful palette check.

A theme package contains these fields:

| Field | Content |
|---|---|
| `identity` | Stable id, display name, version and schema metadata. |
| `style` | `defaultTheme` and the named palette array `themes`. |
| `metrics` | Typography, spacing, corner radii, control sizes and control-specific measures. |
| `icons` | Semantic icon names mapped to image content, declared assets or font glyphs. |
| `assets` | Art declarations with content ids and optional slice geometry. |
| `chrome` | Native or image-based skin recipes for semantic control slots. |
| `rules` | Additional native `{ selector, properties }` rules. A property value `{ role = "content" }` takes that palette colour, so the rule follows a palette change. `{ metric = "strokes.outline" }` reads a numeric metric after distance scaling. Literal numbers remain fixed. |

Each palette has `name`, `colors` and `extra`.

- The main color roles include surfaces, content, accent, and the semantic
  success, warning and danger pairs.
- The extras hold the hover, pressed, selected and secondary-content values.
  When a palette sets `control` and not `controlHover` or `controlPressed`,
  `define` makes the missing values from `control`. A copy of
  `neutralPackage()` already sets both. Set them to `nil` to derive them.
- Optional extras change nothing until you declare them. `selection` and
  `onSelection` paint an on or chosen mark: the switch, the checked box, the
  slider fill and the underline, and a chosen Chip and a selected link Button.
  Use them when the theme marks "on" with a neutral, for example a light ink on
  a dark theme, and keeps `accent` for emphasis buttons. Without them the marks
  use `accent` and `onAccent`. `scrim` is the backdrop color of a modal. Without
  it the backdrop is black. `inverseSurface` and `onInverse` paint
  `appearance = "inverse"`. Without them they are `contentStrong` and
  `surface`.
  `tableHeader`, `tableRow` and `tableRowAlternate` paint the Table header
  band, rows and alternate rows. Without them they are `control`, `control`
  and `controlHover`.
- A disabled Button fades its plate to 60% transparency through
  `BackgroundTransparency`, so a disabled action does not look enabled.
  `dimDisabledPlates = true` blends the plate toward `surface` instead.
  `dimDisabledPlates = false` dims only the text.
  `strongHairlineOpacity` sets how visible `facet-divider-strong` is.
  `artTint` multiplies the control, field and panel art of a palette, for a
  dark palette over light art.
- The required type roles are caption, label, body, heading, title, control,
  strong and numeral.

`define` raises the typography scale when its smallest role is below the
floor. The floor is `controls.typography.minimumSize`: 16 in Facet Neutral,
and never less than 14. Distinct sizes stay in order, at least one pixel
apart. Sizes above the floor stay unchanged when that order permits. Distance scaling and the player's preferred text
size apply to the resolved scale.

The [API reference](../reference/nodes/Themes.md) lists every color name.

## Apply and switch

Give the same theme package readable to the controls and to the StyleSheet.
`controls` uses it for metrics, icons and artwork. The StyleSheet supplies the
native paint. `Facet.app({ theme = selectedPackage })` gives it to both. When
you also select a palette, make and parent the sheet inside the screen owner,
as [Styling](styling.md) describes.

```luau
local selectedPackage = Compose.cell(package)
local selectedPalette = Compose.cell(package.style.defaultTheme)
local UI = Facet.controls(runtime, { theme = selectedPackage })
local function Screen()
    local sheet = Facet.themes.createStyleSheet(runtime, selectedPackage, {
        theme = selectedPalette,
    })
    return Host.ScreenGui {
        sheet,
        Host.StyleLink { StyleSheet = Compose.static(sheet) },
        UI.Button { label = "Continue", onActivate = onContinue },
    }
end
```

Explicit Instance paint properties override the native stylesheet paint. Set
them only when the screen needs that override.

Keep native sizing in the layout of the screen. `controlSizes` and typography
feed the control measurements and paint.

`metrics.radii.tab` sets the corner radius of filled top tabs and their track.
Facet Neutral uses 999 for pills. Use 0 for square tabs or a smaller pixel
radius to match rounded artwork. It does not change sidebar or bottom tabs.

A fourth, smaller size step is optional. `controlSizes.xsmall` (`height`,
`paddingX` and `iconSize`) is the step that a dense toolbar or tag row asks for
with `controlSize = "xsmall"`. Without it, the step is one step below
`compact`: 28, 4 and 12 with the neutral values. On touch, a Button with text
grows to `targetSizes.minimum`, so use `xsmall` only for pointer rows. An icon
Button keeps its plate and gets a larger hit target. See
[touch targets](../reference/nodes/Button.target.md).

Dense rows for a mouse are also optional. `targetSizes.pointer` (24 up to
`targetSizes.minimum`) is the row height of floating Menu and Picker menu rows
while the input is pointer-only: a mouse, no touch and no gamepad. When touch
or a gamepad becomes available, the rows grow back to `targetSizes.minimum`.
Without it (Facet Neutral), each row keeps the 44 pixel floor.
`strokes.utility`, when it is more than 0, draws an outline of that width on a
`utility` Button. `controls.shortcutHint.capStroke` sets the width of the
ShortcutHint cap outline, and 0 removes it. Without it, the cap uses
`strokes.hairline`. `controls.button.captionStroke` sets the width of the
outline on a Button `caption` and on the rim hint of a circle Button, and 0
removes it. Without it, the outline is 1.5 pixels wide. A Notice with the standard appearance pads its content by
the `panel` chrome `contentInsets`, and not less than 8 pixels. The layout constructors read the
spacing steps from `metrics.space` of the theme package of the controls. A
change to `space.m` changes each `gap` or `padding` that uses the `m` step.

## Design-system walkthrough

This walkthrough gives one game three families of surface: HUD plates over
the world, windows that hold a task, and sheets that rise over play. Each
family gets its own colors and edge from the theme, and each palette can
change them. No screen sets a paint property.

Limit: a metric reference is numeric only. `{ metric = "strokes.hud" }` gives
a number, such as a `Thickness`, a `TextSize` or a `Rotation`, and follows
distance scaling and a theme change. A corner radius is a `UDim`, so a rule
states it as a data value with literal numbers, `{ udim = { 0, 6 } }`. The
other data values are `udim2`, `vector2`, `colorSequence` and
`numberSequence`. A data value does not follow a metric. `define` rejects a
metric reference that does not name one finite number. It does not check that
the property takes a number, so do not give a metric to a `UDim` property.

### 1. Add palette roles

A palette role is a named color in `colors` or `extra` of each palette. The
names that Facet uses are in the [palette reference](../reference/nodes/Themes.palette.md).
Add the names of your game beside them. Give each palette every new role, so
a palette change has a value for each rule.

### 2. Add the numbers

Put each number that a rule needs in `metrics`, under a path of your own, such
as `metrics.strokes.hud`.

### 3. Write one rule set for each family

A family is a style tag. Write the rules against the tag, with a role for
each color and a metric for each number. The definition with all three parts:

```luau
local definition = Facet.themes.neutralPackage()
definition.identity.id = "harbor"
definition.identity.displayName = "Harbor"
for _, palette in definition.style.themes do
	local dark = palette.name == "Dark"
	local extra = assert(palette.extra, "the neutral palettes have extra roles")
	extra.hudPlate = if dark then { r = 0.05, g = 0.09, b = 0.14 } else { r = 0.93, g = 0.96, b = 0.98 }
	extra.hudEdge = if dark then { r = 0.38, g = 0.84, b = 0.93 } else { r = 0.05, g = 0.36, b = 0.47 }
	extra.windowEdge = if dark then { r = 0.32, g = 0.36, b = 0.43 } else { r = 0.62, g = 0.66, b = 0.72 }
	extra.sheetPlate = if dark then { r = 0.09, g = 0.11, b = 0.15 } else { r = 0.99, g = 0.98, b = 0.96 }
end
definition.metrics.strokes.hud = 2
definition.metrics.strokes.window = 1
definition.rules = {
	{ selector = ".harbor-hud",
		properties = { BackgroundColor3 = { role = "hudPlate" }, BackgroundTransparency = 0.25 } },
	{ selector = ".harbor-hud::UIStroke",
		properties = { Color = { role = "hudEdge" }, Thickness = { metric = "strokes.hud" } } },
	{ selector = ".harbor-hud::UICorner", properties = { CornerRadius = { udim = { 0, 6 } } } },
	{ selector = ".harbor-hud >> .facet-text", properties = { TextColor3 = { role = "hudEdge" } } },
	{ selector = ".harbor-window::UIStroke",
		properties = { Color = { role = "windowEdge" }, Thickness = { metric = "strokes.window" } } },
	{ selector = ".harbor-sheet", properties = { BackgroundColor3 = { role = "sheetPlate" } } },
}
local package, report = Facet.themes.define(definition)
assert(package, report.errors[1] and report.errors[1].message)
```

`>>` selects a descendant and `>` a child, as in any Roblox `StyleRule`. A
rule for a family can thus restyle the Facet controls inside it, such as the
text above. [Game-specific rules](styling.md#game-specific-rules) owns the
selector and pseudo-instance contract.

### 4. Tag the surfaces

Mark the root of each surface with `Facet.tag`. A layout container that has
a tag from `Facet.tag` takes its background from the StyleSheet.

```luau
local function Wallet(UI)
	return Facet.tag(UI.HStack "Wallet" { gap = "s", padding = "s",
		UI.Text "Coins" { text = "1,250", textRole = "numeral" } }, "harbor-hud")
end
local function SettingsBody(UI)
	return Facet.tag(UI.VStack "Settings" { gap = "m", padding = "m" }, "harbor-window")
end
local function ShopBody(UI)
	return Facet.tag(UI.VStack "Shop" { gap = "m", padding = "m" }, "harbor-sheet")
end
```

Use `SettingsBody` as the content of a page or a Dialog and `ShopBody` as the
`content` of a Sheet. The plate of a Dialog, a Sheet or a Popover itself comes
from the theme `chrome`; change it with [rich skinning](skinning.md).

### 5. Apply and check

Give the package to the app one time, `Facet.app({ theme = package })`, as
[Apply and switch](#apply-and-switch) describes. Then check in Studio:

- each family in each palette, because a contrast check does not see a
  custom role;
- the HUD family over a bright and a dark part of the world;
- a ten-foot display, where `strokes.hud` scales and the literal corner
  radius does not.

## Motion tokens

`metrics.motion` holds every motion value the controls use. A package can
override any one of them; the rest come from Facet Neutral. The Neutral values:

| Group | Tokens |
|---|---|
| Paint | `fast` 0.12, `normal` 0.2, `press` 0.08, `hover` 0.15 (both no slower than `normal`) |
| Role timings (`enter`, `exit` seconds) | `popover` 0.15/0.1, `dialog` 0.2/0.15, `reveal` 0.25/0.2, `sheet` 0.3/0.2, `toast` 0.2/0.2, `radial` 0.2/0.12 (and `slot` 0.16) |
| `durations` (seconds) | `pressLift` 0.1 (drag press and release), `tabFade` 0.2, `pageTurn` 0.3, `popoverSheetExit` 0.2, `rowDeparture` 0.24, `rowArrival` 0.24 (collection `arrival`), `cardFade` 0.15, `regionPop` 0.15, `fieldReject` 0.24, `buttonPop` 0.45, `scrollReveal` 0.25, `focusPulse` 1, `busyLoop` 1, `progressLoop` 1, `spinnerLoop` 1.4, `glide` 0.22, `trailDelay` 0.3, `trailSettle` 0.35, `zoomPresent` 0.3 (zoom transition), `tabChrome` 0.3 (tab bar slide when placement changes to or from `"none"`) |
| `springs` (`period`, `damping`) | `snappy` 0.2/1, `quick` 0.18/1, `control` 0.25/1, `move` 0.3/1, `sheet` 0.4/1 |
| `materialize` (scales) | `anchored` 0.9, `menu` 0.96, `modal` 0.94, `branch` 0.3, `lift` 1.04, `radialSpread` 0.2, `popOvershoot` 0.25, `popDecay` 3, `zoom` 0.92 (zoom transition plate with `scale = true`) |
| `distances` | `menuSlide` 32 pixels, `parallax` 0.3, `dim` 0.1, `rowArrival` 12 pixels (collection `arrival` rise) |
| `easing` (Compose easing names) | `present` `outCubic`, `fade` `outQuad`, `trail` `linear` (a fade that trails its travel), `zoomFade` `outCubic` and `zoomScale` `outSine` (zoom transition content opacity and plate size) |
| `styles` (EasingStyle names) | `paint` `Quad`, `scroll` `Quad`, `page` `Cubic`, `fling` `Back`, `pulse` `Sine` |
| Other | `fling.friction` 3, `fling.maxSpeed` 4000 pixels per second (a release velocity is clamped to it before it seeds a settle), `fling.projection` 0.08 seconds (how far a row swipe projects its release), `revealFadeShare` 0.5, `unfoldStart` 0.25, `restLimit` 0.25, `frameLimit` 0 (off; above 0, the most time the first frame of a navigation transition adds, and the readiness fallback starts after the first laid-out frame) |

- A role timing is the time a surface takes to arrive (`enter`) and to leave
  (`exit`).
- A duration is one fixed-length animation or loop.
- A spring is a period in seconds (the time one oscillation would take) and a
  damping ratio; 1 never overshoots.
- A materialize value is the scale a surface grows from, or to for `lift`.
- A distance is in pixels (`menuSlide`) or a share of the page (`parallax`,
  `dim`).
- An easing name is a function of `Compose.easing`, and a style name is an
  `Enum.EasingStyle` item.

## Coverage and icons

`checkCoverage(package, needs)` accepts a list of requirements. For example:

- `{ kind = "color", name = "accent" }` checks each palette.
- `{ section = "metrics.typography", name = "body", fields = { "size" } }`
  checks numeric fields.

The report lists the covered entries and the missing entries.

The game glyphs, such as `settings`, `bag`, `coin` and `heart`, draw filled image
art from [`assets/icons/upload-manifest.json`](../../assets/icons/upload-manifest.json).
Those images are Open Use, so any experience can load them. The names that
controls use for their own parts, such as `close`, the chevrons, `checkmark`,
`vote.up`, `vote.down` and `view.grid`, draw as native Path2D strokes in the theme's icon color. Every standard name has
a stroke glyph, which draws when the name has no image art. To use other art,
map the name to image content or a font glyph in the theme package `icons`. That
art takes precedence. An unknown name causes an error.

Icons resolve through `themes.resolveIcon`. An icon entry is image content,
the name of a declared asset or a font glyph. A font glyph is
`{ font, codepoint, tintRole? }`. `font` is a `Font` or a font spec, and
`codepoint` is the glyph's Unicode codepoint. `tintRole` has the same meaning
as on an asset record. A state map can mix kinds:

```luau
local iconFont = { family = "rbxassetid://1234" }
local package, report = Facet.themes.define({
	identity = { id = "harbor" },
	icons = {
		["game:coin"] = { font = iconFont, codepoint = 0xE001 },
		["game:star"] = {
			default = { font = iconFont, codepoint = 0xE002 },
			selected = "rbxassetid://5678",
		},
	},
})
assert(package, report.errors[1] and report.errors[1].message)
```

The sample font id and codepoints are placeholders. Use the values of your own
icon font. The `icons` factory option and `Facet.app({ icons = ... })` accept
the same entries without a theme package.

Each control that takes an icon name can draw a font glyph. The glyph uses the
same state colors and transparency as image icons. Its text size is the short
side of the icon box. It does not use `TextScaled`. The glyph is a TextLabel
named `Glyph` inside the icon ImageLabel. The ImageLabel keeps its name and
size, and its `Image` is empty. `themes.define` rejects a glyph without a font
or with a codepoint that is not an integer from 0 to 0x10FFFF.

Use an icon font that has real icon designs. Do not use arbitrary letters or
symbols as interface icons. An emoji can be an icon; check that the Roblox emoji
font draws it. An image or font declaration does not
prove ownership or successful loading. Keep the asset provenance with the theme
package. Verify the icons at native scale in the running application.

See [rich skinning](skinning.md) for artwork.

## Maintained packages

`Facet.themes.neutralPackage()` supplies the built-in neutral package. Game-owned
packages live in `examples/themes`: Classic Desktop, Glossy Mobile, Fantasy
Parchment, Pixel Quest and Sci-fi HUD provide different visual systems.
Use these as implementation references. Adapt a package when it fits the chosen
direction, or define another. The catalog does not limit possible styles.
Inspect semantic states and art in the running experience.

A package derived from Facet Neutral receives its Dark palette. Declare other
palettes explicitly. Check each module's builder contract before using it;
offline validation does not prove that its assets load in the experience.
