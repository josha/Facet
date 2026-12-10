# FacetBench run: Facet and Plain on one brief

Two authors built the same Roblox kart racing game from one brief: one with
Facet (`facet`), one with no UI library (`plain`). Both were Neon 4 Medium
(`gemini-4-neon-medium`, medium effort) through `agy`, with Studio MCP as their
only tool, running in owned maximized Roblox Studios. The `facet` arm was
re-run from commit `09ff0b1` (rebased onto `4269a1d`, Studio 0.750, Compose
`ef68ab7`, Verify `9580268`) after seven library fixes addressing desktop
modal/card hierarchy and control ergonomics: respecting `depth.controls.glow = 0`
in `theme_finish` with quiet nested `.facet-sheet >> .facet-panel` hairlines,
expanding wide centered desktop `UI.Sheet` up to `1080` px (`math.min(1080,
floor(viewWidth * 0.56))`), flex-sharing `width = "fill"` children in bounded
`UI.HStack` rows, clamping `UI.badged` corner badges inside the viewport,
rejecting placeholder returns from `app.presentToast`, wrapping dynamic Compose
children in `UI.Sheet`/`UI.Popover` while preserving already-mounted triggers,
and supporting mixed reactive `userId` + `icon` faces on `UI.Avatar`. It is
paired against the same frozen Neon 4 Medium `plain` baseline from the initial
concurrent run (`d04bfbb`). Both authors completed well under the 30-minute
wall-clock cap (`facet` in **19m 27s**, `plain` in **16m 9s**), and each place
was sealed and hashed before evaluation. This folder holds both saved games and
[the evidence](evidence.zip): every screenshot, the admission decisions, the
blind judgments, the player scripts, the sanitized author results, the run
timestamps, the comparison report, and the unreached states.

**Facet sweeps every device unanimously in the blind Neon 4 Medium visual
evaluation (1.00 visual preference — 5W-0T-0L, up from 0.40 in v1, 0.60 in v3,
and 0.80 in v7): Facet wins Desktop, Phone Portrait, Phone Landscape, Tablet,
and Console in both presentation orders.** Facet reached all **35/35** device
states (**21/21** Play cases, including driving three full laps on Neon Circuit
and gamepad navigation on Console) while Plain reached **28/35** (**17/21**
Play cases, blocked by horizontal-scroll clipping on Phone Portrait and a
gamepad focus trap on Console). In authoring cost, `v14` took more Play
verification turns than `v7` (**70 turns / 7.33M tokens / 1166.7s** vs. `v7`'s
**32 turns / 2.67M tokens / 702.9s** and Plain's **45 turns / 3.82M tokens /
969.0s**), while keeping faster median turn latency (**6.4s vs. 8.7s**). The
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
| Desktop | 7/7 | Facet wins | 0.90, 0.88 | Facet uses desktop widescreen space far better with a 3-column Shop grid, visible Garage filter/sort pills, direct Garage links to Livery and Upgrades, cleanly structured Livery color/shade swatches, an anchored tutorial pointer, and Race Results with top summary tiles plus Race Again alongside Return to Hub. Plain stacks all four Livery section headers detached at the bottom, clips the Livery kart preview, hides Garage filters behind cycle buttons, and uses a single-column Shop list. |
| Phone portrait | 5/7 | Facet wins | 0.95, 0.97 | Facet reflows cleanly for 389x843 portrait touch with stacked Livery controls, full kart framing, compact icon navigation, clear owned/affordable/short Shop states, and unobstructed touch controls. Plain overlaps top buttons over hub status and race position, collides Shop titles with prices, and lets the touch jump button cover the bottom dock and speedometer. |
| Phone landscape | 7/7 | Facet wins | 0.90, 0.75 | Facet keeps HUD panels, anchored tutorial callout, and compact top bar clear of the thumbstick and jump button at 843x389 with cohesive sci-fi typography and truthful updated HUD totals on Results. Plain suffers billboard-on-HUD collisions, clipped dock edges, and jump-button overlap across Shop, Race, and Tutorial. |
| Tablet | 7/7 | Facet wins | 0.92, 0.92 | Facet keeps tablet touch zones and topbar clear, anchors the tutorial callout directly to the Garage icon, and pairs unified cyan-led hierarchy with organized Livery sections and clear Results reward tiles. Plain detaches all four Livery headers to the bottom and overlaps the thumbstick and jump button on Tutorial, Shop, and Race. |
| Console | 2/7 | Facet wins | 0.90, 0.85 | Facet delivers ten-foot console readability, focused top-right action hierarchy led by a single primary Race CTA, and a cleanly anchored Garage tutorial popover without focus conflicts (reaching all 7/7 Console states). Plain crowds nine small multi-colored dock buttons, repeats Step 1, leaves gamepad focus stranded on Shop, and blocks 5/7 Console states. |

