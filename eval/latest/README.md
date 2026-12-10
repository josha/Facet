# FacetBench run: Facet and Plain on one brief

Two authors built the same Roblox kart racing game from one brief: one with
Facet (`facet`), one with no UI library (`plain`). Both were Neon 4 Medium
(`gemini-4-neon-medium`, medium effort) through `agy`, with Studio MCP as their
only tool, running in owned maximized Roblox Studios. The `facet` arm was
re-run (`v24`) from commit `eb7b4f1` (rebased onto `1843f3a`, Studio 0.750,
Compose v0.3.0) after ergonomic fixes and `skills/use-facet/SKILL.md` quick
reference refinements: accepting `Facet.host(app)` alongside
`Facet.host(app.runtime)`, accepting a `GuiObject` directly as
`UI.Popover.source`, accepting read-only boolean `UI.Sheet.isPresented` sources
when `onPresentedChange` is provided, scaling `UI.Callout` width for ten-foot
Console (`510` px on 1080p TV, `280` px on desktop/tablet/phone) with automatic
`Form1 -> Form2` compact region fallback, and clarifying `UI.Region`
`reveal = false`, `UI.Card` badge media requirements, and
`Callout`/`Picker`/`Slider`/`Toggle` quick reference options. It is paired
against the same frozen Neon 4 Medium `plain` baseline from the initial
concurrent run (`d04bfbb`). Both authors completed well under the 30-minute
wall-clock cap (`facet` in **13m 19s**, `plain` in **16m 9s**), and each place
was sealed and hashed before evaluation. This folder holds both saved games and
[the evidence](evidence.zip): every screenshot, the admission decisions, the
blind judgments, the player scripts, the sanitized author results, the run
timestamps, the comparison report, and the unreached states.

**Facet delivers a clean all-around sweep over Plain — winning every device
unanimously in the blind Neon 4 Medium visual evaluation (1.00 preference,
5W-0T-0L) while also using 29.3% fewer tokens (`2.70M` vs. `3.82M`, `0.71x`),
finishing 170s faster (`799.0s` vs. `969.0s`, `0.82x`), taking fewer turns
(`39` vs. `45`) and 26% fewer tool calls (`40` vs. `54`), and delivering faster
turn latency (`6.56s` vs. `7.20s` median; `18.74s` vs. `20.78s` mean).** Facet
reached all **35/35** device states (**21/21** Play cases, including driving
full laps to `Race Complete!` and gamepad navigation on Console) while Plain
reached **28/35** (**17/21** Play cases, blocked by horizontal-scroll clipping
on Phone Portrait and a gamepad focus trap on Console). The comparison passes 5
of 18 checks, including `visual/preference` and `cost/turn-latency`.

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared the two games'
admitted matched-pair screenshots for each device in both presentation orders,
against the principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (28 of 35 pairs: 7/7 on
Desktop, Phone Landscape, and Tablet; 5/7 on Phone Portrait; 2/7 on Console).

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 7/7 | Facet wins | 0.78, 0.72 | Facet delivers a cleaner, less cluttered Hub and Race HUD that protects play with restrained cyan accents, uses desktop space well with a 3-column Shop grid, balanced 2-pane Garage with 3D `UI.Stage` kart preview, and labeled Livery color/shade/decal controls. Plain detaches all four Livery section headers below the controls, clips the Livery kart preview, and crowds the Hub dock. |
| Phone portrait | 5/7 | Facet wins | 0.96, 0.96 | Facet adapts cleanly to 389x843 portrait touch with readable vertical layouts, compact icon navigation, anchored tutorial callout via `Form1 -> Form2` fallback, and zero overlaps. Plain collides top buttons over hub stats and race position, overlaps Shop titles with prices, and lets the touch jump button cover the bottom dock and speedometer. |
| Phone landscape | 7/7 | Facet wins | 0.78, 0.72 | Facet keeps the race view, HUD, tutorial callout, and touch controls completely clear at 843x389 with cohesive sci-fi typography and restrained visual hierarchy. Plain overlaps the native thumbstick and jump button across Hub, Race, Tutorial, and modals and clips dock edges. |
| Tablet | 7/7 | Facet wins | 0.85, 0.78 | Facet pairs a cohesive neon sci-fi identity with grouped HUD plates, unobstructed touch zones, and well-proportioned tablet layouts across Hub, Garage, Livery, Shop, and Tutorial. Plain detaches Livery headers and overlaps tablet touch controls. |
| Console | 2/7 | Facet wins | 0.82, 0.72 | Facet adapts cleanly to 1920x1080 ten-foot console play with larger readable text, roomy gamepad targets, icon-backed labeled navigation (`Garage`, `Shop`, `Rewards`), single-line `510px` ten-foot tutorial callout, clear `Race Queue` and `Daily Ready!` actions, and zero keyboard-only hints (reaching all 7/7 Console states). Plain crowds small dock buttons, shows `CHAT (Q)` hints, and strands gamepad focus on Tutorial dismiss (blocking 5/7 Console states). |

