# Device verification

The engine double verifies policy, bindings, and cleanup, not native layout, glyph paint, hit testing, IME, or hardware performance. Use Studio for engine behavior and physical devices for hardware claims. See [verification scope](verification-scope.md).

## Choose cases from independent constraints

Width, height, physical readability, input, and player preferences vary independently; one phone and one desktop preset do not cover them.

Derive contexts from the brief. Phone support includes both orientations unless explicitly restricted; testing only landscape leaves portrait unverified.

For multi-device screens, declare minimum usable width and height per orientation and follow the [minimum-viewport procedure](../../skills/use-facet/references/compact-compositions.md#verify-the-minimum-viewport). Without a stated range, test the smallest phone preset in both orientations plus a notched preset if insets differ. Larger presets do not cover smaller viewports.

Inspect wide, minimum narrow, and minimum short views in the first prototype before adding routes. Record the mounted safe area after insets and scaling. Check full painted button and text bounds (including focus strokes, selection marks, clipping ancestors, and minimum touch targets); a clickable center does not prove fit. Reveal and activate scrolled targets via real input. Recompose overflowing content instead of compressing a fixed stack.

| Context | Evidence to collect |
| --- | --- |
| Wide desktop (pointer, keyboard, gamepad) | Comparison detail, full command routes, task stability across input switches |
| Narrow and short windows | Reachable actions, consequences, and exits; headers do not crowd decisions |
| Touch (both phone orientations) | Thumb reach, movement-control clearance, target spacing, scroll vs. drag |
| High-DPI handheld at holding distance | Text/glyph readability, short-height fit, controller access, on-screen keyboard |
| Television at viewing distance | Focus and text contrast over gameplay, safe edges, full navigation |

Record actual display, viewport, scaling, and input (e.g., ROG Ally). A matching desktop window tests pixels, not physical screen size, grip, or viewing distance; a gamepad profile does not prove TV or handheld readability.

Cross constrained layouts with largest text preference, long localized text, reduced motion, and busy/bright vs. quiet backgrounds. Keep theme, input, and device settings accessible. Environment previews aid comparison but do not prove physical hardware. Check every layout state (opening, confirmation, accepted feedback), and rotate the open task to verify selection, drafts, and exits survive.

## Exercise complete tasks

Start from gameplay and finish the task without hints. Watch entry discovery, state clarity, action choice, feedback, return, hesitation, and recovery.

Use real input for first press after spawn, HUD entry, scrolling, text editing, nested Back, return focus, canceled/rejected work, disabled/removed targets, controller-only settings, and on-screen keyboard reachability. Calling callbacks does not prove these routes.

While open, switch input, viewport, and text size, and disconnect/reconnect the controller. Preserve drafts, identity, and exit; held inputs or layout changes must not activate new targets. Confirm UI input never leaks to gameplay, gameplay input returns on close, and idle surfaces settle.

Test platform shortcuts over full-screen menus for CoreGui overlap. A game may hide a specific conflicting optional CoreGui surface if it preserves and restores its prior state on dispose; never hide all CoreGui by default.

Watch mid-transition frames (forward, Back, interruption, reduced motion) for doubled text, exposed covered pages, clipped paint, and moving targets. Confirm action bounds stay fixed across pending, error, and success feedback at max message length and text scale; replacement commands require a fresh activation.

Maximize the owned Studio window on one monitor and verify its camera viewport; a responding Model Context Protocol (MCP) session with a tiny viewport is not ready.

## Run live cases

Use Verify suites in `tools/studio/live/suites`. Discover commands via CLI:

```sh
lute run tools/facet studio live --help
```

Run a single updated case against an already built place:

```sh
lute run tools/facet studio live classb_collections --studio STUDIO_ID --device none --tag review --cases-from-tree --only fill-column-floors-and-hit-order
```

`--cases-from-tree` updates cases only—rebuild the place when Facet or example modules change. Use `--device keep` to preserve an attached gamepad profile. Fixtures record native bounds, text, and selection separately from assertions; use real device profiles (not fixture sizing) when testing input.

Use Studio MCP user input or the live runner's interactive path (`SelectedObject` does not prove traversal; callbacks do not prove hit testing). For emulated gamepad, use Studio's Controller Emulator keyboard mappings—plain Tab/arrows/Return test keyboard only, and Device Simulator changes preview only. Record the actual received input; an attached virtual controller can stay preferred across desktop/phone previews and need not occupy slot 1.

## Record the result

Record source revision, device, viewport, input, viewing distance, preferences, starting state, action, observed result, errors, and captures. Separate automated assertions, Studio observations, and physical-device checks, and name untested gaps. Recheck repaired and adjacent layouts—late patches do not inherit earlier visual passes. Store reports in artifacts, not dated guides.
