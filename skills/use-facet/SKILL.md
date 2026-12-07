---
name: use-facet
description: Design, build and refine Roblox game UI and Studio plugin interfaces with Facet, including touch, pointer and controller use. Load it before you build or change any Facet UI, a game HUD or a small edit included.
---

# Use Facet

**Design the interface first, then choose the controls that realize it.**

Facet supplies behavior: input, focus, navigation, adaptive layout and state
paint. The product supplies character through one authored theme and its own
composition. Aim for one build that looks like this product and works on a
phone, a desktop and a television.

## UI scope

Facet owns the interface. Facet draws a standard set of icons in the theme
color at every size (node `Icons.names`): settings, close, back, menu, bag,
coin, gem, trophy, star, heart, lock, timer and others. Use those names
before you make icon art. Generate art for UI roles that the set does not
cover, such as a game-specific icon, control surfaces, textures and selection
marks. The game-building agent owns the
world, environments, characters, vehicles and their rendering. Use the game
content it supplies; displaying that content in an `Image` or `Stage` does
not make its creation a Facet task. A game scene used as a background remains
a game-art decision, even when the same agent also builds the UI.

Show the supplied game view or a clearly marked stand-in behind a UI concept.
That context is not an instruction to generate replacement game art, and it
does not become part of the UI's visual-target commitment. Keep a gameplay
HUD transparent to the world unless the game brief explicitly calls for a
covering surface. Abstract UI backgrounds and control materials remain UI art.

## Size the work

