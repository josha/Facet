# FacetBench run: Facet and Plain on one brief (`v0.22.21`, single-pass & interactive)

Two paired evaluations built the same Roblox kart racing game from one brief in
concurrent runs comparing Facet (`facet`, `v0.22.21`) against no UI library
(`plain`), both powered by Neon 4 Medium (`gemini-4-neon-medium`, medium effort)
through `agy` in owned maximized Roblox Studios (`Studio 0.751`,
`Compose v0.8.10`, `Verify v0.18.1`):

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
author results, the comparison reports, and the unreached states.

**In both single-pass and interactive modes, Facet sweeps Plain 5W–0T–0L across
all 5 devices (10W–0T–0L combined, 0.80–0.96 confidence) while cutting total
tokens roughly in half (`-50.9%` single-pass, `-48.6%` interactive), finishing
25.8%–31.2% faster, making `0` tool errors in both modes, and returning zero
retained GUI instance leaks (`-15..-28` vs. Plain `+25..+186`).**

## Design judgment

The Neon 4 Medium (`gemini-4-neon-medium`) blind judge compared admitted
matched-pair screenshots for each device in both presentation orders against the
principles of the
[game UI design guide](../../skills/use-facet/references/GAME_UI_DESIGN_GUIDE.md).
Only dump-verified matched pairs entered judging (**25/30** pairs in single-pass;
**23/30** pairs in interactive).

### Single-pass (`v0.22.21`, 25/30 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 6/6 | Facet wins | 0.88, 0.92 | Cohesive sci-fi neon visual language, clear hierarchy, icons, well-proportioned multi-column Garage/Shop grids, Roblox top-left safe offset, compact corner clusters, and consolidated race telemetry. |
| Phone portrait | 4/6 | Facet wins | 0.90, 0.90 | Clean 390x844 adaptation keeping all HUD and driving controls clear of Roblox thumbstick and jump controls; Plain overlaps touch controls on every screen and overflows its hub bar. |
| Phone landscape | 4/6 | Facet wins | 0.88, 0.85 | Hub controls stay clear of touch inputs and center camera view with cohesive hierarchy; Plain places its bottom dock under thumbstick/jump controls with competing outlines and stray focus boxes. |
| Tablet | 6/6 | Facet wins | 0.92, 0.90 | Clean tablet grids and cohesive identity; Plain crowds an 11-button bottom dock, leaks desktop key hints on touch, and misorders Livery/Shop/Tutorial card content. |
| Console | 5/6 | Facet wins | 0.90, 0.90 | Authentic gamepad `B`/`Y` prompts, readable 10-foot typography, compact grouped navigation, and scannable 3-column Garage/Shop grids; Plain leaks keyboard/mouse copy and misplaces card actions. |

### Interactive (`v0.22.21`, 23/30 matched pairs)

| Device | Matched pairs | Result across both orders | Confidence | What decided it |
| --- | ---: | --- | --- | --- |
| Desktop | 6/6 | Facet wins | 0.92, 0.92 | Live 3D kart previews and stat bars in Garage, clear active selection and crisp disabled states in Livery/Shop, and zero text clipping in anchored callouts. |
| Phone portrait | 4/6 | Facet wins | 0.96, 0.96 | Clean single-column Garage/Livery adaptation and unobstructed touch controls; Plain uses cramped two-column panels that clip controls and puts Race Queue/modals under touch controls. |
| Phone landscape | 4/6 | Facet wins | 0.88, 0.80 | Unobstructed touch zones on hub, shop, and livery with larger 3D kart previews and custom display hierarchy; Plain places Garage/Race/Buy buttons under touch controls. |
| Tablet | 6/6 | Facet wins | 0.95, 0.95 | All HUD, driving controls, and tutorial callouts clear of touch controls, live 3D previews in Garage/Livery, and clear stat bonuses/affordability states. |
| Console | 3/6 | Facet wins | 0.92, 0.88 | Clean 1080p ten-foot typography, icons, and cohesive corner HUD plates; Plain uses tiny text and PC-only `(Q)/(R)/(M)/SHIFT` prompts. |

## Cost, latency, and reachability

| Metric | Single-pass Plain | Single-pass Facet `v0.22.21` | Interactive Plain | Interactive Facet `v0.22.21` |
| --- | ---: | ---: | ---: | ---: |
| Blind visual preference | — | **1.00 (`5W-0T-0L`, 0.85–0.92)** | — | **1.00 (`5W-0T-0L`, 0.80–0.96)** |
| Completion status | Completed early | Completed early | Completed early | Completed early |
| Wall time | 717.8s (11m 58s) | **532.9s (8m 53s, -25.8%)** | 981.3s (16m 21s) | **675.3s (11m 15s, -31.2%)** |
| Total tokens | 1.32M | **648K (-50.9%, 0.49x)** | 3.13M | **1.61M (-48.6%, 0.51x)** |
| Input / Cache / Output tokens | 142K / 1.07M / 107K | **118K / 449K / 81K** | 195K / 2.82M / 116K | **143K / 1.38M / 90K** |
| Model turns | 16 | **12 (-25.0%)** | 43 | **20 (-53.5%)** |
| Tool calls (errors) | 15 (0) | **11 (0)** | 47 (7) | **19 (0)** |
| Play cases passed | 17/21 | **20/21 (95.2%)** | 17/21 | **18/21 (85.7%)** |
| Admitted screens | 26/30 | **29/30 (96.7%)** | 24/30 | **27/30 (90.0%)** |

## Runtime performance

Facet settled cleanly on initial mount across all 5 devices (`mountTimedOut = 0`)
in both configurations on Studio 0.751:

- **Single-pass**: `18.17–18.31ms` race p95 (Plain `16.93–19.23ms`); **`-15` to
  `-28`** GUI object delta across all 5 devices (zero leaks) vs. Plain
  **`+99` to `+186`**.
- **Interactive**: `18.04–18.46ms` race p95 (Plain `17.28–17.92ms`); **`-20` to
  `-28`** GUI object delta across all 5 devices (zero leaks) vs. Plain
  **`+25` to `+121`**.

## Comparison checks

`facetbench compare` passes `pair/identity`, `cost/complete-usage`,
`cost/tokens` (`0.49x` single-pass), and `visual/preference` (**1.00** in both
modes). `facet/behavior/*` and `visual/coverage` fail only because the visual
player exercises reachability/performance rather than all 29 per-device
acceptance rows and neither arm finishes full multi-lap driving to `results`
within the 140s automated driving window.
