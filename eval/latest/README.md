# FacetBench run: Facet and Plain on one brief (`v0.27.0`, single-pass & interactive)

Two paired evaluations built the same Roblox kart racing game from one brief in
concurrent runs comparing Facet (`facet`, `v0.27.0`) against no UI library
(`plain`), both powered by Neon 4 Medium (`gemini-4-neon-medium`, medium effort)
through `agy` in owned maximized Roblox Studios (`Studio 0.751`,
`Compose v0.15.2`, `Verify v0.35.0`):

1. **Single-pass (`--single-pass`)**: Edit-only with `start_stop_play`,
   `screen_capture`, and interactive input tools disabled symmetrically on both
   arms so each author had to produce a complete multi-device UI in one pass.
2. **Interactive**: Full Play + screenshot self-repair enabled symmetrically on
   both arms.

All four places finished well under the 30-minute wall-clock cap and were sealed
and hashed before 5-device Play capture and blind visual judging. This folder
holds both interactive saved games and [the evidence](evidence.zip) (single-pass
at archive root and interactive under `interactive/`): every screenshot, the
admission decisions, the blind judgments, the player scripts, the sanitized
author results, and the comparison reports.

**In interactive mode, Facet sweeps Plain 5W–0T–0L across all 5 devices
(0.92–0.96 confidence in both orders), passes 21/21 (100%) Play cases vs. Plain
13/21, cuts total tokens by `29.2%` (`0.71x`) and wall time by `17.6%`, needs
`33.3%` fewer model turns with zero tool errors (vs. Plain 7), and leaves zero
retained GUI instance leaks (`-26..-25` vs. Plain `0..+78`). In single-pass
mode, Facet builds a working 5-device game in `487.2s` (`-35.5%` wall time,
`0.64x`), `603K` tokens (`-62.1%`, `0.38x`), 10 turns, and 0 tool errors
(`19/21` Play cases, `28/30` admitted captures, zero leaks), while Plain fails
to mount its UI across all 5 devices (`0` GUI instances, `1/21` Play cases,
`5–0` forfeit to Facet).**

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared admitted
matched-pair screenshots for each device in both presentation orders against the
principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (**23/30** pairs in
interactive; **0/30** matched pairs in single-pass because Plain failed to mount
UI on all 5 devices, resulting in a 5–0 forfeit).

### Interactive (`v0.27.0`, 23/30 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | ---: | --- |
| Desktop | 6/6 | Facet wins | 0.93, 0.93 | Live 3D kart previews and clear swatch selection in Garage and Livery, Roblox top-bar clearance, and dimmed modal backdrops; Plain omits kart previews and active color indicators, overlaps the top-left bar, and leaves a 10-button dock competing behind open panels. |
| Phone portrait | 4/6 | Facet wins | 0.96, 0.95 | Clean 390x844 reflow with zero clipping and full touch-control clearance; Plain clips top HUD text, tabs, sort controls, and livery status, overflows Shop and Race buttons off-screen, and overlaps the thumbstick and jump button with its bottom bar and Save button. |
| Phone landscape | 5/6 | Facet wins | 0.96, 0.95 | All HUD pills and driving controls stay clear of touch controls, with 3D kart previews in Garage and Livery; Plain buries steering, gas, dock tabs, and modal buttons under touch controls, overflows Shop off-screen, and leaves stray focus outlines. |
| Tablet | 6/6 | Facet wins | 0.95, 0.96 | Cohesive sci-fi hierarchy with live 3D kart previews, stat bars, and full clearance around the top bar and touch controls; Plain overlaps Drift, steering, and modal controls with touch controls and places its modal Close button over Roblox CoreGUI. |
| Console | 2/6 | Facet wins | 0.95, 0.92 | Crisp console-readable type, gamepad `Y` hints, fewer focus hops, and working navigation across all 6 screens; Plain mixes keyboard (`CHAT (Q)`) and touch (`Tap ?`) hints, renders a broken close-button glyph, and fails to activate Shop, Garage, Livery, or Race via gamepad. |

