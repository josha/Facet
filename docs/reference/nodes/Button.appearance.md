# Button.appearance

Button.appearance option values and behavior.

- `appearance`, `role`, `selected`, `name`, `hint` and `pop`. `appearance` is
  `standard`, `emphasis`, `soft`, `utility`, `link`, `inverse` or `bare`. `inverse` is a
  light plate on a dark theme, and a dark plate on a light theme. It uses the
  `inverseSurface` and `onInverse` colors of the palette. Without them it uses
  `contentStrong` with `surface` text. The button has the
  `facet-appearance-inverse` tag. A `bare` Button is its
  children: an object in a scene, such as a card, a jar or a tool, with one
  semantic target. It has no plate, no theme art, no padding and no minimum
  size of its own, so it has the size of its face. Give it a `name`. Facet
  still draws focus, and on touch the hit target keeps the minimum size while
  the face keeps its own. Set `appearance = "bare"` when you build the Button;
  it is not a bound value. A `utility` or `link` Button has no plate:
  a theme's `control` chrome art paints only the other appearances. A Button
  whose `BackgroundTransparency` is 1 has no plate art either, so a
  transparent hit target never covers the content beneath it. A bound
  `nil` appearance restores `standard`. Over gameplay, use `standard` or
  `emphasis`: `soft` is a translucent accent wash and `utility` and `link` have
  no plate, so over a bright scene they read as disabled.
  A destructive or `emphasis` Button keeps its role on skinned art. When the
  label (`onDanger` or `onAccent`) is lighter than the fill (`danger` or
  `accent`), the art is tinted with the fill. When `onAccent` is darker than
  `accent` in any palette and the `control` slot has `selected` art, every
  `emphasis` plate uses selected art as the fallback for the first eligible
  layer, with an `onSelected` label (Pixel Quest, Fantasy Ornate, Fantasy
  Parchment). Explicit hover, pressed and disabled art takes priority.
  Only a package without selected art falls back to the flat fill, so the
  label always meets its palette contrast. Skin images have the
  `facet-skin-art` tag.
- `controlSize`: `xsmall`, `compact`, `regular` or `large`. `xsmall` is one
  step below `compact` unless the theme package declares
  `metrics.controlSizes.xsmall`. With the neutral values it is 28 pixels high,
  with a `paddingX` of 4 and an `iconSize` of 12. On touch, a Button with a
  smaller step keeps a target of `targetSizes.minimum` (44 pixels in the
  neutral package). A Button with text grows its plate. A Button with no text
  keeps its plate and gets a larger hit target. See
  [touch targets](Button.target.md). With a mouse an `xsmall` button stays a
  28 pixel target. Use `xsmall` for dense pointer rows. A named step adds the `facet-size-<step>` tag. The theme
  StyleSheet then sets the left and right padding to
  `controlSizes.<step>.paddingX`. Without `controlSize`, the button has no
  size tag and keeps the padding of 12. On skinned `control` art, the art's
  carve (`chrome.control.contentInsets`) is added to that padding on each
  side, so the label and a Menu or Picker disclosure icon sit inside the
  frame. A framed TextInput adds the `field` carve the same way.
- `target`: `hit` (the default), `thumb` or `inline`. See
  [touch targets](Button.target.md).
- `textSize`: a type role (`caption`, `label`, `body`, `heading`, `title`,
  `control`, `strong` or `numeral`) or a number of pixels, or a readable of
  one. A role adds the `facet-type-<role>` tag to the label, and a number sets
  `TextSize`. It reaches the label of a plain text button and the `Title` label
  next to an icon. When a readable is empty, the label uses its default size,
  the `control` role.