Compared to `v14` (`09ff0b1`, PR #618), `v24` preserves the unanimous **1.00**
(`5W-0T-0L`) blind visual sweep and **35/35** (`21/21` Play) reachability while
cutting total tokens by **63.2%** (`2.70M` vs. `7.33M`), wall time by **368s**
(`799.0s` vs. `1166.7s`), turns from `70` to `39`, and `start_stop_play` cycles
from `19` to `7`.

## Reachability

The submission-specific player scripts opened each state through real input on
each device (including driving full laps via real `W`/`A`/`D` steering inputs on
Facet to reach `Race Complete!` and return to Hub).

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

| | Plain (frozen) | Facet v1 (`d04bfbb`) | Facet v7 (`582d403`) | Facet v14 (`09ff0b1`) | Facet v24 (`eb7b4f1`) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Blind visual preference | — | 0.40 (`2W-0T-3L`) | 0.80 (`4W-0T-1L`) | **1.00 (`5W-0T-0L`)** | **1.00 (`5W-0T-0L`)** |
| Completion status | Completed early | Completed early | Completed early | Completed early | Completed early |
| Wall time | 969.0s (16m 9s) | 1237.5s (20m 38s) | **702.9s (11m 43s)** | 1166.7s (19m 27s) | **799.0s (13m 19s, 0.82x Plain)** |
| Total tokens | 3.82M | 7.96M | **2.67M (0.70x Plain)** | 7.33M (1.92x Plain) | **2.70M (0.71x Plain)** |
| Input / Cache read / Output tokens | 253K / 3.44M / 124K | 434K / 7.40M / 127K | **159K / 2.41M / 99K** | 282K / 6.90M / 147K | **177K / 2.42M / 103K** |
| Model turns | 45 | 86 | **32** | 70 | **39** |
| Tool calls (errors) | 54 (7) | 85 (8) | **36 (4)** | 69 (8) | **40 (9)** |
| Median / Mean turn latency | 7.20s / 20.78s | — | 5.20s / 19.60s | 5.44s / 15.38s | **6.56s / 18.74s** |
| `execute_luau` calls | 25 | 55 | **23** | 39 | **24** |
| `start_stop_play` calls | 6 | 12 | **7** | 19 | **7** |
| `screen_capture` calls | 9 | 4 | **2** | 1 | **2** |

## Runtime performance

Facet `v24` settled cleanly on initial mount across **all 5 devices**
(`mountTimedOut = 0` on desktop, phone-portrait, phone-landscape, tablet, and
console) on Studio 0.750: `16.8–32.6ms` idle p50, `18.1–29.5ms` active race
p50, `21.9–33.9ms` race p95, `78–144` idle frames, `285–491` shop frames, and
`2,226–3,232` race frames. GUI memory return ratio was `0.949–0.954` across all
five devices (below Plain's `0.997–1.064`), and Lua heap return ratio was
`0.786` (Phone Landscape), `1.010` (Tablet), `1.034` (Phone Portrait), `1.051`
(Desktop), and `1.152` (Console). Plain (measured on Studio 0.749) measured
`16.6–16.7ms` p50, `18.1–18.2ms` p95, `0.997–1.064` GUI return ratio, and
`0.821–0.971` heap return ratio (Console `race` unreachable at `44` frames).

## Comparison checks

`facetbench compare` passes 5 of 18 checks: `pair/identity`,
`facet/completion`, `cost/complete-usage`, `cost/turn-latency`, and
`visual/preference` (**1.00** vs. `>= 0.70` gate threshold).

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `cost/tokens` (`0.71x` vs. `<= 0.50x`) and `cost/wall` (`0.82x` vs.
  `<= 0.60x`) beat Plain decisively (`-29.3%` tokens, `-170s` wall) while
  remaining above the long-term `0.50x`/`0.60x` stretch thresholds.
- `runtime/*` (5 checks) fail on Desktop/Console heap return ratio
  (`1.051`/`1.152 > 1.05`), Phone Portrait idle p95 frame ratio (`1.183`),
  Plain's `guiReturnRatio` (`1.064`/`1.060 > 1.05` on Phone Landscape/Tablet),
  and Plain's unreachable Console `race` (`44 < 120` frames).
- `visual/coverage` fails on the 7 states Plain could not reach
  (`plain/phone-portrait/garage`, etc.).

Both saved games passed the unchanged-submission check before and after
evaluation.
