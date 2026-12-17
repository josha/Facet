# FacetBench run: Facet and Plain on one brief (single-pass)

Two authors built the same Roblox kart racing game from one brief in a
concurrent **single-pass** (`--single-pass`, Edit-only, no Play/screenshot
self-repair loop) run: one with Facet (`facet`), one with no UI library
(`plain`). Both ran Neon 4 Medium (`gemini-4-neon-medium`, medium effort)
through `agy` in owned maximized Roblox Studios (`Studio 0.751`, `Compose
v0.8.10`, `Verify v0.18.1`), with `start_stop_play`, `screen_capture`, and
interactive input tools disabled symmetrically on both arms so each author had
to produce a complete multi-device UI in one pass.

Both authors finished well under the 30-minute wall-clock cap (`facet` in
**9m 21s**, `plain` in **12m 48s**), and each place was sealed and hashed before
evaluation. This folder holds both saved games and [the evidence](evidence.zip):
every screenshot, the admission decisions, the blind judgments, the player
scripts, the sanitized author results, the concurrent run timestamps, the
comparison report, and the unreached states.

**In single-pass zero-shot mode, Facet sweeps Plain across quality, cost,
latency, reachability, and memory retention — winning every device unanimously
in the blind Neon 4 Medium visual evaluation (1.00 preference, 5W-0T-0L,
0.90–0.98 confidence) while using 22.8% fewer total tokens (`748K` vs. `969K`,
`0.77x`; output tokens `-28.0%`), finishing 208s faster (`560.5s` vs. `768.1s`,
`0.73x`), and taking 33% fewer turns (`12` vs. `18`) and 39% fewer tool calls
(`11` vs. `18`).** Facet reached all **30/30** captured device states (**21/21**
Play cases) with zero console errors across all five viewports, while Plain
reached **26/30** (**18/21** Play cases, blocked by gamepad activation failures
on Console). Compared to the previous interactive Facet `v24` baseline (`2.70M`
tokens, `799.0s`, `39` turns), single-pass Facet cuts total tokens by **72.3%**
and wall time by **29.9%** while achieving even higher blind visual confidence
(`0.90–0.98` vs. `0.72–0.96`).

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared the two games'
admitted matched-pair screenshots for each device in both presentation orders,
against the principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (26 of 30 pairs: 6/6 on
Desktop, Phone Portrait, Phone Landscape, and Tablet; 2/6 on Console).

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 6/6 | Facet wins | 0.90, 0.90 | Facet renders live 3D kart previews in Garage and Livery, keeps the Hub uncluttered with a compact top-right navigation bar, inset top-left economy pill, and anchored tutorial callout, and uses 1920x1080 space well with split-pane Garage/Livery layouts, a 4-column Shop grid, and keyboard hints. Plain packs 12 uniform buttons across top and bottom bars, uses text-only Garage lists and a flat `STRIPES` box in Livery, and misaligns its tutorial highlight. |
| Phone portrait | 6/6 | Facet wins | 0.97, 0.98 | Facet adapts cleanly to 389x843 portrait with zero clipping or overlaps, keeps Hub and Race controls completely clear of the Roblox virtual thumbstick and jump button, shows 3D kart previews and 2-column color swatches, and hides desktop keybind hints on touch. Plain clips Garage/Shop prices and sort controls, overlaps Shop tags and Race HUD, puts its bottom bar and speedometer under touch controls, and leaks `[M]`/`[Q]`/`[R]` keybinds on phone. |
| Phone landscape | 6/6 | Facet wins | 0.95, 0.95 | Facet keeps all HUD, touch driving pedals, and modal chrome clear of native touch controls with two-column layouts, 3D kart previews, and an accurately anchored tutorial pointer. Plain overlaps the thumbstick and jump button across Hub, Race, and modals, clips its bottom dock, stacks single-column modals, and shows desktop keybinds on touch. |
| Tablet | 6/6 | Facet wins | 0.92, 0.92 | Facet keeps race and hub controls clear of tablet touch zones, shows 3D kart previews with a cohesive neon glow identity and 3-column Shop grid, and hides desktop keybinds. Plain overlaps the jump button onto `BOOST`/`GAS` and thumbstick onto the tutorial, crowds 12 buttons across the bottom, omits Garage previews, and shows `[M]`/`[Q]`/`[R]` hints. |
| Console | 2/6 | Facet wins | 0.92, 0.92 | Facet activates ten-foot scaling on 1920x1080 Console with large readable typography, crisp focus rings, Xbox `B`/`Y` button prompts (and zero leaked keyboard keycaps), values-first top-left status, and an accurately anchored tutorial callout (reaching all 6/6 Console states). Plain uses tiny desktop text, touch-only copy (`Tap Garage`), a misaligned tutorial highlight, and broken gamepad activation across Console modals (blocking 4/6 Console states). |

