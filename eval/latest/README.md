# FacetBench run: Facet and Plain on one brief

Two authors built the same Roblox kart racing game from one brief: one with
Facet (`facet`), one with no UI library (`plain`). Both were Neon 4 Medium
(`gemini-4-neon-medium`, medium effort) through `agy`, with Studio MCP as their
only tool, and ran concurrently in two owned maximized Roblox Studios. Both
authors completed well under the 30-minute wall-clock cap (`plain` in 16m 9s,
`facet` in 20m 38s), and each place was sealed and hashed before evaluation.
The Facet author kit was built from commit `d04bfbb`, with LPM dependencies
Compose `ef68ab7` and Verify `8040552` on Studio 0.749. This folder holds both
saved games and [the evidence](evidence.zip): every screenshot, the admission
decisions, the blind judgments, the player scripts, the sanitized author
results, the concurrent overlap record, the comparison report, and the
unreached states.

**Facet wins the design comparison on Phone Portrait and Console in both
presentation orders; Plain wins Desktop, Tablet, and Phone Landscape in both
presentation orders (0.40 overall visual preference, 5/5 order-consistent).**
Facet reached all 35/35 device states (21/21 Play cases, including 2-lap racing
and gamepad navigation on Console) while Plain reached 28/35 (17/21 Play cases,
blocked by horizontal-scroll clipping on Phone Portrait and a gamepad focus trap
on Console). Facet used 2.08 times Plain's tokens (1.28 times wall time), so the
cost checks fail. The comparison passes 4 of 18 checks.

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared the two games'
admitted matched-pair screenshots for each device in both presentation orders,
against the principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (28 of 35 pairs: 7/7 on
Desktop, Phone Landscape, and Tablet; 5/7 on Phone Portrait; 2/7 on Console).

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 7/7 | Plain wins | 0.90, 0.92 | Plain uses wide two-column Garage, Livery, and Shop layouts with clear affordability/rarity cues and player/AI portraits on Results. Facet's centered `UI.Sheet` stays narrow on 1920x1080 and its `UI.Stage` inside `UI.AdaptiveStack` crushes Garage text into a thin sliver and pushes Livery controls off-screen. |
| Phone portrait | 5/7 | Facet wins | 0.96, 0.98 | Facet adapts cleanly with wrapping pills, compact icon navigation, clear touch zones, and zero collisions. Plain collides across every screen: top HUD cards overlap, Close buttons cover panel titles, Shop prices collide with titles, and touch controls cover the dock and race speedometer. |
| Phone landscape | 7/7 | Plain wins | 0.65, 0.78 | Plain keeps Garage, Livery, Shop, and Results controls visible together at 843x389. Facet clips Garage text, hides Livery swatches, and cuts off Shop/Results rows in its narrow modal, though Facet wins `play` and `identity` with a much cleaner Hub and Race HUD clear of touch controls. |
| Tablet | 7/7 | Plain wins | 0.85, 0.85 | Same narrow-sheet / tall-`UI.Stage` clipping in Facet's Garage and Livery vs. Plain's two-column landscape layouts and avatar portraits on Results. Facet wins `play` with clean touch clearance across Hub, Race, and Tutorial. |
| Console | 2/7 | Facet wins | 0.85, 0.90 | Facet scales cleanly for 1080p ten-foot viewing with clear custom gamepad focus brackets on `RACE` and `Open` and an uncluttered hierarchy. Plain strands gamepad focus on `SKIP` after tutorial dismissal (leaving 5 of 7 screens unreachable on Console) and uses tiny text. |

Before reading the judgments, the evaluator reviewed the captures across all
five devices. The evaluator's reading matched the blind judge: Facet clearly
outperformed Plain on layout adaptation, touch clearance, and console gamepad
navigation, while Plain won the three wide-viewport forms because Facet's
centered `UI.Sheet` stayed narrow and `UI.Stage` inside `UI.AdaptiveStack`
squeezed the Garage detail column and pushed Livery swatches below the fold.
Plain also had a visible layout bug in Livery where `UIListLayout` stacked all
four section labels below the color swatches instead of above them.

## Reachability

The submission-specific player scripts opened each state through real input on
each device (including virtual `W`/`A`/`D` steering to complete 2 laps on Facet
and Knockout mode on Plain so both arms reached `results` and returned to Hub).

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

| | Plain | Facet |
| --- | ---: | ---: |
| Completion status | Completed early | Completed early |
| Wall time | 969.0s (16m 9s) | 1237.5s (20m 38s) |
| Total tokens | 3.82M | 7.96M |
| Input / Cache read / Output tokens | 253K / 3.44M / 124K | 434K / 7.40M / 127K |
| Model turns | 45 | 86 |
| Tool calls (errors) | 54 (7) | 85 (8) |
| `execute_luau` calls | 25 | 55 |
| `start_stop_play` calls | 6 | 12 |
| `screen_capture` calls | 9 | 4 |

## Runtime performance

All 5 devices measured `>= 146` idle frames, `>= 494` shop frames, and
`>= 1766` race frames (except Plain on Console where `race` was unreachable at
44 frames). Both arms ran smoothly at ~16.6–16.7ms p50 and ~17.9–18.1ms p95
across idle, shop, and race. Facet returned to `0` leaked `GuiObject` delta on
all 5 devices and used lower post-return GUI memory (`23.3–23.5 MB` vs. Plain's
`24.8–25.0 MB` on desktop/mobile/tablet), while Lua heap return ratio exceeded
the strict 5% threshold (`1.09–1.20`) on Facet across all 5 devices and GUI
return ratio exceeded 5% on `phone-landscape` and `tablet` for Plain
(`1.06`) and on `phone-portrait`/`console` for Facet (`1.23–1.29`).

## Comparison checks

`facetbench compare` passes 4 of 18 checks: `pair/identity`, `facet/completion`
(Facet completed cleanly within 30 minutes with all checks passing and
unchanged submission before and after evaluation), `cost/complete-usage`, and
`cost/turn-latency`.

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `cost/tokens` (`2.08x` vs `<= 0.5x`) and `cost/wall` (`1.28x` vs `<= 0.6x`)
  fail because Facet took more turns and cache-read tokens.
- `runtime/*` (5 checks) fail on the `< 1.05` post-return memory ratio check
  (`heapReturnRatio` on desktop/phone-portrait/console; `guiReturnRatio` on
  phone-landscape/tablet).
- `visual/coverage` fails on the 7 states Plain could not reach (`plain/phone-portrait/garage`, etc.).
- `visual/preference` fails at `0.40` (2 of 5 devices won by Facet).

Both saved games passed the unchanged-submission check before and after
evaluation.
