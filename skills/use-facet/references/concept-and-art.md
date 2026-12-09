# Concept, art and theme specimen

## Start from the reference

What the user gave decides how much is open. Decide it from the user's
words, not from how finished an image looks.

| The user gave | Do |
| --- | --- |
| A precise reference: a screenshot, a mock, a chosen concept, the look of an existing product | Match it. It is the specification. Write the card from what it shows, and do not put a style of your own in its place. [The target contract](game-themes.md#commit-to-the-visual-target) has the rules. Skip the concept. |
| A conceptual reference: a mood, a genre, a game named as inspiration, a rough sketch | Treat it as a direction, and improve on it. Keep what makes it recognizable. The card then gives it a stronger lead, a clearer hierarchy and a finish that the reference left open. A sketch fixes content and relationships only. |
| No reference | Make one. Write the card, then make the concept, with an image when you can. |

## Make the concept before the build

When the UI direction uses a place, a material or illustration and you have
a way to generate or inspect images, make a concept of the first screen in
its game context before UI implementation and before any second surface.

- **An image tool.** Generate two or three whole-screen compositions of the
  same task and data on one sheet, in the palette and the type of the card.
  Keep game content fixed and vary the interface. Write the prompt from the
  card's quantities. Do not constrain the concept to native shapes or omit
  textures just to avoid making assets unless the brief or environment
  requires it.
- **A drawing script.** Draw the same compositions as flat shapes, type and
  color.
- **The engine alone.** When you can inspect captures, block the first screen
  in with its ground, lead and main action and capture it.

View the concept, revise until the lead and world are strong, and state in
one message which composition you chose and what changed. A quiet tool, a
text-led design and a precise reference skip the concept.

## Read the card off the concept

The chosen concept is the visual target ([target contract](game-themes.md#commit-to-the-visual-target)):
keep its composition, relative scale, type hierarchy, materials and control
shapes. Correct each quantity on the card to what the concept shows: largest
numeral as a share of height, share of the lead, plate edge width, light or
shadow reach, HUD plate count and corners.

## Choose native drawing or image assets

Choose by visible result and task, not by tool availability or first-draft
convenience. Native drawing is complete when it preserves the target's
defining shapes, material detail and character at the sizes where players
use it. Use an image asset when illustration, texture, irregular shape or
authored detail carries the identity and native drawing loses it. Keep text
and interaction live even over image art.

| The concept shows | The build uses |
| --- | --- |
| Flat color, lines, light, gradients and type | The theme: `finish`, the palette and the type roles |
| Drawn material on plates or controls: texture, bevel, shaped or pixel-cut edge | Images in `chrome`, when upload is available; see [three ways to use images](game-themes.md#three-ways-to-use-images) |
| Icons for standard commands and common objects | Facet `icon` names on the control |
| UI illustrations, materials or custom icons | `UI.Image` and theme `icons` from separate UI asset files |
| A game scene or subject shown for context | Supplied game content; its creation remains the game author's choice |

Make each UI image as its own file for its role; do not cut pieces from the
concept sheet. [Art](art.md) has the geometry of each role and
[upload](asset-upload.md) has the route into the place. When there is no
image tool or upload is refused, realize the direction with theme lines,
shadows, glow, gradients and type at the concept's strength and note any
fallback loss.

## Look at the theme alone

When you can view captures, `app.specimen()` mounts one sheet of the theme:
its type roles with a readout, its actions in each state, a field and
records. Capture it beside the concept or reference at the same size and
compare by measure:

- numeral against body text, and against the concept;
- plate edge width and brightness;
- light or shadow reach around a plate;
- control edge inside a plate versus the plate's own edge (the plate leads);
- main action emphasis against peer actions.

Check thumbnails too. Raise values that disappear at thumbnail size; lower
effects that repeat uniformly on every nested part. Repair the theme until
the sheet agrees with the card, then call the `stop` returned by
`app.specimen()`.
