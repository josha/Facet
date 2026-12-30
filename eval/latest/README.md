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
(0.92–0.96 confidence in both orders), passes 20/21 Play cases vs. Plain 13/21,
cuts total tokens by `39.8%` (`0.60x`, `1.52M` vs. `2.52M`) and wall time by
`13.6%` (`633.5s` vs. `733.2s`), uses `45.7%` fewer model turns (`19` vs. `35`,
`1` vs. `7` tool errors), reaches `30/30` (100%) admitted screens vs. Plain
`21/30`, and leaves zero retained GUI instance leaks (`-28..-27` vs. Plain
`+29..+50`). In single-pass mode, Facet builds a 5-device game in `451.1s`
(`-32.2%`, `0.68x`), `500K` tokens (`-49.8%`, `0.50x`), `10` turns, and `20/21`
Play cases (`29/30` admitted screens, `-26..-25` GUI delta), while Plain fails
to mount UI on 4 of 5 devices (`2/21` Play cases, `2/30` admitted screens on
phone portrait only).**

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared dump-verified
matched-pair screenshots for each device in both presentation orders against the
principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (**21/30** pairs in
interactive; **2/30** matched pairs on phone portrait only in single-pass).

### Interactive (`v0.27.0`, 21/30 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | ---: | --- |
| Desktop | 6/6 | Facet wins | 0.96, 0.95 | Live 3D kart previews and clear color swatches in Garage and Livery; Plain relies on text-only lists, leaves the hub top bar covering the race lap/position HUD, and misaligns Livery headers at the bottom of the panel. |
| Phone portrait | 3/6 | Facet wins | 0.96, 0.95 | Clean 390x844 reflow with compact icon nav and full touch-control clearance; Plain clips `SORT: A-Z`, `CORES 65`, and kart titles, places `RACE` under the touch jump button, and shows desktop `CHAT [Q]` hints. |
| Phone landscape | 4/6 | Facet wins | 0.95, 0.95 | Keeps touch controls and center view clear across all screens; Plain places its bottom bar under the thumbstick/jump button, overlaps `CHAT [Q]` over `LIVERY/QUESTS`, and severely clips Garage and Livery modals. |
| Tablet | 6/6 | Facet wins | 0.96, 0.96 | Live 3D kart previews, clear touch-control clearance, and cohesive race HUD; Plain overlaps the race `LAP` readout under the hub bar, puts `DRIFT` over the jump button, omits kart visuals, and leaks raw `twin_stripe` text. |
| Console | 2/6 | Facet wins | 0.93, 0.92 | Corner-grouped HUD, Garage-anchored tutorial popover, console-readable type, and gamepad `Y` hints; Plain shows `CHAT [Q]` and `"click"`, fails gamepad activation on 4 screens, and leaves focus on `RACE` during tutorial. |

### Single-pass (`v0.27.0`, 2/30 matched pairs — Plain failed to mount 4 of 5 devices)

Facet mounted cleanly across all 5 devices (`mountTimedOut = 0`), passing
`20/21` Play cases with `29/30` admitted captures (`console/livery` missed
navigation). Plain timed out with `0` GUI objects on desktop, phone landscape,
tablet, and console (`mountTimedOut = 1`), passing `2/21` Play cases (`2/30`
admitted on phone portrait, where its shop probe also failed JSON export). On
those 2 matched phone-portrait screens, Facet won `identity`, `facts`, `play`,
and `adaptation`, while Plain edged overall (`0.65`, `0.65`) because Facet's
unverified single-pass code triggered one `UI.Sheet` runtime banner across the
top bar.

## Cost, latency, and reachability

| Metric | Single-pass Plain | Single-pass Facet `v0.27.0` | Interactive Plain | Interactive Facet `v0.27.0` |
| --- | ---: | ---: | ---: | ---: |
| Blind visual preference | 0.65 (1/5 devices only) | **4/5 devices unmounted by Plain** | — | **1.00 (`5W-0T-0L`, 0.92–0.96)** |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 665.2s (11m 5s) | **451.1s (7m 31s, -32.2%)** | 733.2s (12m 13s) | **633.5s (10m 34s, -13.6%)** |
| Total tokens | 997K | **500K (-49.8%, 0.50x)** | 2.52M | **1.52M (-39.8%, 0.60x)** |
| Input / Cache / Output tokens | 146K / 736K / 115K | **103K / 317K / 80K** | 161K / 2.25M / 109K | **130K / 1.29M / 93K** |
| Model turns | 15 | **10 (-33.3%)** | 35 | **19 (-45.7%)** |
| Median turn latency | 50.9s | **27.1s (-46.8%)** | **10.2s** | 10.8s |
| Tool calls (errors) | 14 (0) | **9 (1)** | 38 (7) | **18 (1)** |
| Play cases passed | 2/21 | **20/21** | 13/21 | **20/21** |
| Admitted screens | 2/30 | **29/30** | 21/30 | **30/30 (100%)** |

Play failures: single-pass Plain fails to mount UI on 4/5 devices and fails
shop/garage/race on phone portrait; single-pass and interactive Facet each pass
20/21, missing only `console/visual/garage_livery` navigation. Interactive Plain
fails 8/21 (missing Shop/Race on phones and non-activating gamepad controls on
console).

## Runtime performance

Facet settled cleanly on initial mount across all 5 devices (`mountTimedOut = 0`)
in both configurations on Studio 0.751:

- **Single-pass**: Facet `17.91–18.72ms` race p95 and **`-26` to `-25`** GUI
  object delta across all 5 devices (zero leaks); Plain timed out mounting UI on
  4 of 5 devices and leaked **`+40`** GUI objects on phone portrait.
- **Interactive**: Facet **`17.69–18.77ms`** race p95 (vs. Plain
  `17.34–19.39ms`) and **`-28` to `-27`** GUI object delta across all 5 devices
  (zero leaks) vs. Plain **`+29` to `+50`** GUI object leaks across all 5
  devices (`+50` phone portrait, `+32` phone landscape, `+29` desktop, tablet,
  and console).

## Comparison checks

`facetbench compare` passes `pair/identity`, `cost/complete-usage`, and
`cost/turn-latency` (`0.53x`) single-pass (3 passed, 15 failed), and
`pair/identity`, `cost/complete-usage`, and `visual/preference` (**1.00**,
`5W-0T-0L`) interactive (3 passed, 15 failed):

- `cost/tokens` is `0.5015x` single-pass and `0.6021x` interactive vs. the
  `0.50x` bar; `cost/wall` is `0.68x` single-pass and `0.86x` interactive vs.
  the `0.60x` bar.
- `facet/completion`, `facet/behavior/*`, and `runtime/*` fail because author
  `result.json` carries only the seal check without attached Play Verify case
  records or `play.perf.*` prefixed keys.
- `visual/coverage` fails because neither arm reached `results` within the
  140-second automated driving window (and single-pass Plain failed to mount 4
  of 5 devices).