## Reachability

The 5-device Play harness exercised both sealed submissions through real input
on every viewport (`desktop`, `phone-portrait`, `phone-landscape`, `tablet`,
`console`).

- **Facet**: **30/30** states reached and admitted (**21/21** Play cases
  passed). All 6 captured states (`tutorial`, `hub`, `shop`, `garage`,
  `livery`, `race`) worked on all 5 devices, including full gamepad navigation
  on Console. (The initial cold-boot Desktop Play start hit a replication race
  before `PlayerScripts.UIHelpers` settled; a clean Desktop re-run passed 5/5
  with `mountTimedOut = 0` and zero console errors.)
- **Plain**: **26/30** states reached and admitted (**18/21** Play cases
  passed). On `console`, gamepad activation failed on `Shop`, `Garage`,
  `Livery`, and `Race` (`the selected target did not activate`), leaving 4 of 6
  Console states unreachable. [`unreachable-states.txt`](evidence.zip) lists
  every excluded state.

## Cost

| | Plain (single-pass) | Facet (single-pass) | Prior interactive Facet `v24` |
| --- | ---: | ---: | ---: |
| Mode | Single-pass (`--single-pass`) | Single-pass (`--single-pass`) | Interactive (Play + screenshots) |
| Blind visual preference | — | **1.00 (`5W-0T-0L`, 0.90–0.98)** | 1.00 (`5W-0T-0L`, 0.72–0.96) |
| Completion status | Completed early | Completed early | Completed early |
| Wall time | 768.1s (12m 48s) | **560.5s (9m 21s, 0.73x Plain)** | 799.0s (13m 19s) |
| Total tokens | 969K | **748K (0.77x Plain)** | 2.70M |
| Input / Cache read / Output tokens | 134K / 723K / 113K | **118K / 550K / 81K** | 177K / 2.42M / 103K |
| Model turns | 18 | **12 (-33.3%)** | 39 |
| Tool calls (errors) | 18 (2) | **11 (1) (-38.9%)** | 40 (9) |
| Play cases passed | 18/21 | **21/21 (100%)** | 21/21 (100%) |
| Admitted screens | 26/30 | **30/30 (100%)** | 35/35 (100%) |

## Runtime performance

Facet settled cleanly on initial mount across **all 5 devices**
(`mountTimedOut = 0`, `2.39–2.85s` mount) on Studio 0.751:

- **Frame time**: `16.58–16.67ms` idle p50, `16.63–16.66ms` active race p50,
  `18.17–19.23ms` race p95 (locked 60 FPS across every viewport; Plain measured
  `16.62–16.68ms` race p50 and `17.35–22.10ms` race p95).
- **Memory retention**: Facet GUI memory return ratio stayed `1.010–1.035` and
  Lua heap return ratio stayed `0.808–1.026` across all 5 devices (all under
  the 5% retention budget). Plain retained up to `1.374` GUI memory and `1.360`
  Lua heap on Phone Portrait (`0.996–1.374` GUI; `1.031–1.360` heap).

## Comparison checks

`facetbench compare` passes 5 of 18 checks: `pair/identity`,
`facet/completion`, `cost/complete-usage`, `cost/turn-latency`, and
`visual/preference` (**1.00** vs. `>= 0.70` gate threshold).

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `cost/tokens` (`0.77x` vs. `<= 0.50x`) and `cost/wall` (`0.73x` vs.
  `<= 0.60x`) beat single-pass Plain decisively (`-22.8%` tokens, `-208s` wall)
  while remaining above the stretch thresholds.
- `runtime/*` checks fail because Plain exceeds the 5% memory retention limit
  on Phone Portrait, Phone Landscape, Tablet, and Desktop (Facet passes `< 1.05`
  on all 5 devices).
- `visual/coverage` fails because neither arm completed full-lap driving to
  `results` within the 140s automated driving window, and Plain missed 4 Console
  states.
