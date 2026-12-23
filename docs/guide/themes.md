# Custom themes

A theme package supplies semantic colors, typography, metrics, icons, and optional artwork. Facet compiles it into native StyleRules applied via StyleLink. Change the look in the theme package, not with per-screen overrides.

## Choose the visual direction

Pick a direction before building helpers. Use the [direction card](../../skills/use-facet/SKILL.md#write-the-card), [finish](../../skills/use-facet/references/finish.md), [theme direction](../../skills/use-facet/references/game-themes.md#choose-a-direction), and [rich skinning](skinning.md).

## Upload original art

Follow the [asset upload route](../../skills/use-facet/references/asset-upload.md) for illustrations, icons, and surfaces.

## Define and validate

Plan one complete task and its states with quiet text areas and stable status space:

1. Pick a base package, or start from `neutralPackage()`.
2. Define typography, control surfaces, states, and artwork.
3. Validate the definition, then build the task in Studio.
4. Inspect and repair rendered states before scaling across screens.

Verify initial and accepted states across supported sizes (including short landscape), selection with focus, and action placement before/after feedback; see [look then repair](../../skills/use-facet/SKILL.md#4-look-then-repair). Theme RGB values use normalized channel tables (native properties still use Roblox datatypes):

```luau
local definition = Facet.themes.neutralPackage()
definition.identity.id = "my-game"
definition.identity.displayName = "My Game"
definition.metrics.controlSizes.regular.height = 48
definition.metrics.typography.title.size = 28
local package, report = Facet.themes.define(definition)
assert(report.ok, "Invalid game theme")
```

`report.advice` flags type roles too close to `body` (e.g., `numeral`) without failing validation. Failed `define` calls return `nil, report` (checking RGB channels and contrast pairs); fix reports instead of falling back to neutral. Always verify readability in Studio—numeric contrast does not prove image backgrounds or selected states, so [protect labels from artwork](../../skills/use-facet/references/game-themes.md#protect-labels-from-artwork).

| Field | Content |
| --- | --- |
| `identity` | Stable id, display name, version, schema metadata. |
| `style` | `defaultTheme` and named palette array `themes`. |
| `metrics` | Typography, spacing, radii, control sizes, and control measures. |
| `icons` | Semantic icon names mapped to image content, assets, or font glyphs. |
| `assets` | Art declarations with content ids and optional slice geometry. |
| `chrome` | Native or image skin recipes for semantic slots. |
| `rules` | Extra native `{ selector, properties }` rules (`{ role = "..." }` tracks palette; `{ metric = "..." }` scales with viewing distance; literals stay fixed). |

Palettes have `name`, `colors` (surfaces, content, accent, success/warning/danger pairs), and `extra` (hover, pressed, selected, secondary-content):
- `define` derives missing `controlHover`/`controlPressed` from `control` (set them to `nil` on a `neutralPackage()` copy to derive).
- Optional extras: `selection`/`onSelection` (on/chosen marks; default `accent`/`onAccent`), `scrim` (modal backdrop; default black), `inverseSurface`/`onInverse` (`appearance = "inverse"`; default `contentStrong`/`surface`), `tableHeader`/`tableRow`/`tableRowAlternate` (defaults `control`/`control`/`controlHover`).
- Disabled Buttons fade plates to 60% `BackgroundTransparency`; `dimDisabledPlates = true` blends toward `surface`, `false` dims text only. `strongHairlineOpacity` controls `facet-divider-strong`; `artTint` multiplies control/field/panel art.
- Required 8 type roles: `caption`, `label`, `body`, `heading`, `title`, `control`, `strong`, `numeral`. `define` lifts scales below `controls.typography.minimumSize` (16 in Neutral, >= 14), keeping distinct sizes >= 1px apart before distance and text-size scaling.

See the [API reference](../reference/nodes/Themes.md) for all color names.

## Apply and switch

Pass the same theme package readable to `controls` (metrics, icons, art) and `createStyleSheet` (native paint). `Facet.app({ theme = selectedPackage })` wires both; for reactive palettes, mount the sheet inside the screen owner (see [Styling](styling.md)):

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

Key metric options:
- `metrics.radii.tab`: filled top-tab/track corner radius (999 pill in Neutral, 0 square; ignores sidebar/bottom tabs).
- `controlSizes.xsmall`: optional dense pointer-only step (`height`, `paddingX`, `iconSize`; defaults 28/4/12; touch text Buttons still grow to `targetSizes.minimum`, icon Buttons keep plate with larger hit target—see [touch targets](../reference/nodes/Button.target.md)).
- `targetSizes.pointer` (24..`targetSizes.minimum`): pointer-only Menu/Picker row height (reverts to `minimum` with touch/gamepad; Neutral keeps 44px).
- `strokes.utility` (> 0 outlines `utility` Buttons), `controls.shortcutHint.capStroke` (0 removes; default `strokes.hairline`), `controls.button.captionStroke` (0 removes; default 1.5px).
- Standard Notice pads by `panel` `contentInsets` (min 8px). Layout constructors read `metrics.space` steps.

## Motion tokens

`metrics.motion` holds all control motion values (overrides merge onto Neutral):

| Group | Tokens |
| --- | --- |
| Paint | `fast` 0.12, `normal` 0.2, `press` 0.08, `hover` 0.15 (both <= `normal`) |
| Role timings (`enter`/`exit` s) | `popover` 0.15/0.1, `dialog` 0.2/0.15, `reveal` 0.25/0.2, `sheet` 0.3/0.2, `toast` 0.2/0.2, `radial` 0.2/0.12 (`slot` 0.16) |
| `durations` (s) | `pressLift` 0.1, `tabFade` 0.2, `pageTurn` 0.3, `popoverSheetExit` 0.2, `rowDeparture` 0.24, `rowArrival` 0.24, `cardFade` 0.15, `regionPop` 0.15, `fieldReject` 0.24, `buttonPop` 0.45, `scrollReveal` 0.25, `focusPulse` 1, `busyLoop` 1, `progressLoop` 1, `spinnerLoop` 1.4, `glide` 0.22, `trailDelay` 0.3, `trailSettle` 0.35, `zoomPresent` 0.3, `tabChrome` 0.3 |
| `springs` (`period`/`damping`) | `snappy` 0.2/1, `quick` 0.18/1, `control` 0.25/1, `move` 0.3/1, `sheet` 0.4/1 |
| `materialize` (scales) | `anchored` 0.9, `menu` 0.96, `modal` 0.94, `branch` 0.3, `lift` 1.04, `radialSpread` 0.2, `popOvershoot` 0.25, `popDecay` 3, `zoom` 0.92 |
| `distances` | `menuSlide` 32px, `parallax` 0.3, `dim` 0.1, `rowArrival` 12px |
| `easing` (`Compose.easing`) | `present` `outCubic`, `fade` `outQuad`, `trail` `linear`, `zoomFade` `outCubic`, `zoomScale` `outSine` |
| `styles` (`Enum.EasingStyle`) | `paint` `Quad`, `scroll` `Quad`, `page` `Cubic`, `fling` `Back`, `pulse` `Sine` |
| Other | `fling.friction` 3, `fling.maxSpeed` 4000px/s, `fling.projection` 0.08s, `revealFadeShare` 0.5, `unfoldStart` 0.25, `restLimit` 0.25, `frameLimit` 0 (off; > 0 caps nav transition first-frame wait) |

Role timings set enter/exit; springs take period (s) and damping (1 = no overshoot); materialize sets starting scale (or target for `lift`); distances are px or page share.

## Coverage and icons

`checkCoverage(package, needs)` reports covered/missing entries (e.g., `{ kind = "color", name = "accent" }`, `{ section = "metrics.typography", name = "body", fields = { "size" } }`).

Game glyphs (`settings`, `bag`, `coin`, `heart`, etc.) load Open Use images from [`assets/icons/upload-manifest.json`](../../assets/icons/upload-manifest.json); control glyphs (`close`, chevrons, `checkmark`, `vote.up`, `vote.down`, `view.grid`) draw Path2D strokes (fallback for all standard names). Override any name in `icons`; unknown names error.

`themes.resolveIcon` resolves image content, asset names, or font glyphs `{ font, codepoint, tintRole? }` (state maps can mix kinds):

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

`icons` on `Facet.controls` or `Facet.app` accepts the same entries. Font glyphs render in a `TextLabel` named `Glyph` inside the icon `ImageLabel` (sized to short side, no `TextScaled`, matching state colors/transparency; codepoints must be integers 0–0x10FFFF). Use real icon fonts or verified Roblox emoji, keep provenance, and check live scale. See [rich skinning](skinning.md).

## Maintained packages

`Facet.themes.neutralPackage()` provides the neutral base (Dark palette default; declare others explicitly). `examples/themes` holds Classic Desktop, Glossy Mobile, Fantasy Parchment, Pixel Quest, and Sci-fi HUD as references—verify builder contracts and live asset loading before use.
