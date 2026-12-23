# Verification scope

The current suite is the evidence. A passing run proves only the selected cases and producers; a focused run is not full evidence.

## Headless

`tests/plan.json` lists each spec once; the plan producer rejects missing, duplicate, or mis-mapped sources. Verify registers cases and reports assertions, source revision, tier, and outcomes.

The engine double verifies control policy, state, bindings, and resource ownership; reflection metadata does not supply native behavior. Inspect assertions rather than case counts.

The unit fixture loads Verify's pinned reflection capture, preserving class ownership, property types, and access rules. Supply engine-owned values via `engine.environment.poke`. GUI roots start with zero geometry (no layout or text measurement), and input starts empty. The Facet fixture supplies zero GUI insets, maps `GetStyled` to raw properties, and maps styled signals to property-change signals—it does not prove StyleSheet resolution or safe areas.

`native_live_primitives` (5 Studio geometry cases: Screen/VStack padding and gap, grid cells/gaps, ZStack alignment, stack distribution, weighted fill) and `native_live_contracts` (33 cases: text geometry, frame stability, lifecycle, styles, grids, content) run 38 original live cases on Verify's bounded text model (23 font faces, sizes 1–100, captured tokens; unsupported shaping/modes error; upstream checks 348 configs). Verify also models wrapped lists and fixed-size aspect constraints (1,164 configs + mutation; auto-size aspect and grid-cell aspect unsupported), hierarchy selectors, phantom modifiers, and relative sizes under auto parents (444 configs + 8-stage mutation; growing feedback, padded relative positions, and constrained auto parents with relative children unsupported).

The primitive spec loads and registers all committed live sources, but registration does not prove behavior—planted regressions must fail original assertions. Scrolling canvas/window geometry and remaining input, device, and style mechanisms need Studio. See [the live CI scope](../../tools/studio/CI.md).

## Live

### World drag evidence

`tests/world_drag.verify.luau` checks session policy, world pivots, snap, callback parity, pending completion, reduced motion, arbitration, and teardown using Verify's block raycasts. Keyboard/gamepad cases dispatch InputActions and do not prove physical input or native selection navigation.

Complete world pointer evidence in Verify requires:

- Camera `ScreenPointToRay` and `WorldToScreenPoint` projection.
- DragDetector recognition and cursor rays for mouse, touch, and gamepad.
- DragDetector `TranslatePlane`, `Custom` response, local permission, and activation distance.
- Keyboard dispatch while a GuiObject is selected, with native activation and focus traversal.
- Touch contact and gamepad dispatch with native selection.

The simulated input backend currently rejects keyboard input while a GuiObject is selected and recognizes `UIDragDetector`, not world `DragDetector`. Facet tests do not polyfill these.

Verify in Studio using the Lab's draggable page (world tile placement): horizontal/tilted planes, camera changes, UI blocking, part occlusion, permission, activation distance, touch contact identity, Enter/A/Escape/B, focus navigation, target activation, pending cancellation, disposal during lift/landing/return, wide/compact layouts, reduced motion, and physical touch/controller checks.

Native geometry, text editing, scrolling, selection, hit testing, and input need live Studio evidence. Record build and device, wait for viewport/CoreGui insets to settle (without hiding later faults), distinguish changing content from unstable layout boxes, and run negative cases. Studio does not prove haptics, thermals, battery, or device memory pressure. See [device verification](device-verification.md).

## Gate

The Verify gate records selection, failure, unsupported work, and deferral; release tier allows no deferrals. Benchmark timing budgets require the reference host (deferred elsewhere); paired CI compares workloads per platform. See [performance](performance.md).

Paired CI also compares retained Luau heap per scene (mounted and post-teardown) in a separate pass after 8 GC witness cycles. Growth fails when median AND every paired round exceed 5% and 64 KiB; missing readings fail. These do not measure process RAM or Roblox engine memory.

See [Contributing](../../CONTRIBUTING.md) for commands. Report baseline failures separately from regressions and state untested behavior.
