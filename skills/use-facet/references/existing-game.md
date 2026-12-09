# Adapting an existing game

A game that already has an interface has a look, and its players know it.
Read the game before you design: capture each screen that you will touch
and the world behind it, and write the card from what the captures show:
the palette by role, the type, the corner and the edge, what a control is
made of, and how a selection and a disabled control show. Reuse the images
that the game already has. This card is measured from the game, as
[a precise reference](concept-and-art.md#read-the-card-off-the-concept) is;
there is no concept to make unless the user asks for a new look.

What the user asked decides how much is open. The user's own instruction
comes first: "keep the colors, change the layout" fixes the colors and
opens the layout.

| The user asked | The existing look is | Do |
| --- | --- | --- |
| To replace, convert, port or rebuild the interface with Facet | The specification | Match it: the same screens, the same places, the same look of each control and the same words. Facet changes how the interface is built and adds what it lacked, such as focus, a controller route, safe areas and a phone form. A visible difference needs a fault in the old screen that it repairs, or the user's word. Name each one. |
| To improve, polish, clean up or modernize the interface | The direction | Keep what makes the game recognizable: its palette, the character of its type, the material of its controls, its icons and its world. Improve the hierarchy, the fit, the states and the finish inside that language. A player of the old interface knows the new one as the same game. Do not bring an art direction of your own. |
| For a new look, or a look that the user describes | Background | Follow the user's direction through the workflow in [Use Facet](../SKILL.md). Keep the routes, the words and the behavior that players know. |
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
