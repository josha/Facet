# Native input

Roblox owns selection, editing and input routing. Facet supplies control policy.
Use the [input design chapter](../../skills/use-facet/references/game-ui/INPUT_FOCUS_AND_ACCESS.md)
for player-facing decisions and [focus API](../reference/nodes/Focus-and-command-scopes.md)
for exact contracts.

A passive HUD needs an explicit entry into gamepad navigation. Controls use
native selection stops and preserve logical focus through collection recycling.
Do not require every row to remain mounted to support traversal.
Composition is already passive: the movement stick and D-pad stay with
gameplay. Give HUD tasks explicit game actions that open their task surfaces.

Native selection is spatial. Layout, overlapping selectable parents and nested
scrolling can change which target wins. Test actual directional input instead
of inferring reachability from a screenshot or a list of Selectable objects.
GuiService.SelectedObject and input-context behavior are engine facts; a custom
focus graph is not a substitute.

Modal controls trap selection, choose an enabled initial target, own Back and
restore the previous selection when it still exists. A Sheet's initial target
is its `initialFocus`, else its first content control, and its Close only when
nothing else can be acted on; a Dialog starts on its cancel action. GuiButton.Modal affects
mouse locking; it is not a focus trap. Do not bind reserved Escape or gamepad
Start. A game suppresses its own commands with the two readables in
[UI versus gameplay input](#ui-versus-gameplay-input).

TextInput leaves IME, caret and text selection to the engine. Facet owns
validation, bounds, change, commit and cancel policy. External model writes
must not be mistaken for user editing.

## UI versus gameplay input

Facet sinks the input of its own controls. It does not know the commands of
your game, so the game hands them over. One rule covers every case:

- Give each gameplay `InputContext` to `UI.gameplayInput`. Facet turns it off
  while UI owns input and gives it back afterward.
- For input that is not an `InputContext`, give `UI.gameplayInput` a function,
  or read `UI.environment().ownsInput` at the start of the handler.
- To pause the game itself, such as a timer or a turn, read
  `UI.environment().gameplaySuspended`.

```luau
local function Hud(UI, driving: InputContext, inKart)
	UI.gameplayInput(driving, { enabled = inKart })
	return UI.Composition "Hud" {}
end
```

`driving.Enabled` is now `inKart and not ownsInput`. Do not write `Enabled`
from your own watch: a watch stops with its owner and can leave the context
off. The helper restores the context when its owner ends, and when that
happens under an open surface it waits until the surface closes.
[gameplayInput](../reference/nodes/gameplayInput.md) owns the contract.

| Readable | True while | It is for |
|---|---|---|
| `ownsInput` | A modal surface is open (Dialog, Alert, Sheet, Popover, Menu, RadialMenu and the other modal surfaces), a NavigationStack page holds gameplay with `suspendGameplay`, or a Facet text field has focus. It stays true until the input that closed the surface is released. | Ignoring gameplay input: movement, camera, ability keys and world clicks. `UI.gameplayInput` reads it for you. |
| `gameplaySuspended` | A modal surface other than a RadialMenu is open, or a NavigationStack page holds gameplay with `suspendGameplay`. | Pausing or holding the game itself. |

A RadialMenu and a focused text field own input and do not suspend gameplay:
the world continues while the player chooses or types.

`ownsInput` does not turn false inside the press that closes a surface. A
key, a button or a touch that went down while UI owned input stays owned until
it goes up, so the Back press that closes a Dialog, or the click or Enter that
ends text editing, cannot also fire a gameplay action. A release that closes a
surface is owned to the end of that frame. If the engine never reports the
end of an input, the value turns false after one second.

- All controls that share one `GuiService` share one answer, so a second
  `Facet.controls` call or a second mount reads the same value.
- A text field that is not a Facet control, such as the Roblox chat, does not
  change it. For those fields, read `UserInputService.TextBoxFocused` and
  `TextBoxFocusReleased`.
- Without a `GuiService` (a headless mount that gives none), both stay false.
  Without a `RunService` and a `UserInputService`, `ownsInput` turns false at
  once when the last surface closes.

World-fixed UI is a flat SurfaceGui. World anchors do not establish a new
three-dimensional input system. See
[native targets](../reference/nodes/Native-targets-and-boundaries.md).

Run relevant live cases using [device verification](device-verification.md).
Tests retain engine regressions; this guide does not maintain a history of
individual probe observations.
