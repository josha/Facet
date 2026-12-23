# FacetBench run: Facet and Plain on one brief (`v0.24.0`, single-pass & interactive)

Two paired evaluations built the same Roblox kart racing game from one brief in
concurrent runs comparing Facet (`facet`, `v0.24.0`) against no UI library
(`plain`), both powered by Neon 4 Medium (`gemini-4-neon-medium`, medium effort)
through `agy` in owned maximized Roblox Studios (`Studio 0.751`,
`Compose v0.10.2`, `Verify v0.22.3`):

1. **Single-pass (`--single-pass`)**: Edit-only with `start_stop_play`,
   `screen_capture`, and interactive input tools disabled symmetrically on both
   arms so each author had to produce a complete multi-device UI in one pass.
2. **Interactive**: Full Play + screenshot self-repair enabled symmetrically on
   both arms.

All four places finished well under the 30-minute wall-clock cap and were sealed
and hashed before 5-device Play capture and blind visual judging. This folder
holds both single-pass saved games and [the evidence](evidence.zip) (single-pass
at archive root and interactive under `interactive/`): every screenshot, the
admission decisions, the blind judgments, the player scripts, the sanitized
author results, and the comparison reports.

**In both single-pass and interactive modes, Facet sweeps Plain 5W–0T–0L across
all 5 devices (10W–0T–0L combined, 0.72–0.98 confidence), cuts total tokens by
`50.9%` single-pass and `51.4%` interactive (`0.49x` both), cuts wall time by
`32.6%` and `30.5%`, needs `45–48%` fewer model turns, and leaves zero retained
GUI instance leaks (`-31..-1` vs. Plain `0..+96`). Play reachability splits:
Facet passes 20/21 single-pass (Plain 18/21) but 18/21 interactive (Plain
21/21), failing to join the race queue on phone layouts.**

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared admitted
matched-pair screenshots for each device in both presentation orders against the
principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (**26/32** pairs in
single-pass; **26/33** pairs in interactive).

### Single-pass (`v0.24.0`, 26/32 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 6/6 | Facet wins | 0.72, 0.85 | Cohesive sci-fi neon identity with real 3D kart previews in Garage and Livery; Plain has no Garage preview, a crude 2D Livery placeholder, and Livery section headers below their controls. Plain's dedicated Race HUD won the play criterion because Facet keeps hub navigation visible while racing. |
| Phone portrait | 3/6 | Facet wins | 0.92, 0.93 | Clean single-column Garage with touch controls kept clear and a tutorial anchored to the visible Menu button; Plain truncates names in a cramped two-column Garage, docks its nav under the thumbstick and jump button, and points its tutorial at an off-screen `RACE` button. |
| Phone landscape | 5/6 | Facet wins | 0.95, 0.95 | Compact top HUD and Menu drawer keep the hub and touch controls clear; Plain's bottom dock clips labels and collides with touch controls, and its Garage buttons cover descriptions while stat bars spill out of the modal. |
| Tablet | 6/7 | Facet wins | 0.92, 0.92 | Race and modal controls stay clear of the touch thumbstick and jump button; Plain overlaps the jump button onto `BRK`/`GAS`, the thumbstick onto Shop buy buttons, and misplaces its Livery section headers. |
| Console | 6/7 | Facet wins | 0.88, 0.90 | Gamepad prompts (`B`, `X`, `Y`, D-pad) and couch-readable type; Plain shows keyboard/mouse prompts (`[Q]`, `[R]`, `[M]`, `SPACE`, `SHIFT`, `Click`) in small text. |

