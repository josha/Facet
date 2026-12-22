### gameplayInput

<!-- aliases: gameplayInput | gameplayinput | gameplay input | ownsInput -->

`UI.gameplayInput(target, options?) -> { enabled, dispose }` hands gameplay
input to Facet. Facet turns it off while UI owns input and gives it back
afterward. Call it in a component or a Compose owner. It creates no Instances.

| Argument | Meaning |
|---|---|
| `target` | An `InputContext`, a list of them, or a function `(enabled: boolean) -> ()` for input that is not an `InputContext`. |
| `options.enabled` | The game's own condition: a boolean, a readable or a function of `use`. With it, the target is `enabled and not ownsInput` at all times. |

Without `options.enabled`, Facet keeps the game's own writes:

- When UI takes input, Facet reads the `Enabled` of each context, then sets
  it to `false`. When UI gives input back, Facet writes the value that it
  read. A function gets `false`, then `true`.
- While UI does not own input, Facet writes nothing, so the game can change
  `Enabled` itself.

`enabled` is a readable boolean: true while the game may act on the input.
`dispose()` ends the binding early. The owner that makes the binding also
disposes it.

The binding always restores the input:

- When its owner ends while UI does not own input, the target keeps its
  current state.
- When its owner ends while UI owns input, such as a HUD that unmounts under
  an open Dialog, the target stays off until UI gives input back. Facet then
  restores it. This also occurs when the app or the runtime is disposed.
- A context that was destroyed in the meantime is skipped.

UI owns input as [UI versus gameplay input](../../guide/input.md#ui-versus-gameplay-input)
describes: a modal surface, a RadialMenu, a NavigationStack page with
`suspendGameplay` or a focused Facet text field, until the input that closed
it is released.

```luau
local function Hud(UI, driving: InputContext, inKart, setCameraDrag: (boolean) -> ())
	UI.gameplayInput(driving, { enabled = inKart })
	UI.gameplayInput(setCameraDrag)
	return UI.Composition "Hud" {}
end
```

An unknown option, a target of another type, an empty list and a call with
no owner are errors. Without a `GuiService`, UI never owns input and the
binding only applies `options.enabled`.

Back to [environment](environment.environment.md).
