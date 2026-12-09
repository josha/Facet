# Concept, art and theme specimen

## Start from the reference

What the user gave decides how much is open. Decide it from the user's
words, not from how finished an image looks.

| The user gave | Do |
| --- | --- |
| A precise reference: a screenshot, a mock, a chosen concept, the look of an existing product | Match it. It is the specification. Write the card from what it shows, and do not put a style of your own in its place. [The target contract](game-themes.md#commit-to-the-visual-target) has the rules. Skip the concept. |
| A conceptual reference: a mood, a genre, a game named as inspiration, a rough sketch | Treat it as a direction, and improve on it. Keep what makes it recognizable. The card then gives it a stronger lead, a clearer hierarchy and a finish that the reference left open. A sketch fixes content and relationships only. |
| No reference | Make one. Write the card, then make the concept, with an image when you can. |

## Write the card

Write this card before any other code, as a comment at the head of the
module that defines the theme. It stays in the source there, and you meet it
at every edit. Keep it to about ten lines. Each line names something that a
player can see, not a mood.

| Line | Decide |
| --- | --- |
| Premise | Where the player is and what they do there, in one concrete sentence taken from the brief. It adds no game systems. |
| Lead | The content or supplied game subject that leads the task, and its share of the view. Preserve the game view when it leads play. |
| Ground | The supplied game view, or a UI material or color field when the task needs a covering surface. |
| Palette | Five to seven colors by role, with values: ground, surface, ink, action, selection, and one or two colors from the world. |
| Type | A display family and a reading family, plus numerals when numbers decide. Choose from [fonts that load](finish.md#type). |
| Shape and edge | The corner, the edge and the depth that every surface shares. |
| Controls | What a choice and the main action are made of in this world. |
| Signature | One detail that a player would describe to a friend. |
| Response | What visibly happens when the player commits. |

Then make three checks.

- **Write quantities, not adjectives.** A line that states a size, a width,
  a strength or a share has a number: the lead takes 60 percent of the
  height, the largest numeral is an eighth of the screen height, the edge is
  3 px, the light reaches 20 px, the HUD has four plates. *Restrained*,
  *subtle*, *clean*, *minimal*, *sparse* and *compact* are how the neutral
  theme is described, and a card that uses them asks for it. Use them only
  when the brief asks for a quiet product.
- **Keep the recognizable, replace the reflex.** A player should name the
  genre from a thumbnail, so keep the conventions that carry recognition.
  The other first answers are usually genre defaults. Replace at least two of
  them with a choice that only this premise would produce. Two games in one
  genre must not get the same card.
- **Count the departures.** Mark each line that differs from the neutral
  theme. With fewer than five marks, the card describes the neutral theme
  with a new accent color. Revise it before building.

The card also fits a professional tool, a text-led game or an explicitly
minimal brief. Its answers are quiet there: the lead is the content, the
ground is a plain surface, and the signature can be a type relationship or a
state treatment. Name the product family that the user already knows and keep
its conventions. Polish then comes from [hierarchy, rhythm, density and
states](finish.md#quiet-interfaces), not from decoration.

## Make the concept before the build

When the UI direction uses a place, a material or illustration, the first
picture of the UI work is a concept of the first screen in its game context.
It comes before UI implementation and before any second surface. The
card is only words, and a build shows a weak composition after the routes
exist, when it costs most to change.

Make the concept with the best means that you have. Look at your tool list
before you say that a means is missing.

- **An image tool.** Generate two or three whole-screen compositions of the
  same task and data on one sheet, in the palette and the type of the card.
  Keep game content fixed and vary the interface. Write the prompt from the
  card's quantities. A prompt that asks for
  restraint gets it. Do not constrain the concept to native shapes or omit
  textures just to avoid making assets. Such a constraint needs a reason in
  the brief, the visual direction or the delivery environment.
- **A drawing script.** Draw the same compositions as flat shapes, type and
  color.
- **The engine alone.** Block the screen in. Mount the ground, the lead at
  its size and the main action with fixed sample data, in the palette and
  the type of the card, and capture it. It has no game logic and no second
  surface.

View the concept. Change the composition until the lead and the world are
strong, then say in one message which composition you chose and what you
changed. Keep it: [know when it is done](screen-craft.md#know-when-it-is-done)
puts it beside the first screen that you build. A quiet tool, a text-led
design and a precise reference skip the concept.

The card and the concept are internal decisions, not user approval steps.

## Read the card off the concept

The concept that you chose is now the target. It has the commitment of
[a concept that the agent chose](game-themes.md#commit-to-the-visual-target):
keep its composition, its relative scale, its type hierarchy, its materials
and the shapes of its controls. You chose it because it was stronger than
the words before it, so where the two differ the concept is right.

Go through the card and correct each quantity to what the concept shows.
Measure against the screen: the height of the largest numeral as a share of
the screen height, the share that the lead takes, the width of a plate's
edge, how far the light or the shadow of a plate reaches, how many plates
the HUD has and which corner each one is in. A line that still has an
adjective where the concept shows a size is not finished.

Then decide, for each line, what draws it in the build.

## Choose native drawing or image assets

For UI assets within the scope above, choose by the visible result and the
task, not by tool availability or the ease of the first implementation.
Native drawing is a complete solution when
it preserves the target's defining shapes, material detail and visual
character at the sizes where people use it. Flat graphic work, live text,
diagrams and quiet tools often meet this condition without image assets.
An image tool being available does not require decorative art.

Use an image asset when illustration, texture, irregular shape or authored
detail carries the identity and the native version loses it. Consider resize
quality, readable states, loading cost and supported devices for either
choice. Keep text and interaction live even when their surrounding art is an
image. A mixed solution is often appropriate.

When the choice is uncertain, build one representative treatment at its
intended size and compare it with the target before repeating it. If native
drawing loses a defining quality, try an image treatment when the tools and
permissions allow it, then compare both in the screen. Keep the treatment
that serves the target and remains usable. Point to the capture and name the
qualities it preserves or loses. Fewer files, a working button or a matching
palette alone do not justify a native substitute. If an asset route is
blocked, report the constraint and the visual loss as a fallback.

| The concept shows | The build uses |
| --- | --- |
| Flat color, lines, light, gradients and type | The theme: `finish`, the palette and the type roles |
| A drawn material on plates or controls: a texture, a bevel, a shaped or pixel-cut edge | Images in `chrome`, when you can make and upload them; see [three ways to use images](game-themes.md#three-ways-to-use-images) |
| Icons for standard commands and common objects | The Facet `icon` names on the control |
| UI illustrations, materials or other icons | `UI.Image` and theme `icons` from separate UI asset files |
| A game scene or subject shown for context | Supplied game content; its creation and rendering remain the game author's choice |

Make each UI image as its own file for its role; do not cut pieces from the
concept sheet. [Art](art.md) has the geometry of each role and
[upload](asset-upload.md) has the route into the place. When
there is no image tool, or the upload is refused, write that line again in
terms that the engine draws (a line, a shadow, a glow, a gradient, a font),
at the strength that the concept shows, and say in one message what the
direction lost.

## Build the theme from the card

The theme is the card in values. Each line of the card has one place in the
definition, and a line with no value there is not in the product.

| Card line | Theme value |
| --- | --- |
| Palette | `style.themes[n].colors` and `extra`, by role |
| Type | `metrics.typography`: a size and a family for `title`, `heading`, `numeral`, `strong`, `label`, `body` and `caption` |
| Shape and edge | `metrics.radii`, and `finish`: the width and the color of the edge, and the lift, the glow and the sheen of the plate |
| Controls | `finish.edge.controls` and `finish.depth.controls` (a shadow in a shade of each fill), or art in `chrome` when images were made |
| A second kind of panel, such as rows | `finish.plates` and `plate` on the Card or the panel stack; see `Themes.plates` |
| Signature and response | `chrome.focus`, `metrics.motion` and the effect controls |

Theme metrics are numbers only in `strokes`, `radii`, `iconSizes`,
`targetSizes` and every `metrics.controls` family: the ten-foot and
resolution derives multiply them, and `themes.define` rejects any other value.
Keep an image id or a name a control needs in your own module.

State `finish` in every theme. Its values come from the card as the concept
corrected it, not from a sample theme. A mail client states a hairline and
zeros, and stays plain. A neon racing game states a bright edge, a wide glow
and a sheen. A game with drawn plates states zeros and puts its art in
`chrome`. [Finish](finish.md#edge-and-depth) has the values.

Start each value at the strength that the concept shows: not under it, and
not over it. [Finish](finish.md#what-a-value-looks-like) has
sample measures, such as a glow that did not show in a capture under about
8 px on a dark ground. They are examples from one ground and one scale, so
the capture of your own sheet decides. A value that is too weak never shows
as a fault, and the screens stay plain; that is the common miss. A value
that is too strong shows in the first capture.

Strength follows the hierarchy of the concept, not the number of parts.
Where the concept has a bright edge or a light, keep it for the plate that
leads. The controls inside it take a quieter edge or none, and the main
action leads its column by fill and size, not by one more border. Equal
bright borders on every nested control erase the hierarchy: the eye finds
no lead, and the main action is one outline among many. A concept that
draws one line on every part, as an inked or outlined style does, keeps
that line, and its fill and size carry the lead. A visible effect is not a
merit by itself. An effect earns its place when the concept shows it at
that level.

Read `report.errors` and `report.advice` from `Facet.themes.define`. The
advice names a type scale that is flat, a finish that is not stated and a
glow that will not show.

## Look at the theme alone

`app.specimen()` mounts one sheet of the theme: its type roles with a
readout, its actions in each state, a field and records. Capture it and put
it beside the concept, or beside the reference, at the same size. Compare
by measure, not by name:

- the numeral against the body text, and against the same pair in the
  concept;
- the edge of a plate: its width and how bright it is;
- the light or the shadow around a plate: how far it reaches;
- the edge of a control inside a plate against the edge of the plate: the
  plate's is the stronger, as far as the concept shows;
- the main action against the other actions in its column.

Then view both as thumbnails. What the concept still shows at that size,
the sheet shows too, and what leads in the concept leads on the sheet. A
value that the card states and the capture does not show is not in the
product: raise it, or state zero and take the line off the card. A value
that shows on every part alike is not a hierarchy: lower it on the nested
parts. A quiet direction passes this check with zeros and a clear type
scale.

Repair the theme until the two agree, and say in one message what you
measured and what you changed. A sheet that needed no change was usually
not compared. Then call the `stop` that the specimen returned. A flat sheet
gives flat screens, and this is the cheapest moment to see it.
