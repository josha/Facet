# Game screens

Choose the surface and composition from the task. A game does not need a hub,
shop, inventory, editor or tutorial unless its brief calls for one. The patterns
below are alternatives, not a screen inventory or an application template.
Use [patterns](patterns.md) for complete examples and the control references
for exact options.

## Choose presentation and navigation

| Relationship to the current activity | Starting point |
| --- | --- |
| Monitor or act while play continues | Composition with Regions |
| Inspect optional nearby context | Callout, Popover or DisclosureGroup |
| Complete a bounded modal task | Sheet or Dialog |
| Enter a mode that replaces play | A page with a Screen surface |
| Switch frequently between peer tasks | TabView |
| Go deeper and return | NavigationStack within the chosen surface |
| Browse candidates and inspect a selection | NavigationSplitView or a collection with a separate detail step |

Each starting point is a Facet presenter, and the presenter owns what a
surface needs when it opens and closes: the entry selection, Back and gamepad
B, the return of the selection to the opener, and in an app made with
`Facet.app({ suspendGameplay = true })` the game's input and touch controls. Nodes
`Tasks.hud`, `Tasks.pages` and `Tasks.sheet` show each structure. A page that
the game swaps in with its own cell has no presenter, so the game would have
to write all of that, and a hand-written version usually selects a disabled
or hidden control. Use the presenter and keep the composition of each page
your own.

Opening from a HUD does not require a centered Sheet. Decide how much world
context and input access the task needs. A modal owns input; visible gameplay
behind it is not necessarily interactive or paused. Make the app with
`suspendGameplay = true` and gate game commands with `UI.environment().gameplaySuspended` when the app
should suspend them. A Studio plugin uses its host's mounting and input model;
read `Mounting` and [runtime details](runtime-details.md) for that case.

## Navigation and lifetime

Give title and return controls a clear owner. A task root can have Close;
Back returns to a parent step. A root with no parent has no Back. Redundant
controls are useful only when reach, scrolling or the host's conventions need
another access point.

For a Sheet with child navigation, build NavigationStack inside its `content`
so the stack's lifetime belongs to the Sheet. Use a bounded detent, such as
`large`, for a stack that fills its viewport. A single-step task can mount its
body directly. Keep shared selection and drafts outside disposable content.

When closing an animated surface, preserve its content through departure.
Reset a transient path and root on the next opening if the task should start
fresh; preserve them if the brief requires resuming. Clone navigation paths
without replacing unchanged entry tables. Push a child or replace an entry
in one path update rather than calling Back and deferring another navigation.
Do not close and reopen a Sheet merely to change its child step.

Route Back, Close and dismissal through the same dirty-draft policy when
edits could be lost. Read `Sheet.dismissal` and the navigation control's
contract. Keep confirmations distinct from the task being confirmed and
settle them according to the actual accepted result.

Test direct entry, child entry, Back, Close and reopening, including interrupted
transitions. Verify restored focus, state and gameplay input.

## Fit the task body

Measure the containing surface, including height and insets. Use
`UI.environment(container)` for a bounded task, not the world viewport.
Choose pane minimums, column counts and preview sizes from readable content,
useful subject detail and input targets. Sample pixel sizes are not breakpoints
for every game.

A collection may use rows, tiles or a table. Put filters beside, above or in a
separate step according to their complexity and the available room. A wrapping
`HStack { width = "fill", wrap = true }` suits short peer choices;
AdaptiveStack suits a group that should change between a row and a column.
Neither is required for every filter or choice.

Bound scrolling content. Keep commitment and its terms accessible without
trapping them behind a fixed footer when the keyboard or larger text reduces
room. See [compact compositions](compact-compositions.md).

## A group of peers

Actions and choices of one kind are one stack of equal parts. A Button hugs
its label, so a column of Buttons with no `align` has a different width for
each label, and a row of them leaves the last one short. Let the stack size
the parts: `align = "stretch"` for a column, so that each part is as wide as
the widest one, and `Grid` with `columns` for a row of equal cells. The group
then hugs its content, and it is as wide as its longest label at every text
size.

```luau
local function drive(app: Facet.App, speed: Facet.ReadOnlyValue<string>,
  boost: () -> (), recover: () -> (), chat: () -> ()): Frame
  local UI = app.UI
  return UI.VStack "Drive" { align = "stretch", gap = "s",
    surface = "panel", padding = "s",
    UI.Text { text = speed, textRole = "numeral" },
    UI.Button "Boost" { label = "Boost", appearance = "emphasis", onActivate = boost },
    UI.Grid "More" { columns = 2, gap = "s",
      UI.Button "Recover" { label = "Recover", onActivate = recover },
      UI.Button "Chat" { label = "Chat", onActivate = chat },
    },
  }
end
```

