# Factory-options.stickPress

Factory-options.stickPress option values and behavior.

- `stickPress`: a boolean or a readable boolean, `true` by default. A press of
  the left stick (`ButtonL3`) activates the selected Facet control, as ButtonA
  does. It plays the `PressHapticEffect` of the control.
- While a Facet control is selected, the game's own input actions do not get
  `ButtonL3`. Pass a readable that is `false` while `ButtonL3` belongs to the
  game, for example during a race.
- A press can also tilt the stick. When the selection moved less than 0.15
  seconds before the press, Facet selects and activates the control that was
  selected before. A move that the game takes back at once does not count.
- A text field, a RadialMenu, a drag and your own native buttons do not read
  the press, and the game's own actions get it.
- Remove a listener of the game that presses a Facet Button on `ButtonL3`.
  With it, one press activates the Button two times.
