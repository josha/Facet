# FacetBench run: Facet and Plain on one brief

Two authors built the same Roblox kart racing game from one brief: one with
Facet (`facet`), one with no UI library (`plain`). Both were Neon 4 Medium
(`gemini-4-neon-medium`, medium effort) through `agy`, with Studio MCP as their
only tool, running in owned maximized Roblox Studios. The `facet` arm was
re-run from commit `582d403` (Studio 0.750, Compose `ef68ab7`, Verify
`8040552`) after fixing `UI.AdaptiveStack` fill-pane sharing and `UI.Grid`
measure re-entrancy, restructuring `skills/use-facet/SKILL.md` for lossless
progressive disclosure with a verified quick reference, and pairing against the
same frozen Neon 4 Medium `plain` baseline from the initial concurrent run
(`d04bfbb`). Both authors completed well under the 30-minute wall-clock cap
(`facet` in **11m 43s**, `plain` in **16m 9s**), and each place was sealed and
hashed before evaluation. This folder holds both saved games and
[the evidence](evidence.zip): every screenshot, the admission decisions, the
blind judgments, the player scripts, the sanitized author results, the run
timestamps, the comparison report, and the unreached states.

**Facet sweeps the visual, reachability, speed, and token-cost comparison
(0.80 visual preference across the five devices, up from 0.40 in v1 and 0.60 in
v3): Facet wins Phone Portrait, Phone Landscape, Tablet, and Console
unanimously in both presentation orders, while Plain wins Desktop.** Facet
reached all **35/35** device states (**21/21** Play cases, including driving
two full laps on Neon Apex Circuit and gamepad navigation on Console) while
Plain reached **28/35** (**17/21** Play cases, blocked by horizontal-scroll
clipping on Phone Portrait and a gamepad focus trap on Console). Facet beat
Plain on authoring wall time (**702.9s vs. 969.0s, 0.73x Plain — 27% faster**),
total tokens (**2.67M vs. 3.82M, 0.70x Plain — 30% fewer tokens**, down 66%
from v1's 7.96M), turns (**32 vs. 45**), tool calls (**36 vs. 54**), tool
errors (**4 vs. 7**), and authored code size (**185.8 KB vs. 250.1 KB**). The
comparison passes 5 of 18 checks, including `visual/preference`.

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared the two games'
admitted matched-pair screenshots for each device in both presentation orders,
against the principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (28 of 35 pairs: 7/7 on
Desktop, Phone Landscape, and Tablet; 5/7 on Phone Portrait; 2/7 on Console).

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 7/7 | Plain wins | 0.88, 0.85 | Plain uses landscape modals with restrained borders, keyboard shortcut hints, and a richer diegetic 3D hub showcase. Facet's two-column Garage/Livery and uniform two-column Shop are well-structured, though its narrower modal width clips right-edge Garage price badges and applies bright cyan glow edges to every nested card. |
| Phone portrait | 5/7 | Facet wins | 0.96, 0.95 | Facet adapts cleanly to 389x843 portrait touch with readable modals, wrapped filter chips, clear hierarchy, and unobstructed touch controls. Plain suffers severe overlapping and clipping across every screen and collides directly with the thumbstick and jump button. |
| Phone landscape | 7/7 | Facet wins | 0.90, 0.85 | Facet delivers a cohesive neon sci-fi visual language, custom display typography, anchored tutorial popover, and clean touch clearance at 843x389. Plain collides with the jump button and thumbstick across nearly every screen and clips bottom dock edges. |
| Tablet | 7/7 | Facet wins | 0.88, 0.85 | Facet keeps HUD, modals, and anchored tutorial callouts clear of the Roblox topbar and touch controls, with two-column Garage/Livery layouts and labeled colored swatches. Plain lets touch controls overlap Tutorial/Race/Shop buttons and stacks all Livery section headers detached below their controls. |
| Console | 2/7 | Facet wins | 0.82, 0.85 | Facet delivers ten-foot console readability, unified top-right action hierarchy led by one primary RACE emphasis button, an anchored Garage tutorial popover with pointer caret, and no leaked keyboard shortcuts (reaching all 7/7 Console states). Plain crowds nine competing dock buttons, leaks `CHAT (Q)` on console, and traps gamepad focus across 5/7 Console states. |

Compared to the v3 run (`91655a0`, 0.60 preference), fixing `UI.AdaptiveStack`
two-pane fill sharing and `UI.Grid` measure re-entrancy plus tightening the
lossless Quick Reference flipped both Tablet and Console from split ties to
unanimous Facet wins (`0.88/0.85` and `0.82/0.85`), raising overall blind
visual preference to **0.80** (`4W-0T-1L`) and passing `visual/preference`.

## Reachability

The submission-specific player scripts opened each state through real input on
each device (including driving two full laps on `Neon Apex Circuit` via real
`W`/`A`/`D` steering inputs on Facet to reach `Race Complete` and return to
Hub).

- **Facet**: **35/35** states reached and admitted (`21/21` Play cases passed).
  All 7 states (`tutorial`, `hub`, `shop`, `garage`, `livery`, `race`,
  `results`) worked on all 5 devices, including full gamepad navigation on
  Console.
- **Plain**: **28/35** states reached and admitted (`17/21` Play cases passed).
  On `phone-portrait`, `DockScroll` used `HorizontalAlignment.Center` inside a
  `ScrollingFrame`, pushing `GARAGE` into negative X coordinates where no
  scroll can reach it, and `QueueAndVotePanel`'s 4 mode buttons overflowed
  `389px` without wrapping, clipping `KNOCKOUT`. On `console`, dismissing the
  tutorial's `SKIP` button destroyed/hid the overlay without moving
  `GuiService.SelectedObject`, stranding gamepad focus permanently and making
  `shop`, `garage`, `livery`, `race`, and `results` unreachable.
  [`unreachable-states.txt`](evidence.zip) lists every excluded state.

## Cost

| | Plain (frozen) | Facet v1 (`d04bfbb`) | Facet v3 (`91655a0`) | Facet v7 (`582d403`) |
| --- | ---: | ---: | ---: | ---: |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 969.0s (16m 9s) | 1237.5s (20m 38s) | 1129.2s (18m 49s) | **702.9s (11m 43s)** |
| Total tokens | 3.82M | 7.96M | 6.94M | **2.67M (0.70x Plain)** |
| Input / Cache read / Output tokens | 253K / 3.44M / 124K | 434K / 7.40M / 127K | 250K / 6.56M / 127K | **159K / 2.41M / 99K** |
| Model turns | 45 | 86 | 64 | **32** |
| Tool calls (errors) | 54 (7) | 85 (8) | 63 (4) | **36 (4)** |
| `execute_luau` calls | 25 | 55 | 42 | **23** |
| `start_stop_play` calls | 6 | 12 | 15 | **7** |
| `screen_capture` calls | 9 | 4 | 1 | **2** |
| Authored code size | 250.1 KB | — | 209.8 KB | **185.8 KB** |

## Runtime performance

Facet ran at a locked 60 FPS across all 5 devices on Studio 0.750: `16.6–16.7ms`
idle p50, `16.6–16.7ms` active p50, `18.0–18.2ms` active p95, `146–150` idle
frames, `500–589` shop frames, and `7,817–9,409` race frames. Lua heap return
ratios stayed within `< 1.05` on all five devices (`0.877` tablet to `1.041`
phone-portrait), `GuiObject` delta returned cleanly at `-33` to `-34` after
closing modals/tutorial, and GUI memory return ratio was `0.929–0.943` on
desktop, phone-landscape, and console (`1.178` on phone-portrait and `1.197` on
tablet due to retained viewport textures). Plain (measured on Studio 0.749)
measured `16.6–16.7ms` p50, `18.1–18.2ms` p95, `0.997–1.064` GUI return ratio,
and `0.821–0.971` heap return ratio (Console `race` unreachable at `44` frames).

## Comparison checks

`facetbench compare` passes 5 of 18 checks: `pair/identity`,
`facet/completion`, `cost/complete-usage`, `cost/turn-latency`, and
`visual/preference` (**0.80** vs. `>= 0.70` gate threshold).

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `cost/tokens` (`0.70x` vs. `<= 0.50x`) and `cost/wall` (`0.73x` vs. `<= 0.60x`)
  beat Plain decisively on both tokens (-30%) and wall time (-27%), though they
  remain above the suite's 2x-cheaper stretch thresholds.
- `runtime/*` (5 checks) fail on desktop final heap ratio (`1.20x` vs. Plain),
  phone-portrait/tablet GUI memory return ratio (`1.18–1.20` on Facet; `1.064`
  on Plain phone-landscape), and Plain's unreachable Console `race` (`44 < 120`
  frames).
- `visual/coverage` fails on the 7 states Plain could not reach
  (`plain/phone-portrait/garage`, etc.).

Both saved games passed the unchanged-submission check before and after
evaluation.