The readout, the main action and the lesser actions share one left edge and
one right edge. A label is a word that the player knows, not an identifier
from the data. More than four or five peers in one row is a Picker, a menu
or a collection.

A group of peers stays one row or one column at every form, with parts of
one size. In a HUD, put the group in one Region. The `top` and `bottom`
zones wrap Regions onto a new row, so a Region for each button breaks the
group in two when the row is narrow. Size each part from
`UI.environment().thumbTarget` and no larger: a larger button covers play
and does not help the thumb. When the group does not fit, shorten the
labels, then show the icon with a short word, then the icon alone in the
shorter form of the Region. Do not let the group wrap. Measure each label
with its input glyph: a Button with `shortcutHint` is wider when it shows a
pad glyph than a key glyph. A label that shows "…" at a form is a fault.

Previous, a value and next are one control, not three plates. For a
numbered set, such as views or pages, use a `Stepper` with `min`, `max` and
a `format` that returns the value as the player reads it, such as `2/4`.
For named options, use a `Picker`. When each step needs its own key, such as
a pair of shoulder buttons, make one plate: an `HStack` with
`surface = "panel"` that holds an icon Button, the value and an icon Button,
in one Region. Give each step Button its `shortcutHint`, so that its glyph
shows on that Button and only while the device has a binding.

A named palette of colors is a ColorPicker with its palette stated. Each
swatch shows its color and its label, a check marks the selection, and
`onChange` gets the palette's own Color3:

```luau
local palette: { Facet.ColorSwatch } = {
  { color = Color3.fromRGB(255, 70, 90), label = "Red" },
  { color = Color3.fromRGB(36, 229, 255), label = "Cyan" },
}
UI.ColorPicker "Body" { label = "Body color", value = body,
  style = "inline", modes = { "swatches" }, swatches = palette,
  onChange = function(color: Color3?) body:set(color) end }
```

## Choose, inspect and edit

Use [Collection](../examples/collection.luau) for one browse/detail implementation
and [Inspection](../examples/inspection.luau) for a subject-led decision.
Their models, theme assets, field names and controls illustrate those tasks.
Transfer only the parts the current application needs.

