# FacetBench run: Facet and Plain on one brief (single-pass)

Two authors built the same Roblox kart racing game from one brief in a
concurrent **single-pass** (`--single-pass`, Edit-only, no Play/screenshot
self-repair loop) run: one with Facet (`facet`, `v0.22.20`), one with no UI
library (`plain`). Both ran Neon 4 Medium (`gemini-4-neon-medium`, medium
effort) through `agy` in owned maximized Roblox Studios (`Studio 0.751`,
`Compose v0.8.10`, `Verify v0.18.1`), with `start_stop_play`, `screen_capture`,
and interactive input tools disabled symmetrically on both arms so each author
had to produce a complete multi-device UI in one pass.

Both authors finished well under the 30-minute wall-clock cap (`facet` in
**8m 35s**, `plain` in **15m 23s**), and each place was sealed and hashed before
evaluation. This folder holds both saved games and [the evidence](evidence.zip):
every screenshot, the admission decisions, the blind judgments, the player
scripts, the sanitized author results, the concurrent run timestamps, the
comparison report, and the unreached states.

**In single-pass zero-shot mode, Facet sweeps Plain across quality, cost,
latency, and reachability — winning every device unanimously in the blind
Neon 4 Medium visual evaluation (1.00 preference, 5W-0T-0L, 0.80–0.95
confidence) while using 68.9% fewer total tokens (`529K` vs. `1.70M`, `0.31x`;
output tokens `-40.4%`), finishing 407s faster (`515.3s` vs. `922.6s`, `0.56x`),
and taking 58% fewer turns (`10` vs. `24`) and 61% fewer tool calls (`9` vs.
`23`, `0` errors vs. `1`).** Facet reached **29/30** captured device states
(**20/21** Play cases, with `mountTimedOut = 0` on all 5 devices), while Plain
reached **23/30** (**14/21** Play cases, missing Livery on all 5 devices and
Shop on both phone orientations). Compared to the prior `v0.22.18` single-pass
baseline (`748K` tokens, `560.5s`, `12` turns), `v0.22.20` cuts total tokens by
a further **29.3%** and wall time by **8.1%** with zero tool errors.

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared the two games'
admitted matched-pair screenshots for each device in both presentation orders,
against the principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (22 of 30 pairs: 5/6 on
Desktop, Tablet, and Console; 4/6 on Phone Portrait; 3/6 on Phone Landscape).

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 5/6 | Facet wins | 0.95, 0.92 | Facet renders a live 3D kart preview in Garage with integrated sub-navigation, keeps the Roblox top-left bar clear with `UI.Stat` economy readouts and a compact top-right nav bar (no reserved `Esc` badge on desktop modals), and uses clean Owned/Active/Viewing/Selected states. Plain crowds 10 uniform buttons across a bottom dock, omits Garage previews, misaligns its tutorial highlight, and clips shop prices under stray focus outlines. |
| Phone portrait | 4/6 | Facet wins | 0.92, 0.92 | Facet adapts cleanly to 389x843 portrait with reflowed grids, overflow menu, live 3D kart previews, anchored tutorial callout, and touch-safe clearance with no desktop key hints. Plain clips Garage search/sort/Try Kart and its bottom bar off the right edge, overlaps `BOARD (L)` onto race position, and collides touch jump controls with speedometer/tabs. |
| Phone landscape | 3/6 | Facet wins | 0.80, 0.90 | Facet protects touch play areas, the Roblox top bar, and the center camera view with a cohesive neon visual language and an accurately anchored tutorial callout. Plain places its bottom dock directly under the thumbstick and jump button, truncates HUD text, and misaligns its tutorial highlight box. |
| Tablet | 5/6 | Facet wins | 0.95, 0.95 | Facet keeps touch controls, modals, and race pedals clear of native touch zones, includes live 3D kart previews and distinct Owned/Active/Viewing states, and omits keyboard-only hints on touch. Plain overlaps the touch jump button onto Drift/Gas, lets the thumbstick cover its tutorial, omits Garage previews, and leaks `(L)/(Q)/(R)` keyboard hints on tablet. |
| Console | 5/6 | Facet wins | 0.90, 0.92 | Facet activates ten-foot TV typography, crisp focus rings, and accurate Xbox gamepad button glyphs (`B`, `LB`, `Y`) with zero leaked keyboard keycaps, keeps the top-left safe area clear, and shows a live 3D Garage preview and scannable `UI.Stat` Shop header. Plain uses tiny desktop text, keyboard hints `(L, Q, R)`, touch copy, misaligned tutorial highlight, and clipped Shop prices. |

