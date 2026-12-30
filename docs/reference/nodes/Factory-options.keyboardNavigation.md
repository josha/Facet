# Factory-options.keyboardNavigation

Factory-options.keyboardNavigation option values and behavior.

- `keyboardNavigation`: `true` (default) binds Tab traversal and Space beside
  Return on a selected Button. `false` binds neither; Return still activates.
  Use `false` when keys belong to the game (see [Selection](Selection.md) and
  [responder](responder.md)).
- `escapeNavigation`: `true` (default) binds Escape to Back and Cancel on
  controls and responders. `false` leaves Escape to the Roblox menu while
  keeping ButtonB and explicit command bindings.
- `stickPress`: a boolean or a readable boolean, `true` by default. A press of
  the left stick (`ButtonL3`) activates the selected Facet control, as ButtonA
  does, and the game does not get that press. A press can also tilt the stick:
  when the selection moved less than 0.15 seconds before the press, Facet
  selects and activates the control that was selected before. Pass a readable
  that is `false` while `ButtonL3` belongs to the game. Text fields, the
  RadialMenu, drag and native buttons of your own do not read it.
- `translator`: a native `Translator` or a readable of one, for example from
  `LocalizationService:GetTranslatorForPlayerAsync(player)`. Facet localizes
  with the Roblox mechanism:
  - A fixed string that a control shows, such as `Close`, `Back` or `Clear`,
    and every string that you pass, is the `Text` of a native label with
    `AutoLocalize` on. The engine translates it from your experience's
    `LocalizationTable` (and its automatic text capture).
  - A string that Facet assembles from values uses
    `Translator:FormatByKey` with the keys below. Add these keys to your
    `LocalizationTable`. Without a translator, or when a key is missing, Facet
    uses the English source.


    | Key | English source |
    |---|---|
    | `Facet.Page` | `Page {current}` |
    | `Facet.PageOf` | `Page {current} of {count}` |
    | `Facet.IndexOf` | `{current} of {count}` |
    | `Facet.StepOf` | `Step {current} of {count} — {label}` |
    | `Facet.RemoveItem` | `Remove {item}` |
    | `Facet.RangeThumb` | `{range} {thumb}` |

  - Assemble your own strings with values in the same way:
    `translator:FormatByKey(key, args)` in a readable. Do not join
    translated parts with `..`: word order changes between languages. Set
    `AutoLocalize = false` on a label that shows a player name or other text
    that players write.
  - Keep the game's English source in one keyed table that builds its
    `LocalizationTable`. Get every player-facing string from a key, fixed
    labels too. Check that each code key exists in the table. Call
    `FormatByKey` in a readable and pass string arguments, such as
    `tostring(count)`. Set `AutoLocalize = false` for already translated text.
    Reuse this translator and source table across task components.
- `buttonGuides`: a boolean or a readable boolean, `true` by default. `false`
  hides every [ButtonGuide](ButtonGuide.reference.md). Bind one player
  settings Toggle to it.
- `suspendGameplay`: `true` makes a NavigationStack with a nonempty path
  suspend gameplay while the stack is on the screen, as every modal surface
  does. A stack that is hidden or detached, such as one that a closed Sheet
  still owns, holds nothing. While any of them is open,
  `GuiService.TouchControlsEnabled` is off and the environment's
  `gameplaySuspended` is true. A RadialMenu hides touch controls but does
  not suspend gameplay. The last to close restores `TouchControlsEnabled`,
  or `true` if the game set it while it was off. See
  [Tasks.pages](Tasks.pages.md).
- `services`, `guiService`, `userInputService` and `types`: native dependencies.
- `inputParent` and `overlayParent`: placement targets. Presented controls
  mount inside `overlayParent` when you set it. They measure its live bounds
  for placement and size, including color and date pickers, menus, dialogs,
  sheets, popovers, callouts and help plates.
- Input root. In a running client (`Players.LocalPlayer` exists), Facet places
  its input contexts in `ReplicatedStorage.FacetInput`, created on first use.
  Outside the Player, contexts stay local under Server Authority; inside it,
  the server logs "Unknown action". `inputParent` wins outside the Player.
  Without `LocalPlayer`, control actions use `inputParent` or their ScreenGui,
  and selection contexts use `inputParent`. CameraRig uses `FacetInput` in a
  running client, else its `inputRoot`. Do not move or destroy `FacetInput`.
