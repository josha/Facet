# Native input

Roblox owns selection, editing, and input routing; Facet supplies control policy. See the [input design chapter](../../skills/use-facet/references/game-ui/INPUT_FOCUS_AND_ACCESS.md) for UX decisions and [focus API](../reference/nodes/Focus-and-command-scopes.md) for contracts.

Passive HUDs need explicit gamepad entry. Controls use native selection stops and preserve logical focus across collection recycling without keeping every row mounted. `Composition` is passive (movement stick and D-pad stay with gameplay); bind explicit game actions to open HUD surfaces.

Native selection is spatial—layout, overlapping selectable parents, and nested scrolling change winners. Test directional input live rather than inferring reachability. `GuiService.SelectedObject` and input contexts are engine facts; do not build a custom focus graph.

Modal controls trap selection, pick an enabled initial target, own Back, and restore prior selection if present. `Sheet` focuses `initialFocus`, else the first content control, else Close; `Dialog` focuses cancel. `GuiButton.Modal` only affects mouse lock, not focus trapping. Never bind reserved Escape or gamepad Start. Suppress game commands via [UI versus gameplay input](#ui-versus-gameplay-input).

`TextInput` leaves IME, caret, and text selection to Roblox; Facet owns validation, bounds, change, commit, and cancel. External model writes are not user edits.

## UI versus gameplay input

Facet sinks input for its own controls; games hand over gameplay commands with one rule:

- Pass each gameplay `InputContext` to `UI.gameplayInput`; Facet disables it while UI owns input and restores it afterward.
- For non-`InputContext` input, pass a function to `UI.gameplayInput` or check `UI.environment().ownsInput` at handler entry.
- To pause game timers or turns, read `UI.environment().gameplaySuspended`.

```luau
local function Hud(UI, driving: InputContext, inKart)
	UI.gameplayInput(driving, { enabled = inKart })
	return UI.Composition "Hud" {}
end
```

`driving.Enabled` becomes `inKart and not ownsInput`. Do not write `Enabled` from your own watch (a stopped owner could leave it disabled). `UI.gameplayInput` restores the context on owner teardown, waiting if a surface is still open. See [gameplayInput](../reference/nodes/gameplayInput.md).

| Readable | True while | Use for |
| --- | --- | --- |
| `ownsInput` | Any modal surface is open (Dialog, Alert, Sheet, Popover, Menu, RadialMenu, etc.), a NavigationStack page sets `suspendGameplay`, or a Facet text field has focus. Stays true until the closing input releases. | Ignoring movement, camera, ability keys, and world clicks (`UI.gameplayInput` reads this). |
| `gameplaySuspended` | Any modal other than RadialMenu is open, or a NavigationStack page sets `suspendGameplay`. | Pausing or holding the game simulation. |

RadialMenu and focused text fields own input without suspending gameplay.

`ownsInput` stays true until the closing key, button, or touch releases (preventing Back, click, or Enter from leaking into gameplay). A closing release stays owned until frame end; if the engine never reports release, `ownsInput` clears after 1 second.

- Controls sharing one `GuiService` share one answer across mounts and `Facet.controls` calls.
- Non-Facet text fields (e.g., Roblox chat) do not affect it; observe `UserInputService.TextBoxFocused` and `TextBoxFocusReleased`.
- Without `GuiService` (headless), both stay false. Without `RunService` and `UserInputService`, `ownsInput` clears immediately when the last surface closes.

World-fixed UI is a flat SurfaceGui, not a 3D input system. See [native targets](../reference/nodes/Native-targets-and-boundaries.md). Run live checks with [device verification](device-verification.md).