## Reachability

The 5-device Play harness exercised both sealed submissions through real input
on every viewport (`desktop`, `phone-portrait`, `phone-landscape`, `tablet`,
`console`).

- **Facet**: **29/30** states reached and admitted (**20/21** Play cases
  passed; only `phone-landscape/race` missed joining queue within the short
  389px viewport scroll step). All 5 devices reached Tutorial, Hub, Shop,
  Garage, and Livery, and Desktop, Phone Portrait, Tablet, and Console reached
  active Race with `mountTimedOut = 0` on first boot.
- **Plain**: **23/30** states reached and admitted (**14/21** Play cases
  passed). Plain missed Livery on all 5 devices and Shop on Phone Portrait and
  Phone Landscape. [`unreachable-states.txt`](evidence.zip) lists every
  excluded state.

## Cost

| | Plain (single-pass) | Facet `v0.22.20` (single-pass) | Prior Facet `v0.22.18` (single-pass) | Prior interactive Facet `v24` |
| --- | ---: | ---: | ---: | ---: |
| Mode | Single-pass (`--single-pass`) | Single-pass (`--single-pass`) | Single-pass (`--single-pass`) | Interactive (Play + screenshots) |
| Blind visual preference | — | **1.00 (`5W-0T-0L`, 0.80–0.95)** | 1.00 (`5W-0T-0L`, 0.90–0.98) | 1.00 (`5W-0T-0L`, 0.72–0.96) |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 922.6s (15m 23s) | **515.3s (8m 35s, 0.56x Plain)** | 560.5s (9m 21s) | 799.0s (13m 19s) |
| Total tokens | 1.70M | **529K (0.31x Plain)** | 748K | 2.70M |
| Input / Cache read / Output tokens | 210K / 1.36M / 135K | **112K / 336K / 81K** | 118K / 550K / 81K | 177K / 2.42M / 103K |
| Model turns | 24 | **10 (-58.3%)** | 12 | 39 |
| Tool calls (errors) | 23 (1) | **9 (0) (-60.9%)** | 11 (1) | 40 (9) |
| Play cases passed | 14/21 | **20/21 (95.2%)** | 21/21 (100%) | 21/21 (100%) |
| Admitted screens | 23/30 | **29/30 (96.7%)** | 30/30 (100%) | 35/35 (100%) |

## Runtime performance

Facet settled cleanly on initial mount across **all 5 devices**
(`mountTimedOut = 0`, `2.38–2.73s` mount) on Studio 0.751:

- **Frame time**: `16.58–16.66ms` idle p50, `16.66–16.68ms` active race p50,
  `17.18–18.35ms` race p95 (locked 60 FPS across every viewport; Plain measured
  `16.57–16.66ms` race p50 and `17.17–20.26ms` race p95).
- **GUI instance teardown**: Facet returned `-25` to `-28` GUI object delta
  across all 5 devices (zero retained GUI instance leaks), whereas Plain leaked
  `+222` to `+306` GUI objects on every device.

## Comparison checks

`facetbench compare` passes 5 of 18 checks, including **`cost/tokens`**
(`0.31x` vs. `<= 0.50x`), **`cost/wall`** (`0.56x` vs. `<= 0.60x`),
**`visual/preference`** (**1.00** vs. `>= 0.70`), `pair/identity`, and
`cost/complete-usage`.

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `facet/completion` fails on the single `phone-landscape/visual/race_results`
  case.
- `cost/turn-latency` reports a higher per-turn median (`1.61x`) because Facet
  batches the full build into only `10` cohesive turns (finishing `407s` faster
  overall) while Plain splits work across `24` shorter turns.
- `visual/coverage` fails because neither arm completed full-lap driving to
  `results` within the 140s automated driving window and Plain missed Livery on
  all 5 devices plus Shop on phones.