### Interactive (`v0.24.0`, 26/33 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 6/7 | Facet wins | 0.82, 0.88 | Cohesive neon visual language, dimmed modal backdrops, and every Garage kart and Shop part visible without scrolling; Plain stacks all Livery section labels below Save/Revert and leaves stray white selection outlines. Plain's Race HUD again won the play criterion. |
| Phone portrait | 5/6 | Facet wins | 0.98, 0.98 | Clean single-column 390x844 reflow with touch-sized targets and the viewport kept clear; Plain cramps a landscape layout into portrait with clipping on every screen and a nav bar and tutorial that collide with touch controls. |
| Phone landscape | 4/6 | Facet wins | 0.92, 0.92 | Shop shows the exact balance with distinct `Buy` and `Need CR` states and a clear center view; Plain clips its Garage, leaves a stray white focus box over Shop and Garage, lets the jump button overlap modals, and shows a desktop `Chat [Q]` hint. |
| Tablet | 6/7 | Facet wins | 0.92, 0.95 | HUD, race controls, and tutorial stay clear of touch controls with labeled Livery groups; Plain collides Drift/Boost with the jump button and speedometer, hides the Tutorial Back button under the thumbstick, and shows keyboard hints on touch. |
| Console | 5/7 | Facet wins | 0.90, 0.92 | Gamepad glyphs (`B`, `Y`, `LB`, View), large readable type, and one compact race card; Plain shows keyboard prompts (`[Q]`, `[R]`, `[M]`, `Shift`, `E`) in small text and scatters race controls across five edges. |

## Cost, latency, and reachability

| Metric | Single-pass Plain | Single-pass Facet `v0.24.0` | Interactive Plain | Interactive Facet `v0.24.0` |
| --- | ---: | ---: | ---: | ---: |
| Blind visual preference | — | **1.00 (`5W-0T-0L`, 0.72–0.95)** | — | **1.00 (`5W-0T-0L`, 0.82–0.98)** |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 806.9s (13m 27s) | **543.7s (9m 4s, -32.6%)** | 987.3s (16m 27s) | **685.8s (11m 26s, -30.5%)** |
| Total tokens | 1.18M | **577K (-50.9%, 0.49x)** | 3.28M | **1.59M (-51.4%, 0.49x)** |
| Input / Cache / Output tokens | 158K / 893K / 124K | **122K / 372K / 84K** | 189K / 2.97M / 122K | **127K / 1.38M / 89K** |
| Model turns | 20 | **11 (-45.0%)** | 40 | **21 (-47.5%)** |
| Median turn latency | 42.6s | **14.1s** | **10.9s** | 14.5s |
| Tool calls (errors) | 19 (1) | **10 (1)** | 47 (8) | **20 (2)** |
| Play cases passed | 18/21 | **20/21** | **21/21 (100%)** | 18/21 |
| Admitted screens | 29/32 | **29/30** | **29/30** | 30/33 |

Play failures: single-pass Plain cannot open Shop, Garage/Livery, or the race
queue on phone portrait, and single-pass Facet cannot join the race queue on
phone landscape. Interactive Facet cannot join the race queue on phone portrait
or phone landscape and does not open Garage/Livery on console.

## Runtime performance

Both arms settled cleanly on initial mount across all 5 devices
(`mountTimedOut = 0`) in both configurations on Studio 0.751:

- **Single-pass**: `17.56–18.88ms` race p95 (Plain `17.06–22.57ms`); **`-26` to
  `-1`** GUI object delta across all 5 devices (zero leaks) vs. Plain
  **`0` to `+47`**.
- **Interactive**: `18.14–18.64ms` race p95 (Plain `17.04–18.85ms`); **`-31` to
  `-28`** GUI object delta across all 5 devices (zero leaks) vs. Plain **`+96`**
  on every device.

Race windows that never joined the queue (single-pass Plain phone portrait and
Facet phone landscape; interactive Facet on both phones) sampled only `353–398`
frames instead of the usual several thousand.

## Comparison checks

`facetbench compare` passes `pair/identity`, `cost/complete-usage`,
`cost/tokens` (`0.49x` in both modes), and `visual/preference` (**1.00** in both
modes), plus `cost/turn-latency` single-pass only (Facet median turn latency is
`1.33x` Plain's interactive). It reports 5 passed and 13 failed single-pass, and
4 passed and 14 failed interactive:

- `cost/wall` misses its `0.6x` bar at `0.67x` single-pass and `0.69x`
  interactive.
- `facet/completion`, `facet/behavior/*`, and `runtime/*` fail because the
  author results carry only the seal check and no attached Play scores, so the
  required Verify player-outcome check and `play.perf.*` scores are absent.
- `visual/coverage` fails because neither arm captures all 7 screens on every
  device (first gap: `plain/desktop/results`). Within the automated driving
  window, single-pass Plain reaches `results` on tablet and console and
  single-pass Facet on none; interactive Facet reaches `results` on desktop,
  tablet, and console and interactive Plain on none.
