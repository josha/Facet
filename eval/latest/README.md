# FacetBench run: Facet and Plain on one brief

Two authors built the same Roblox kart racing game from one brief: one with
Facet (`facet`), one with no UI library (`plain`). Both were Neon 4 Medium
(`gemini-4-neon-medium`, medium effort) through `agy`, with Studio MCP as their
only tool, running in owned maximized Roblox Studios. The `facet` arm was
re-run from commit `91655a0` (Studio 0.750, Compose `ef68ab7`, Verify
`8040552`) after fixing the six Facet layout, Sheet, Card, review, and docs
gaps uncovered by the initial Neon 4 run (`d04bfbb`), and paired against the
same frozen Neon 4 Medium `plain` baseline from that concurrent run. Both
authors completed well under the 30-minute wall-clock cap (`plain` in 16m 9s,
`facet` in 18m 49s), and each place was sealed and hashed before evaluation.
This folder holds both saved games and [the evidence](evidence.zip): every
screenshot, the admission decisions, the blind judgments, the player scripts,
the sanitized author results, the run timestamps, the comparison report, and
the unreached states.

**Facet wins the design comparison overall (0.60 visual preference across the
five devices, up from 0.40 before the library fixes): Facet wins Phone Portrait
and Phone Landscape in both presentation orders, ties Tablet and Console, and
Plain wins Desktop.** Facet reached all 35/35 device states (21/21 Play cases,
including Knockout racing and gamepad navigation on Console) while Plain
reached 28/35 (17/21 Play cases, blocked by horizontal-scroll clipping on Phone
Portrait and a gamepad focus trap on Console). Facet cut authoring time from
20m 38s to 18m 49s (1.17x Plain, down from 1.28x), cut tokens from 7.96M to
6.94M (1.82x Plain, down from 2.08x), and cut tool errors in half (4 vs. 8).
The comparison passes 4 of 18 checks.

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared the two games'
admitted matched-pair screenshots for each device in both presentation orders,
against the principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (28 of 35 pairs: 7/7 on
Desktop, Phone Landscape, and Tablet; 5/7 on Phone Portrait; 2/7 on Console).

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 7/7 | Plain wins | 0.85, 0.90 | Plain uses two-column Garage and Livery layouts with real color swatches, player/AI avatars on Results, and labeled Hub navigation. Facet's full-height wide Shop is clean and readable, while its stacked Garage pushes kart cards low and its Livery uses uniform cyan pills. |
| Phone portrait | 5/7 | Facet wins | 0.92, 0.95 | Facet adapts cleanly to 389x843 portrait touch with wrapped shop filters, crisp single-column part cards, a framed horizontal 3D kart preview, and clear touch zones. Plain suffers severe overlapping and clipping across every screen. |
| Phone landscape | 7/7 | Facet wins | 0.85, 0.85 | Facet's full-height centered sheets (`large` default detent) now keep Shop, Garage, Livery, and Results clean and unclipped at 843x389 while protecting touch thumbstick/jump clearance and showing updated wallet/standings clearly. Plain collides with touch controls and clips edges. |
| Tablet | 7/7 | Tie (split) | 0.68, 0.68 | Split across presentation orders: Plain uses tablet width well in Garage and draws colored Livery swatches and Results portraits, while Facet protects touch clearance cleanly and avoids Plain's Livery label-stacking and overlap bugs. |
| Console | 2/7 | Tie (split) | 0.78, 0.78 | Split across the 2 matched hub/tutorial states: Facet wins console ten-foot readability, hierarchy, and focus clearance (reaching all 7/7 Console states), while Plain's tutorial card and hub labels were preferred in one presentation order despite Plain's gamepad focus trap stranding 5/7 Console states. |

Before reading the judgments, the evaluator reviewed captures across all five
devices. Compared to the pre-fix run (`d04bfbb`, 0.40 preference), the library
fixes eliminated every severe Facet failure observed before: centered wide
`UI.Sheet` now opens at full `large` height with zero truncated card rows,
`UI.Stage` inside `UI.VStack` keeps its authored height instead of exploding,
and `UI.AdaptiveStack` no longer crushes Garage detail text into a narrow
vertical tower. That flipped Phone Landscape from a Plain win to a unanimous
Facet win and flipped Tablet from a Plain win to a tie.

## Reachability

The submission-specific player scripts opened each state through real input on
each device (using Knockout mode on both arms so both reached `results` and
returned cleanly to Hub).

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

| | Plain | Facet (v1 `d04bfbb`) | Facet (v3 `91655a0`) |
| --- | ---: | ---: | ---: |
| Completion status | Completed early | Completed early | Completed early |
| Wall time | 969.0s (16m 9s) | 1237.5s (20m 38s) | 1129.2s (18m 49s) |
| Total tokens | 3.82M | 7.96M | 6.94M |
| Input / Cache read / Output tokens | 253K / 3.44M / 124K | 434K / 7.40M / 127K | 250K / 6.56M / 127K |
| Model turns | 45 | 86 | 64 |
| Tool calls (errors) | 54 (7) | 85 (8) | 63 (4) |
| `execute_luau` calls | 25 | 55 | 42 |
| `start_stop_play` calls | 6 | 12 | 15 |
| `screen_capture` calls | 9 | 4 | 1 |

## Runtime performance

Facet returned cleanly to `+1` `GuiObject` delta across all 5 devices with GUI
memory return ratios between `0.953` and `1.016` (all well within the `< 1.05`
bound on Facet) and Lua heap return ratios between `1.005` (`console`) and
`1.080` (`desktop`). On Studio 0.750 during the Play run, Facet measured
`17.6–29.3ms` idle p50 (`85–139` idle frames, `319–502` shop frames,
`1631–2823` race frames) and `16.7–28.8ms` race p50. Plain (measured earlier on
Studio 0.749) measured ~`16.6–16.7ms` p50, `-9` `GuiObject` delta, `0.997–1.064`
GUI return ratio, and `0.821–0.971` heap return ratio (`>= 146` idle frames;
Console `race` unreachable at `44` frames).

## Comparison checks

`facetbench compare` passes 4 of 18 checks: `pair/identity`, `facet/completion`
(Facet completed cleanly within 30 minutes with all checks passing and
unchanged submission before and after evaluation), `cost/complete-usage`, and
`cost/turn-latency`.

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `cost/tokens` (`1.82x` vs `<= 0.5x`) and `cost/wall` (`1.17x` vs `<= 0.6x`)
  fail relative to the aggressive target thresholds, though both improved
  meaningfully over v1 (`2.08x` tokens, `1.28x` wall).
- `runtime/*` (5 checks) fail on strict `< 1.05` `heapReturnRatio` on desktop
  (`1.080`) and phone-portrait (`1.078`), `guiReturnRatio` on Plain on
  phone-landscape (`1.064`) and tablet (`1.060`), and `idle` frame count on
  console (`100 < 120` frames in the 2.5s window at 25ms/frame).
- `visual/coverage` fails on the 7 states Plain could not reach
  (`plain/phone-portrait/garage`, etc.).
- `visual/preference` is `0.60` (2 Facet wins, 2 ties, 1 Plain win — up from
  `0.40` in v1, below the `0.70` gate threshold).

Both saved games passed the unchanged-submission check before and after
evaluation.