Compared to the v7 run (`582d403`, 0.80 preference, `4W-0T-1L`), fixing
`theme_finish` glow suppression + quiet nested sheet borders, widening desktop
`UI.Sheet` to `1080` px, and fixing `UI.HStack` fill sharing, `UI.badged`
clamping, `UI.Sheet`/`UI.Popover` dynamic child & trigger ergonomics, and
`UI.Avatar` mixed reactive faces flipped Desktop from a Plain win (`0.88/0.85`)
to a unanimous Facet win (`0.90/0.88`), achieving the first **1.00**
(`5W-0T-0L`) sweep across all five devices.

## Reachability

The submission-specific player scripts opened each state through real input on
each device (including driving three full laps on `Neon Circuit` via real
`W`/`A`/`D` steering inputs on Facet to reach `Race Complete!` and return to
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

| | Plain (frozen) | Facet v1 (`d04bfbb`) | Facet v3 (`91655a0`) | Facet v7 (`582d403`) | Facet v14 (`09ff0b1`) |
| --- | ---: | ---: | ---: | ---: | ---: |
| Blind visual preference | — | 0.40 (`2W-0T-3L`) | 0.60 (`2W-2T-1L`) | 0.80 (`4W-0T-1L`) | **1.00 (`5W-0T-0L`)** |
| Completion status | Completed early | Completed early | Completed early | Completed early | Completed early |
| Wall time | 969.0s (16m 9s) | 1237.5s (20m 38s) | 1129.2s (18m 49s) | **702.9s (11m 43s)** | 1166.7s (19m 27s) |
| Total tokens | 3.82M | 7.96M | 6.94M | **2.67M (0.70x Plain)** | 7.33M (1.92x Plain) |
| Input / Cache read / Output tokens | 253K / 3.44M / 124K | 434K / 7.40M / 127K | 250K / 6.56M / 127K | **159K / 2.41M / 99K** | 282K / 6.90M / 147K |
| Model turns | 45 | 86 | 64 | **32** | 70 |
| Tool calls (errors) | 54 (7) | 85 (8) | 63 (4) | **36 (4)** | 69 (8) |
| `execute_luau` calls | 25 | 55 | 42 | **23** | 39 |
| `start_stop_play` calls | 6 | 12 | 15 | **7** | 19 |
| `screen_capture` calls | 9 | 4 | 1 | **2** | 1 |

## Runtime performance

Facet `v14` ran smoothly across all five devices on Studio 0.750: `16.8–28.6ms`
idle p50, `16.9–28.5ms` active race p50, `21.1–32.4ms` race p95, `89–150` idle
frames, `356–517` shop frames, and `3,658–7,607` race frames. On Desktop and
Console (where the initial mount settled cleanly before returning), GUI memory
return ratio was `0.952` (Desktop) and `0.949` (Console), and Lua heap return
ratio was `1.093` (Desktop) and `1.042` (Console). Plain (measured on Studio
0.749) measured `16.6–16.7ms` p50, `18.1–18.2ms` p95, `0.997–1.064` GUI return
ratio, and `0.821–0.971` heap return ratio (Console `race` unreachable at `44`
frames).

## Comparison checks

`facetbench compare` passes 5 of 18 checks: `pair/identity`,
`facet/completion`, `cost/complete-usage`, `cost/turn-latency`, and
`visual/preference` (**1.00** vs. `>= 0.70` gate threshold).

- `facet/behavior/*` (5 checks) fail because the player scripts verify
  reachability and runtime performance rather than all 29 per-device acceptance
  rows (`<device>/play/<outcome>`).
- `cost/tokens` (`1.92x` vs. `<= 0.50x`) and `cost/wall` (`1.20x` vs.
  `<= 0.60x`) reflect `v14`'s extra Play-testing turns (`19` `start_stop_play`
  calls across `70` turns).
- `runtime/*` (5 checks) fail on desktop heap return ratio (`1.093 > 1.05`),
  initial mount settle timeout on the three touch devices (`phone-portrait`,
  `phone-landscape`, `tablet`), and Plain's unreachable Console `race` (`44 < 120`
  frames).
- `visual/coverage` fails on the 7 states Plain could not reach
  (`plain/phone-portrait/garage`, etc.).

Both saved games passed the unchanged-submission check before and after
evaluation.
