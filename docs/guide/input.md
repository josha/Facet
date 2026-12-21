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
your game, so the game gates them. `UI.environment()` gives two readable
booleans for this, and each answers a different question.

| Readable | True while | Use it to |
|---|---|---|
| `ownsInput` | A modal surface is open (Dialog, Alert, Sheet, Popover, Menu, RadialMenu and the other modal surfaces), a NavigationStack page holds gameplay with `suspendGameplay`, or a Facet text field has focus. | Ignore gameplay input: movement, camera, ability keys and world clicks. |
| `gameplaySuspended` | A modal surface other than a RadialMenu is open, or a NavigationStack page holds gameplay with `suspendGameplay`. | Pause or hold the game itself, such as a timer or a turn. |

A RadialMenu and a focused text field own input and do not suspend gameplay:
the world continues while the player chooses or types. `ownsInput` is thus
true in every state where `gameplaySuspended` is true.

Derive the `Enabled` property of each gameplay `InputContext` from `ownsInput`.
Do not poll it in each handler:

```luau
local function GameplayInput(UI, context: InputContext)
	local env = UI.environment()
	Compose.watch(function(use)
		context.Enabled = not use(env.ownsInput)
	end)
end
```

- Call `UI.environment()` in a component or a Compose owner, one time. The
  readables stop with that owner.
- All controls that share one `GuiService` share one answer, so a second
  `Facet.controls` call or a second mount reads the same value.
- A surface changes the value when it claims the modal layer and when it
  releases it, as for `gameplaySuspended`. A text field changes it on
  `Focused` and `FocusLost`, and when it leaves the tree with focus.
- A text field that is not a Facet control, such as the Roblox chat, does not
  change it. For those fields, read `UserInputService.TextBoxFocused` and
  `TextBoxFocusReleased`.
- Without a `GuiService` (a headless mount that gives none), both stay false.

The [environment](../reference/nodes/environment.environment.md) node lists
both fields with the other engine facts.

World-fixed UI is a flat SurfaceGui. World anchors do not establish a new
three-dimensional input system. See
[native targets](../reference/nodes/Native-targets-and-boundaries.md).

Run relevant live cases using [device verification](device-verification.md).
Tests retain engine regressions; this guide does not maintain a history of
individual probe observations.
