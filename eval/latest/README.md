# FacetBench run: Facet and Plain on one brief (`v0.22.22`, single-pass & interactive)

Two paired evaluations built the same Roblox kart racing game from one brief in
concurrent runs comparing Facet (`facet`, `v0.22.22`) against no UI library
(`plain`), both powered by Neon 4 Medium (`gemini-4-neon-medium`, medium effort)
through `agy` in owned maximized Roblox Studios (`Studio 0.751`,
`Compose v0.8.12`, `Verify v0.18.2`):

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
all 5 devices (10W–0T–0L combined, 0.85–0.94 confidence), passes 21/21 Play
cases in both modes (100% reachability across all 5 devices vs. Plain 15/21
single-pass and 16/21 interactive), cuts single-pass tokens by `59.2%` (`0.41x`)
and wall time by `32.4%` with `0` tool errors, and leaves zero retained GUI
instance leaks (`-22..-27` vs. Plain `0..+151`).**

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared admitted
matched-pair screenshots for each device in both presentation orders against the
principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (**23/30** pairs in single-pass;
**27/35** pairs in interactive).

### Single-pass (`v0.22.22`, 23/30 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 6/6 | Facet wins | 0.92, 0.90 | Cohesive dark neon visual language, dimmed modal scrims, balanced multi-column Shop/Garage/Livery grids, and live 3D kart preview; Plain breaks Livery with all section labels piled at the bottom and no visible kart preview. |
| Phone portrait | 3/6 | Facet wins | 0.92, 0.92 | Clean 390x844 adaptation with a single-column Garage, wrapped filters, and a compact Race/Menu header; Plain clips Settings and bottom tabs off-screen and truncates kart names in a cramped two-column layout. |
| Phone landscape | 6/6 | Facet wins | 0.92, 0.94 | Compact Menu button and unobstructed Close buttons with clear play space; Plain's top HUD overlaps modal titles/Close buttons and its 10-item bottom bar clips `'Vote Trac'`. |
| Tablet | 6/6 | Facet wins | 0.93, 0.92 | HUD, modals, and tutorial stay clear of touch controls across every screen; Plain overlaps the thumbstick on Tutorial and the jump button on Race, Garage, Livery, and Shop. |
| Console | 2/6 | Facet wins | 0.90, 0.88 | Readable ten-foot typography, authentic gamepad `Y` button prompt, and compact grouped controls; Plain fails to open Shop/Garage/Livery/Race with gamepad, leaks a keyboard `[Q]` hint, and uses tiny text. |

### Interactive (`v0.22.22`, 27/35 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 7/7 | Facet wins | 0.85, 0.85 | Clean multi-column Garage, Shop, and Livery layouts with crisp hierarchy and dimmed scrims; Plain overlaps text onto buttons in Garage and detaches section labels at the bottom of Livery. |
| Phone portrait | 4/7 | Facet wins | 0.92, 0.92 | Clean 390x844 adaptation with wrapped filters and all six color swatches visible; Plain clips its title, Upgrades tab, Sort button, and Blue/Violet swatches. |
| Phone landscape | 6/7 | Facet wins | 0.93, 0.92 | Hub, modal, and driving controls stay clear of native touch controls; Plain overlaps GAS, Rewards, Save Design, and Garage with the thumbstick and jump button. |
| Tablet | 7/7 | Facet wins | 0.92, 0.92 | Touch controls and driving view stay clear across hub, race, results, and tutorial; Plain overlaps the tutorial with the thumbstick and the speedometer with the jump button. |
| Console | 3/7 | Facet wins | 0.85, 0.90 | Large legible 1080p ten-foot typography, balanced 3-column Shop grid, and explicit `Y`/`B` gamepad prompts; Plain fails gamepad navigation to Garage/Livery/Race, uses tiny text, and shows a keyboard `(Q)` hint. |

## Cost, latency, and reachability

| Metric | Single-pass Plain | Single-pass Facet `v0.22.22` | Interactive Plain | Interactive Facet `v0.22.22` |
| --- | ---: | ---: | ---: | ---: |
| Blind visual preference | — | **1.00 (`5W-0T-0L`, 0.88–0.94)** | — | **1.00 (`5W-0T-0L`, 0.85–0.93)** |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 796.3s (13m 16s) | **538.1s (8m 58s, -32.4%)** | 883.8s (14m 44s) | **801.0s (13m 21s, -9.4%)** |
| Total tokens | 1.22M | **497K (-59.2%, 0.41x)** | 2.56M | 2.63M (+2.6%; **-11.2% uncached**) |
| Input / Cache / Output tokens | 139K / 956K / 123K | **101K / 313K / 83K** | 172K / 2.28M / 112K | **155K / 2.38M / 98K** |
| Model turns | 18 | **10 (-44.4%)** | 38 | **31 (-18.4%)** |
| Tool calls (errors) | 17 (1) | **9 (0)** | 45 (12) | **30 (1)** |
| Play cases passed | 15/21 | **21/21 (100%)** | 16/21 | **21/21 (100%)** |
| Admitted screens | 23/30 | **30/30 (100%)** | 27/35 | **35/35 (100%)** |

## Runtime performance

Facet settled cleanly on initial mount across all 5 devices (`mountTimedOut = 0`)
in both configurations on Studio 0.751:

- **Single-pass**: `18.76–19.69ms` race p95 (Plain `17.44–19.51ms`); **`-22` to
  `-27`** GUI object delta across all 5 devices (zero leaks) vs. Plain
  **`0` to `+151`**.
- **Interactive**: `18.06–19.82ms` race p95 (Plain `17.25–19.27ms`); **`-25` to
  `-26`** GUI object delta across all 5 devices (zero leaks) vs. Plain
  **`+19` to `+78`**.

## Comparison checks

`facetbench compare` passes `pair/identity`, `cost/complete-usage`,
`cost/tokens` (`0.41x` single-pass), and `visual/preference` (**1.00** in both
modes). `facet/behavior/*` and `visual/coverage` fail only because the visual
player exercises reachability/performance rather than all 29 per-device
acceptance rows (and in single-pass neither arm finishes multi-lap driving to
`results` within the 140s automated driving window; in interactive Facet reaches
`results` on all 5 devices).