### Single-pass (`v0.27.0`, 0/30 matched pairs — 5–0 forfeit)

Facet mounted cleanly across all 5 devices (`mountTimedOut = 0`), producing
`28/30` admitted UI captures (`19/21` Play cases passed; only `phone-landscape`
and `console` race queue failed to join under generic locators). Plain hit the
20-second mount settle limit with `0` GUI instances on every device (`0/30`
admitted captures, `1/21` Play cases), forfeiting all 5 device comparisons to
Facet.

## Cost, latency, and reachability

| Metric | Single-pass Plain | Single-pass Facet `v0.27.0` | Interactive Plain | Interactive Facet `v0.27.0` |
| --- | ---: | ---: | ---: | ---: |
| Blind visual preference | — | **5–0 forfeit (Plain 0 UI)** | — | **1.00 (`5W-0T-0L`, 0.92–0.96)** |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 755.9s (12m 36s) | **487.2s (8m 7s, -35.5%)** | 738.6s (12m 19s) | **608.9s (10m 9s, -17.6%)** |
| Total tokens | 1.59M | **603K (-62.1%, 0.38x)** | 2.64M | **1.87M (-29.2%, 0.71x)** |
| Input / Cache / Output tokens | 170K / 1.29M / 129K | **106K / 410K / 86K** | 187K / 2.33M / 117K | **133K / 1.64M / 93K** |
| Model turns | 23 | **10 (-56.5%)** | 33 | **22 (-33.3%)** |
| Median turn latency | **27.2s** | 52.9s | **7.0s** | 12.6s |
| Tool calls (errors) | 23 (3) | **9 (0)** | 35 (7) | **21 (0)** |
| Play cases passed | 1/21 | **19/21** | 13/21 | **21/21 (100%)** |
| Admitted screens | 0/30 | **28/30** | 23/30 | **30/30 (100%)** |

Play failures: single-pass Plain fails to mount any UI on all 5 devices;
single-pass Facet passes 19/21, missing race queue entry on phone landscape and
console. Interactive Facet passes **21/21 (100%)** across all 5 devices, whereas
interactive Plain fails 8/21 (off-screen Shop/Race on phones, CoreGUI Close
collision on tablet, and non-activating gamepad controls on console).

## Runtime performance

Facet settled cleanly on initial mount across all 5 devices (`mountTimedOut = 0`)
in both configurations on Studio 0.751:

- **Single-pass**: Facet `18.47–19.18ms` race p95 and **`-26` to `-21`** GUI
  object delta across the 4 returning devices (zero leaks); Plain failed to
  mount UI (`mountTimedOut = 1`, `0` GUI objects on all 5 devices).
- **Interactive**: Facet **`18.56–18.65ms`** race p95 (vs. Plain
  `18.09–20.54ms`) and **`-26` to `-25`** GUI object delta across all 5 devices
  (zero leaks, desktop `guiReturnRatio = 0.93`) vs. Plain **`0` to `+78`** GUI
  object leaks (`+78` on desktop and tablet, `+68` phone landscape, `+42` phone
  portrait).

## Comparison checks

`facetbench compare` passes `pair/identity`, `cost/complete-usage`, and
`cost/tokens` (`0.38x`) single-pass (3 passed, 15 failed), and `pair/identity`,
`cost/complete-usage`, and `visual/preference` (**1.00**, `5W-0T-0L`)
interactive (3 passed, 15 failed):

- `cost/wall` is `0.64x` single-pass and `0.82x` interactive vs. the `0.60x`
  bar, and `cost/tokens` is `0.71x` interactive vs. the `0.50x` bar.
- `facet/completion`, `facet/behavior/*`, and `runtime/*` fail because the
  author results carry only the seal check and no attached Play scores in
  `result.json`, so the required Verify player-outcome check and `play.perf.*`
  scores are absent.
- `visual/coverage` fails because neither arm reached `results` within the
  140-second automated driving window (and single-pass Plain mounted no UI,
  making single-pass `visual/preference` a 5–0 forfeit rather than a judged
  win).