| Request | Route |
| --- | --- |
| A small edit to an established interface | Reuse its decisions and check the affected states. Go to [Find the implementation route](#find-the-implementation-route). |
| A new interface or a visual redesign | Steps 1 to 5 below. Finish steps 1 to 4 on one screen before you build a second screen. |
| A new interface with a reference from the user | [Step 1](#start-from-the-reference) says how much the reference fixes. Then do steps 2 to 5. |
| A game that already has an interface: replace it with Facet, improve it, or add a screen | The game is the reference. [An existing game](#an-existing-game) says how much of its look is fixed. Then do steps 2 to 5, one screen at a time. |
| UI for an open game brief, and image generation is available or the user asks to explore concepts | Do step 1 with UI concept art over the game's supplied context; see [rendered alternatives](references/game-themes.md#resolve-the-whole-composition). Then do steps 2 to 5. |
| A wireframe, a functional spike or a tool in its host's style | Stop at the stated scope. Keep the host's conventions. |

Identify the user's decision, the accepted outcome and the return path.
Preserve the brief, existing behavior, art direction and working routes.

Roblox runs on phones, tablets, desktops and consoles. Unless the brief or the
existing product restricts it, support touch, pointer and gamepad, and both
phone orientations. A Studio plugin supports only its host. Report the sizes
and inputs that you tested; a limited test is not general coverage.

This file is the workflow. Read [runtime essentials](references/runtime.md)
before the first code. Read each other page at the step that names it, and
search for a section before you read a whole page. Everything that you read
stays in context for the rest of the work.

The first screen settles the theme, the parts and the fit, and every later
screen copies them. A fault that stays in the first screen is repeated in
each one. Steps 1 to 4 are one screen of work, not a polish pass for the end,
and a theme definition alone does not complete them. In a product with many
screens, the number of screens that work is easy to count and the finish of
the first one is not. [Step 2](#know-when-it-is-done) gives it three tests
that you can count.

## 1. Settle the concept, then the theme

The order of the whole work is: the concept, the measured card, the theme
on one sheet, the first playable screen, the remaining routes. This step is
the first three. A first card in words steers the concept, and the measured
card is that card corrected to what the concept shows.
[Step 2](#2-build-the-first-screen) builds the first playable screen with
the theme, and [step 5](#5-build-the-other-screens) builds the remaining
routes from it. Each part ends with something that you can look at. No
screen is built before the theme has been seen alone.

An established interface, a quiet tool in its host's style and a small edit
keep their existing decisions: they have no concept to make, and they start
at the screen. A precise reference skips the concept and is measured as one.
[A game that already has an interface](#an-existing-game) is such a
reference: its own look is the target.

### Start from the reference

What the user gave decides how much is open. Decide it from the user's
words, not from how finished an image looks.

| The user gave | Do |
| --- | --- |
| A precise reference: a screenshot, a mock, a chosen concept, the look of an existing product | Match it. It is the specification. Write the card from what it shows, and do not put a style of your own in its place. [The target contract](references/game-themes.md#commit-to-the-visual-target) has the rules. Skip the concept. |
| A conceptual reference: a mood, a genre, a game named as inspiration, a rough sketch | Treat it as a direction, and improve on it. Keep what makes it recognizable. The card then gives it a stronger lead, a clearer hierarchy and a finish that the reference left open. A sketch fixes content and relationships only. |
| No reference | Make one. Write the card, then make the concept, with an image when you can. |

### An existing game

A game that already has an interface has a look, and its players know it.
Read the game before you design: capture each screen that you will touch
and the world behind it, and write the card from what the captures show:
the palette by role, the type, the corner and the edge, what a control is
made of, and how a selection and a disabled control show. Reuse the images
that the game already has. This card is measured from the game, as
[a precise reference](#read-the-card-off-the-concept) is; there is no
concept to make unless the user asks for a new look.

What the user asked decides how much is open. The user's own instruction
comes first: "keep the colors, change the layout" fixes the colors and
opens the layout.

| The user asked | The existing look is | Do |
| --- | --- | --- |
| To replace, convert, port or rebuild the interface with Facet | The specification | Match it: the same screens, the same places, the same look of each control and the same words. Facet changes how the interface is built and adds what it lacked, such as focus, a controller route, safe areas and a phone form. A visible difference needs a fault in the old screen that it repairs, or the user's word. Name each one. |
| To improve, polish, clean up or modernize the interface | The direction | Keep what makes the game recognizable: its palette, the character of its type, the material of its controls, its icons and its world. Improve the hierarchy, the fit, the states and the finish inside that language. A player of the old interface knows the new one as the same game. Do not bring an art direction of your own. |
| For a new look, or a look that the user describes | Background | Follow the user's direction through the steps below. Keep the routes, the words and the behavior that players know. |
| To add a screen | Established | Use the game's theme and parts. When the game has no Facet theme yet, build one from this card first, so the new screen matches its neighbors. |

Put a capture of the old screen beside the new one at the same size, on a
desktop and on a phone. For a replacement, the two match apart from the
differences that you named. For an improvement, say in one message what
you kept and what you changed, and why each change is better for the
player. When the old screens disagree with each other, follow the one that
players see most and say which.

Replace one screen at a time, and keep the game working after each one:
the same data, the same remotes and the same results. Remove an old screen
when the new one covers its routes.

### Write the card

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
| Type | A display family and a reading family, plus numerals when numbers decide. Choose from [fonts that load](references/finish.md#type). |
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
states](references/finish.md#quiet-interfaces), not from decoration.

### Make the concept before the build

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
changed. Keep it: [step 2](#know-when-it-is-done) puts it beside the first
screen that you build. A quiet tool, a text-led design and a precise
reference skip the concept.

The card and the concept are internal decisions, not user approval steps.

### Read the card off the concept

The concept that you chose is now the target. It has the commitment of
[a concept that the agent chose](references/game-themes.md#commit-to-the-visual-target):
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

### Choose native drawing or image assets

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
| A drawn material on plates or controls: a texture, a bevel, a shaped or pixel-cut edge | Images in `chrome`, when you can make and upload them; see [three ways to use images](references/game-themes.md#three-ways-to-use-images) |
| Icons for standard commands and common objects | The Facet `icon` names on the control |
| UI illustrations, materials or other icons | `UI.Image` and theme `icons` from separate UI asset files |
| A game scene or subject shown for context | Supplied game content; its creation and rendering remain the game author's choice |

Make each UI image as its own file for its role; do not cut pieces from the
concept sheet. [Art](references/art.md) has the geometry of each role and
[upload](references/asset-upload.md) has the route into the place. When
there is no image tool, or the upload is refused, write that line again in
terms that the engine draws (a line, a shadow, a glow, a gradient, a font),
at the strength that the concept shows, and say in one message what the
direction lost.

### Build the theme from the card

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
`chrome`. [Finish](references/finish.md#edge-and-depth) has the values.

Start each value at the strength that the concept shows: not under it, and
not over it. [Finish](references/finish.md#what-a-value-looks-like) has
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

### Look at the theme alone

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

## 2. Build the first screen

Mount one real task with the authored theme, representative data, live labels
and real controls. Make it playable: the player enters it with normal input,
its main action has its real effect, and the player returns. Do not build
every route with neutral panels and theme them later.

**Choose the screen.** Take the screen that the player sees most. When play
continues behind the interface, the world is the ground and the lead, and the
first screen is the view of play with its HUD. A sheet that opens over play
does not stand in for it. A product that also has destinations that replace
play, such as a shop or an editor, has a second kind of ground. Finish one
such destination in the same way, after the view of play, before you build
the others.

**Give it an owner.** A surface that opens and closes needs a Facet presenter.
One screen with no navigation needs only `UI.Screen`.

| The player | Owner | Start from |
| --- | --- | --- |
| Watches or acts while play continues | `Composition` with `Region`s | Node `Tasks.hud` |
| Enters a destination that replaces play | A `NavigationStack` destination that holds a `Screen` | Node `Tasks.pages` |
| Completes a short task over play | `Sheet` or `Dialog` | Nodes `Tasks.sheet` and `Tasks.confirm` |
| Switches between peer tasks, or goes deeper and returns | `TabView`; a `NavigationStack` inside the surface | [Game screens](references/game-screens.md) |

The owner moves the selection to the first usable control when the surface
opens, and it skips disabled and hidden controls. It returns the selection to
the opener when the surface closes, and it routes Back and gamepad B. In an
app made with `Facet.app({ suspendGameplay = true })` it also turns off the
game's input and the touch controls while the surface is open. A cell that swaps one `Screen` for
another through `C.show` or `C.switch` is not an owner: the selection is not
moved in or returned, Back has no route and play is not suspended. Do not
repair that with a search through the descendants for a button to select:
the search finds disabled and covered controls. Present the surface through
its owner. Set `GuiService.SelectedObject` yourself only
on a named control whose state you know; [runtime essentials](references/runtime.md#input)
has the case. The owner decides behavior, not appearance: its node shows a
structure, and the composition stays yours.

**Build the shared parts on this screen.** In a product with many screens, a
few functions of your own draw most of them: the one that makes an action, a
record, a section and the body of a page. Every screen gets what those
return and little else. They are the product's design system, and a plain
helper makes every screen plain. Write them as the project's components and
finish them here, before a second screen calls them.

- **The theme.** [Step 1](#build-the-theme-from-the-card) made it and
  showed it on one sheet. It has an edge and a depth as well as colors and
  type: a definition with only colors, fonts and radii is the neutral theme
  in new colors.
- **A record.** One item with its visual, its name, the value that decides
  and its state, in a full form and a short form. When the game has no art
  for an item, a Facet icon or an emoji is its visual, in the `glyph` of
  its Card; node `Tasks.inventory` shows a bag built this way. When the whole record is
  one Button with content of its own, the Button hugs that content, so the
  records of one list differ in width. Use `align = "stretch"` on the list,
  or a `Size` with a width, to make each record span the list.
- **A readout.** A value that the player watches during the task, such as a
  place, a time or a balance, is a number in the `numeral` role with its
  label as a caption. It is the largest type in its region. One line of
  body text that joins every fact is a sentence about the state, and the
  player cannot find the one value in it at a glance.
  [Information display](references/information-display.md) has the forms.
- **The actions.** The main action is the strongest thing in its column, in
  `emphasis` and at the column's width when it stands alone. The lesser
  actions are quieter. A group of peer actions or choices is one stack of
  equal parts: `align = "stretch"` in a column, equal shares in a row.
  Hugging widths that differ by label read as an accident;
  [game screens](references/game-screens.md#a-group-of-peers) has the form.
- **The body of a page.** It uses the width of its surface: a bounded
  column, a `Grid` whose column count follows the room, or two panes. A
  stack that hugs one corner of a large surface is not a body.
- **The text.** `wrap = true` is for a sentence. A name, a value, a label
  and a heading are one line. A helper that wraps every text lets a value
  break in the middle when its part is narrow. A text with no `textRole` is
  body text, so a helper that sets no role gives every screen one size.
  Each text names its role: `title`, `heading`, `numeral`, `strong`, `label`
  or `caption`.

**Build it in layers.**

1. **Ground.** It reaches every edge of the glass on every device. A flat
   neutral fill is correct only when the card says so. When the ground is
   the 3D world, its sky and its light are the ground: set them from the
   card. The sky that the engine starts with is the neutral ground.
2. **Lead.** The subject at the size on the card, scaled from the room. Its
   objects are the largest things on the screen.
3. **Controls.** Real Facet controls in the theme's materials, placed where the
   input reaches them. In a place, they sit on its furniture, such as a rail,
   a counter or a tray, and not on a bar that floats over the scene.
4. **Type.** The display family at a confident size for the line that leads.
   Supporting facts stay smaller and quieter.
5. **Messages.** Each state's message (a prompt, a result, an error) has a
   reserved place in the composition. It does not cover the lead.

For a place, a material or an illustrated world, read
[build a screen as a place](references/place.md) before you write the screen.
It has the construction: a ground that reaches the glass, a scene region made
of layers, objects that are Buttons, and art without an image model. The
build shows the same place and the same objects as the chosen concept. Facet
changes how the picture is constructed, not what it shows: a wall of tools
stays a wall of tools. It does not become a grid of cards because a Card is
the nearest control. When the build looks plainer than the concept, it is
not finished.

Put the character in the theme, so every control inherits it. Read
[finish](references/finish.md) when you define the theme: it maps each line
of the card to the theme field or control that realizes it. Carry the
direction into the parts that the player uses: the choice surfaces, the
labels, the state marks and the commitment. A themed banner above neutral
cards leaves the task unchanged.

### Know when it is done

The first screen is done when three tests pass on one revision. Do not build
a second screen before they do.

1. **The card.** Put the card and the concept beside the desktop capture
   and mark each line of the card present or absent, at the card's measure:
   the ground, the lead at its share of the screen, the palette roles, the
   two type families, the shared edge, the material of the controls, the
   signature and the response. Each part of the concept is in its place and
   near its size. `Facet.review.screen().text` ends with the measures of
   the screen: the largest numeral as a share of the height, a typical
   control, and the strongest control with its place. Put them against the
   card's quantities. When the concept has a main action and the strongest
   control of the build is another one, its emphasis is lost. An absent
   line is work to do. Do
   not remove it from the card to pass. A quiet interface marks the same
   lines with its quiet answers.
2. **The forms.** That revision is captured on a desktop, a phone in
   portrait and the same phone in landscape, as
   [step 3](#3-make-one-build-fit-every-screen) describes, and nothing
   overlaps or is cut in any of them.
3. **The review.** `Facet.review.screen().text` at each of those sizes has
   no `high` finding, and each `medium` finding is repaired or has a reason
   in one line, as [step 4](#4-look-then-repair) describes.

## 3. Make one build fit every screen

Each layer scales by its own rule. A UI backdrop, when needed, covers the
viewport and crops.
The lead fits its region and keeps its aspect ratio. Controls and text keep
their sizes and reflow. On a short wide screen the height is the scarce side:
the lead takes the full height and the other parts sit beside it, not above
or below it. One fixed canvas under a `UIScale` does none of these.
[Build a screen as a place](references/place.md#scale-each-layer-by-its-own-rule)
has the rest.

Choose the arrangement from the room, not from a device name. Call
`local env = UI.environment()` once and read `use(env.isCompact)`,
`use(env.isShort)` and `use(env.isLandscape)` in property functions. Plan the
same parts for a wide view, a narrow tall view and a short wide view before
writing the first one. `AdaptiveStack`, `NavigationSplitView`, `TabView` and
`Composition` regions change form by themselves; use them before writing a
branch. Read [compact compositions](references/compact-compositions.md) when
the parts cannot fit.

Look at every form. Studio can switch its device preview from a command. Run
this in the Client data model during Play, or in the Edit data model before
Play:

```luau
local simulator = game:GetService("StudioDeviceSimulatorService")
simulator:SetDeviceAsync("iphone_14") -- or "hd_1080", "xbox", "ipad_a16"
simulator:SetOrientationAsync(Enum.ScreenOrientation.Portrait) -- or LandscapeLeft; phones and tablets only
task.wait(1)
return tostring(workspace.CurrentCamera.ViewportSize)
```

`simulator:GetDeviceListAsync()` lists the device ids. The preview shows the
real safe-area insets and touch controls; a resized frame does not. Capture
the first screen on a desktop, a phone in portrait and the same phone in
landscape before you build more screens. Restore the desktop preview when you
finish.

Let a plate hug its content. A number for `width`, `height`, `padding` or
`gap` is a length in layout units: Facet scales it with the theme at ten feet
and on large displays, as it scales text. A readable such as
`env.scaled(220)` is a length that you computed, and Facet uses it as it is.
A number does not shrink on a phone. A width that makes a text fit on a
desktop is too wide there, and `mayDrop = true` does not repair it: the
Popover that shows the dropped part is as wide as the part.

**A HUD gives way.** In a `Composition`, every `Region` needs a way to give
room when the screen is short or when touch controls take a corner. Give it
one of these:

- a shorter form: a second child, such as an icon with one numeral in
  place of a panel with a label;
- `mayDrop = true`, when the player can play without the region;
- a higher `rank` number than the regions that must stay, so that it steps
  down first.

Do not set `mayDrop = true` on a region that holds commands that the player
needs, such as menu buttons. A region that drops leaves only a small badge.
Give that region an icon-only form. Roblox draws the thumbstick and the jump
button on a touch screen: do not add a label or a second button for them.

`reveal = false` only removes the badge of a dropped region. It does not let
a region give way. A region with one form, no `mayDrop` and the lowest rank
cannot move, so it overlaps its neighbor when the room ends. After you build
the HUD, read the `FacetUnfit` attribute and the `FacetUnfitDetails` value on
the Composition at each size. Facet also checks a reference phone in both
orientations with the default touch controls, so a desktop capture reports a
HUD that does not fit a phone.

**One Composition for each HUD.** This is a layout requirement for a HUD over
play. Each Composition lays out only its own regions, and two Compositions
that place visible regions in the same zone warn and can overlap. Put every
region of the HUD in the one Composition of that screen, including on-screen
action buttons for touch: give them a region with `zone = "action"`, the
thumb zone. When a region belongs to one mode of the screen only, keep it in
the same Composition and bind its `Visible` to that mode. While `Visible` is
false, the region takes no room, claims no zone and gives no fit warning. A
modal surface or a separate page is not part of the HUD Composition.

Put compact status that the player looks at quickly, such as the round, the
score, a timer or the currency, in `zone = "topbar"` with `leading = true` or
`trailing = true`. It sits in the strip at the top of the screen beside the
Roblox controls, and it leaves the play area clear. Facet puts a plate under
a readout there that has none, so it reads over the world. Give the value
the `numeral` or `strong` role; a `label` is small for a value that the
player watches. When the value already names itself, such as `ROUND 01`,
show it with no label before it. Composition moves it
below the strip when the strip has no room.

When a mode of the screen hides the status that usually sits in the strip,
put that mode's compact control or status in the strip, such as a view
switch. Do not start the mode's HUD below the Roblox buttons and stack it
down into the view. Frequent actions stay in the thumb zone. On a phone,
measure the strip before you plan it: in the device preview, read
`GuiService.TopbarInset` and the safe-area insets. A portrait phone's strip
holds only a few short parts.

**Controls stay in place.** The place of a control must not depend on
transient content, such as a tip or a readout that shows in one state only.
In a `top` or `bottom` zone, one Region that shows or grows moves every
Region in its row. Give transient content its own zone, a reserved slot or
an overlay, and measure each control with and without it;
[game screens](references/game-screens.md#keep-controls-in-place) has the
forms and the test. Tips follow
[the tip rules](references/GAME_UI_DESIGN_GUIDE.md#teach-with-short-tips).
A group of sibling actions is one row or one column at every form, with
parts of one size, in one Region:
[a group of peers](references/game-screens.md#a-group-of-peers).

A standard command, such as settings, close, back, menu or more, is an
icon-only Button with a name: `UI.Button { icon = "settings", name =
"Settings" }`. Players know these marks on every platform, and the HUD stays
small. A destination whose mark players know, such as a bag for the
inventory or a trophy for the rankings, is icon-only in the same way. A
destination or an action that is particular to the game, such as Boost or a
named shop, shows its icon and a short word, and the icon alone in the
shorter form of its region. An `icon` can be a Facet icon name, an emoji or
a short symbol; Facet draws an emoji as text in its own colors. The Roblox
emoji font does not have every emoji, and some newer ones draw as an empty
box, so look at each emoji on the device. For a full-colour picture, such as
a sticker asset, return `UI.AsyncImage` with a `placeholder` from the Button
`glyph`; node `Button.label` shows it. An asset id in `icon` takes the
theme's tint.

A Sheet, Dialog or Popover draws its own Close. Do not add a Close, Done or
Cancel button to its content, because the player then sees two controls for
one task. When closing does work, such as saving or buying, name the action
for that work and put it in `actions`. For a labeled close in place of the
mark, set `closeButton = "Done"` on a Sheet. `appearance = "emphasis"` marks
the one main action of a screen, and Close is never that action.

A phone in portrait is the narrowest case. A corner region wider than about
a third of it, such as a column of worded buttons, leaves the top center no
room, so the top row and every region below it move down the screen. Put the
commands in the topbar as icon-only Buttons and the compact status beside
them. Give the commands a shorter form for a narrower phone, such as one
`menu` Button that opens the others in a Popover.

A size that you fix stays fixed in a short room; Facet does not choose a
shorter form for you. A record that is taller than the room that scrolls it
is never seen whole. Measure that room with `UI.environment(body)` and give
the record a shorter form there, such as a thumbnail beside its facts;
compact compositions shows
[the switch](references/compact-compositions.md#change-the-form-of-a-record).

A shorter form keeps a route to what the fuller form offered. Press each
opener at the short size and see its task appear. What the player opens with
a button gets a Sheet or a Popover, not a HUD region that can drop;
[compact compositions](references/compact-compositions.md#allocate-the-remaining-room)
has the rule.

Add a console when the product supports one, and check focus there before you
build more screens. [Runtime essentials](references/runtime.md#input) has the
keys that stand for a controller in Studio.

## 4. Look, then repair

View each capture at its real size. A text report does not show the screen.
Check these in order and stop at the first failure.
[Look, then repair](references/look-and-repair.md) has the full form of each
check.

1. **Fit.** Nothing is clipped, overlapped or unreachable at any size. The
   UI ground reaches every edge when a covering surface is intended; a HUD
   leaves the game view visible. Every part of the desktop screen is present at
   every size under the same label. The main action is inside the thumb's
   reach on a phone. A HUD Composition has no `FacetUnfit` attribute. No
   control moves when transient content shows or goes.
2. **Lead.** The subject or the content is the largest and clearest thing on
   the screen, at every size. On a desktop its objects and markings span most
   of the width.
3. **Identity.** With the title hidden, the screen still belongs to this
   product. For an expressive game, these are signs of an unfinished direction:
   a flat neutral ground; one font family at nearly one size; choices that are
   equal rectangles with different labels; a main action that looks like every
   other button; a small subject beside a large empty area.
4. **States.** Selected, focused, pressed and disabled paint belong to the
   theme. In a still capture, a person who has not used the screen can name
   the selected choice.
5. **Response.** Commit with real input. The response on the card happens, and
   the action stays in place.
6. **Craft.** Crop the capture to each kind of object and view it at twice its
   size. Nothing is a placeholder, soft, stretched or off its baseline, and a
   label on a piece of art lies inside the paint.

Repair the two largest gaps at their cause, then capture again. Enlarge the
lead or the type before you add panels; fix the theme before you paint one
control. A quiet tool passes the identity check with a plain ground and one
family; judge its hierarchy, rhythm, density and states.

For an expressive game, an independent review is the largest gain in finish
that is available after the first build. When you can start a separate agent,
give it only the user's request and the captures of every size, and run
[the review round](references/look-and-repair.md). When you cannot start an
agent, tell the user that the screen has had no independent review.

Run `Facet.review.screen().text` in the Client data model on each changed
screen, at each size that you capture and in each state that has its own
message or its own rows, such as the empty state, the filled list and the
result. Fix `empty-screen`, `build-failed`, `runtime-error` and each `high`
finding before building the next screen. On a new interface, each `medium`
finding is work too. `hollow-plate`, `joined-facts`, `flat-hierarchy`,
`record-without-visual`, `competing-peaks` and `nested-surface` are how a
generic composition reads in numbers: a plate with its content in one
corner, a line that joins every fact, records that differ only by name.
Repair each one at its cause, or note in one line why the design keeps it.
A reason belongs to one finding: it names the part and what the player
gains from it as it is. One reason for a whole rule, or for every finding
on a screen, means that the findings were not looked at.
`low` findings are prompts to look. A clean report covers only the state
that was mounted, and it does not judge identity.

## 5. Build the other screens

Build each remaining screen from what the first one settled: the theme, the
owners and the project's own components. Give each screen the composition
that its task needs, with its own lead, action and arrangement. One `Screen`
with a header and a scrolling column, used again for every destination, makes
every task a form, and the finish of the first screen does not reach it. Size
each surface to its task: a short task hugs its content, and a surface that
you make large is filled by a body that uses its width. The
examples in [Find the implementation route](#find-the-implementation-route)
compose a collection, an inspection, an outcome and settings differently.

A check covers only what was mounted when it ran. Check again what a change
touches.

- After a change to a builder that several screens share, mount each state
  that uses it, with data that enters every branch: the filled list, the
  empty one and the error. A syntax check does not build a control, and a
  branch that waits for data is not built on an empty state.
- After a change to focus, navigation or input ownership, start a fresh Play
  session. Check the first directional move, an activation and Back.
- After a change to the form or the size of a record, open the shortest
  screen, scroll from entry and activate a record.
- After a change to a HUD region, review the HUD again on the phone in both
  orientations. A region that is added late is the one that overlaps.

Before you report any UI change as done, a HUD change included, run the
[critique-ui quick review](../critique-ui/SKILL.md#quick-review) on captures
of a desktop, a phone in landscape and the same phone in portrait. Use the
[critique-ui loop](../critique-ui/SKILL.md#the-loop) when the user
asks for a review or a polish pass, or after choosing from rendered
alternatives when a separate reviewer is available.

## Build with Facet, not around it

Build the whole interface from Facet: layout, images, text, state and motion,
as well as controls. A Facet construct adapts to room, input, text scale and
ten-foot viewing, takes the theme, and is visible to `Facet.review`. A native
frame placed by `Position` does none of these, and two of them can overlap
when the room shrinks. [Runtime essentials](references/runtime.md#from-a-native-habit-to-facet)
names the Facet construct for each native habit.

Use the control that names a part before you build the part from stacks:
`Avatar` for a face or initials, `Badge` for a short status, `ProgressView`
for measured progress, `Timer` for a deadline, `StepIndicator` for steps and
`Chip` for a filter. Such a control brings its states, sizes and fallbacks.
Search the reference for the noun first.

Native Roblox remains correct for what Facet has no construct for: a
`UIPadding` or `UISizeConstraint` child, a `UIGradient` or `UIStroke` on a
shape, an `InputAction` and world content. Native properties on a Facet
construct, such as `Rotation`, `ZIndex` and `ImageTransparency`, are also
correct.

**When Facet has no control for the task, make one from Facet.** Do not build
the screen from native parts because one control is missing. Write a
component in the project's own module, outside the Facet package: a function
that takes an options table and returns one Instance, with the contract of a
Facet control. [Components](../../docs/guide/components.md) has the contract.
Report the need as a library gap and name the component as the proposal.

Before delivery, search the source for `Host.`, `Instance.new`, `AnchorPoint`
and `TweenService`. Replace each use that Facet covers. Report each one that
remains with its reason. A need that Facet cannot meet is a library gap to
report, not a detail to hide.

## Find the implementation route

Use Compose for composition, state and lifetime. Standard control behavior
does not require a standard visual composition.

Read a control's contract before its first use, and before you pass it an
option that you have not used on that control. An option that you have not
read is a guess, and options do not move between controls: `surface` belongs
to `VStack`, `HStack` and `Screen` and takes three values. With a shell, run
`lute run tools/facet docs --search TERM`, or search `docs/reference/nodes`
when that command is unavailable. In Studio with `FacetDocs` installed,
`loadstring(ServerStorage.FacetDocs["search.luau"].Value)()("Sheet detents")`
returns short matching sources; batch queries as `search({ "A", "B" })` and
use `search.read(path)` for a complete contract. Do not guess filenames.

| Task | Read and adapt |
| --- | --- |
| Choose a control or a surface for a task | [Choose an interaction](references/choose.md); [game screens](references/game-screens.md) for navigation and lifetime |
| Structure a HUD, a destination or a modal task | Nodes `Tasks.hud`, `Tasks.pages` and `Tasks.sheet` |
| Lay out a group of peer actions, or a named palette of colors | [Game screens](references/game-screens.md#a-group-of-peers) |
| Decide a game design tradeoff | [Game UI design](references/GAME_UI_DESIGN_GUIDE.md) |
| Define the theme or use image surfaces | [Finish](references/finish.md), then [theme contracts](references/game-themes.md#theme-contracts) |
| Compose UI materials and controls around supplied game art | [Build a screen as a place](references/place.md) |
| Browse records, products or equipment | [Collection](examples/collection.luau) and [patterns](references/patterns.md) |
| Inspect a selected object | [Inspection](examples/inspection.luau) |
| Preview a 3D object or choose its color | Node `Tasks.appearance` |
| Show stats, records, prices or progress | [Information display](references/information-display.md) |
| Act during play, then open brief help | [Exploration](examples/exploration.luau) |
| Fit a task into narrow or short room | [Compact compositions](references/compact-compositions.md) |
| Build a Studio plugin or mount in an existing runtime | [Runtime details](references/runtime-details.md) and the `Mounting` node |
| Work from saved source files with the Facet tooling | [Filesystem workflow](references/FILESYSTEM_WORKFLOW.md) |

Keep durable selection, drafts and accepted state outside disposable pages,
and give unrelated tasks separate scroll state. Connect pending, rejection,
retry and acceptance to the real operation. If a theme definition fails,
repair the reported errors; do not continue on the neutral package.

## Work in Studio

Edit persistent source; Play-only changes are not delivered. Split modules by
responsibility. Write a new module whole and patch a revision after reading
the range that changes. Try an unfamiliar API in a small mounted component
before spreading its pattern.

Keep tool output small, because it stays in context. Batch independent reads
and related patches. In Play, drive a route and collect its errors, state and
findings in one call that returns a short report, and wait for an outcome
inside that call. Injected input differs between previews: when a click by
instance path or by coordinate does not register, try the other form, and
confirm the result from state, not from the tool's success. Capture after a
visual change, not after every step.

A mounted surface with no content, or a missing control, is a construction
error to find, not a style to adjust. A control that fails to build shows a red
placeholder with its error while the rest of the screen builds, so collect
every failure from one Play session and fix them together. An option name
from another control, such as `title` on a Badge that takes `label`, is an
error in Edit that names the option to use. During Play, Facet uses the value
as that option and reports the name in the Output: correct the name.
`Facet.review.screens()` in the Client opens, reviews and closes each mounted
Sheet and returns build errors and findings; pass `{ Name = presentedCell }`
for other screens. If the command tool cannot require modules, call it from a
temporary client script.

Before delivery, run the main routes from start to finish in a fresh Play
session with real input: acceptance, rejection, cancellation and return. A late
patch can break a route that worked earlier. Report what you tested and at
which sizes. Keep implementation, input testing and visual review distinct;
an untested claim stays unverified. Explain a deliberate choice when a
heuristic disagrees; do not change an appropriate design to clear a warning.

For a Compose Design module, read [the design editing contract](../compose/references/design.md)
first and run `lute run tools/facet design check <module>`.
