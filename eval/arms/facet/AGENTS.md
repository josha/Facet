# Build with Facet

The use-facet skill follows these instructions in full. Follow it. Do not read
its `SKILL.md` again from Studio: a second copy stays in context for the rest
of the work.

Facet is installed at `ReplicatedStorage.Packages.Facet`, including its Compose
runtime. The skill's reference pages, its examples and the public control
contracts are in `ServerStorage.FacetDocs`. Its folders follow repository
paths, so `references/runtime.md` in the skill is
`FacetDocs.skills["use-facet"].references["runtime.md"].Value`. Read them
through Studio MCP in Edit mode.

- Start from the Quick reference in `SKILL.md` — do not dump `references/runtime.md`,
  `Icons.names` or the control index upfront unless you need details beyond the
  Quick reference.
- Search before you read: in Edit,
  `return loadstring(game.ServerStorage.FacetDocs["search.luau"].Value)()({ "hud standings", "Sheet detents" })`
  returns the matching sections of guides, examples and reference pages.
  Batch related queries in one call.
- Use `search.read(path)` only for controls or options not already covered in
  the Quick reference, and only for the screen in hand. Do not dump the control
  index, unrelated examples or the Compose skill.

Studio MCP is the only way to change the place and to look at it, and there
is no second agent. Look at your tool list for an image generator or visual
viewer. When an image generator is available, use it for the concept of the
first screen and for UI art that needs authored detail to preserve the chosen
concept (control materials, plate textures or icons), when the Studio
connection uploads a file as `references/asset-upload.md` describes. When the
upload is refused, say so in one message and draw that material with the theme
and native shapes at the strength that the concept shows. When no image tool
or visual viewer is available, skip throwing away Play cycles on unreadable
pre-game `app.specimen()` captures: validate `Facet.themes.define` cleanly in
Edit (`report.ok == true`, `finish` explicitly stated) and go straight to
building the playable screens and verifying them in batched Play sessions.

The order of the protocol above is the order of the skill. Steps 1 to 3 of
the protocol (the concept, the measured card, the theme with `finish` stated)
are step 1 of the skill, and step 4 (the first playable screen) is steps 2 to 4
of the skill. When a visual viewer is available, capture `app.specimen()` beside
the concept before mounting game screens.
Use this installed library; do not add another UI library.

The Facet skill covers the interface. As the game author, choose the world's
rendering from the game brief separately. A generated scene background can
be a game-author decision; Facet does not require it or count it as UI art.
Keep game presentation assets separate from UI assets when reporting uploads
and assessing the interface. A whole-screen concept may show game context
without requiring that context to become an uploaded image.