Choose a segmented Picker when a few short alternatives fit and benefit from
being visible together. Use a ColorPicker with stated swatches for
[a named palette](#a-group-of-peers), a menu for longer choices, and the
other ColorPicker techniques when arbitrary color entry is needed.
Keep selection distinguishable beyond color. Preview a draft where that helps
predict the accepted result; preserve it on rejected or cancelled work according
to the task's save policy.

For a purchase, show the item and complete terms at commitment. Add confirmation
in proportion to consequence, reversibility and the platform's requirements.
Use emphasis to establish action priority; every affordable item need not have
an equally prominent Buy button. Keep owned, unavailable and selected states
clear when they affect the decision.

## Keep controls in place

A player finds a control by its place. A control that the player uses more
than once keeps its place while other content shows, changes or goes.
Transient content is content that shows in one state only: a tip, a charge
readout, a status line, a count. This rule applies to every HUD and to a
page with a fixed row of actions. A list that grows as the player adds
items is content, not a control, and it can push the items after it.

In a Composition, transient content moves a control in these ways:

- The `top` and `bottom` zones centre each row of Regions. A Region that
  shows, grows or goes in that row moves every other Region in the row.
- A corner or side zone hugs its Regions and stacks them. A Region that
  shows or grows there changes the zone and can move the other Regions in
  it.
- A Region that grows can make its lane too wide. Then a Region wraps to a
  new row, the zone moves below the corners, or other Regions change form.

A Region whose content measures zero, or whose `Visible` is false, takes no
room. That is correct for a mode of the screen. For transient content, it
means that the content takes its room from its neighbors when it shows.

Give transient content one of these:

- **A zone of its own.** Put it in a zone that holds no control.
- **A reserved slot.** Keep its Region mounted with a holder of fixed size,
  such as a `ZStack` with `width` and `height`, and put the `Compose.show`
  inside the holder. Size the holder to the widest content in the player's
  language. The holder keeps its size when it is empty, so nothing moves.
- **An overlay.** A Callout anchored to the control, for teaching, or a
  Toast, for a passing message. Neither takes room in the Composition.

A readout that changes during play keeps a fixed size too. Make a bar as
wide as its widest label. Scale a pop inside a holder of fixed size, as
`Composition.layout.step-down` describes, so that the measured size of the
Region never changes.

This example assumes a practice HUD with two persistent actions and a charge
bar that shows only while the player charges. The sizes are samples.

```luau
local C = Facet.Compose
UI.Composition "HUD" {
  UI.Region "Start" { zone = "bottom", rank = 1,
    UI.Grid "Actions" { columns = 2, gap = "s",
      UI.Button "Start" { label = "Start", appearance = "emphasis", onActivate = start },
      UI.Button "Invite" { label = "Invite", onActivate = invite },
    },
  },
  UI.Region "Charge" { zone = "bottomLeft", rank = 2, mayDrop = true, label = "Charge",
    UI.ZStack "Slot" { width = 160, height = 24,
      C.show(charging, function()
        return UI.ProgressView "Charge" { value = charge }
      end),
    },
  },
}
```

Test it. In Play, at each form (desktop, phone landscape and phone
portrait), read the `AbsolutePosition` and `AbsoluteSize` of each persistent
control. Show the transient content with its longest text, wait for the
layout to settle, and read them again. The values must not change. Then hide
the content and read them a third time.

## HUD and contextual help

For a course map, radar or spatial overview, use the
[minimap guide](../../../docs/guide/minimaps.md). It combines Region forms,
game-owned drawing, an optional opening action and a full-map destination.

Use Composition Regions for information that needs to coexist with play.
Prioritize from urgency, frequency and the camera's focus area. Provide smaller
complete forms when regions compete for room. Regions of similar height
that share the `top` or `bottom` zone take one height, so readouts read as
one row; `rows = "fit"` keeps every region at its own. What the player
opens from the HUD, such as full standings, is a Popover or a Sheet of its
own, not a Region that grows. Keep required tasks reachable
through any compact menu. Read `HUD-actions` for input ownership and bindings.

Check native touch-control clearance in the actual experience; fixed offsets
from one game's controls do not establish clearance elsewhere. Investigate
`touch-control-overlap` and `composition-unfit` findings with real labels and
supported inputs. Test text against gameplay; use a backing surface when
contrast needs it, rather than requiring a panel behind every readout.

Contextual teaching can use Callout anchored to the live target. Focused reading
may need a different surface. Keep the target usable, provide an exit, and use
real completion evidence when teaching an action. A Callout floats over the
HUD: in a Composition it steps aside from the other regions when it has
room, and `covered-control` in the review reports a control that it still
covers. A region that can take its compact form hides the anchor at that
size, and the Callout waits behind the mark of the region. Anchor a lesson
that must show at once on a control in a region that stays, and look at the
lesson at each form.

A tip over play follows [the tip rules](GAME_UI_DESIGN_GUIDE.md#teach-with-short-tips).
In Facet it is a Callout anchored to the control that it explains, with one
line of text as its content. Set `featureUsed` to the fact that the player
did the thing, and save that fact with the player's progress, so that the
tip retires and does not come back. Set `edge` to the side away from play.
When a tip cannot be a Callout, give it a reserved slot under its control,
as [keep controls in place](#keep-controls-in-place) describes. Do not put
it in the same row as a control.

## Quick wheel example

This example declares a game-owned action for a RadialMenu over play. Its Q and
ButtonY bindings and chat content are illustrative; choose bindings that fit
the application's existing commands. The shortcut hint displays the binding;
the action must also drive the menu. The example makes the context on the
client. Under Server Authority, make it on the server; see
[runtime essentials](runtime.md#server-authority).

```luau
local chatAction = Host.InputAction "QuickChat" { Type = Enum.InputActionType.Bool,
    Host.InputBinding { KeyCode = Enum.KeyCode.Q }, Host.InputBinding { KeyCode = Enum.KeyCode.ButtonY } }
Host.InputContext "Commands" { Parent = playerGui, chatAction }
local wheelOpen = C.cell(false)
local items: { Facet.RadialItem<string> } = {}
for index, message in MESSAGES do
    items[index] = { id = "chat" .. index, label = message.short, onSelect = function() sendChat(message.text) end }
end
local chatRegion = UI.Region "Chat" { zone = "right", rank = 3,
    UI.Button "Chat" { icon = "chat", shape = "circle", caption = "Chat", shortcutHint = chatAction,
        onActivate = function() wheelOpen:set(true) end } }
local quickChat = UI.RadialMenu<<string>>({ label = "Quick chat", items = items, launcher = false,
    isPresented = wheelOpen, holdAction = chatAction }, "QuickChat")
```

Mount `chatRegion` in the HUD Composition and `quickChat` beside it in the
same mount. Use concise, distinct labels and test localization. Label width,
item count and available space determine whether the menu can remain radial;
a character-count rule does not prove fit. Inspect `RadialPanel.Presentation`
(`radial` or `list`) after opening. With `launcher = false`, the ring opens at
the screen center. Check its actual fallback and input behavior.

For results and preferences, [Outcome](../examples/outcome.luau) and
[Settings](../examples/settings.luau) demonstrate accepted data and save callbacks.
Neither example grants rewards or implements server acceptance for the game.
