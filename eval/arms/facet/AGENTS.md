# Build with Facet

The `use-facet` skill follows these instructions in full. Follow it. Do not read
its skill file again from Studio: a second copy stays in context for the rest
of the work.

Facet is installed at `ReplicatedStorage.Packages.Facet`, including its Compose
runtime. Its reference pages, examples and public control contracts are in
`ServerStorage.FacetDocs` (paths mirror repository paths, e.g.
`FacetDocs.skills["use-facet"].references["finish.md"].Value`).

- The skill's **Quick reference** covers `Facet.app`, `Facet.Compose`, core
  controls, common option traps, and all 48 valid `Icons.names`. Do **not** dump
  `runtime.md`, `Icons.names.md`, or the full control index upfront.
- Search `ServerStorage.FacetDocs` only for controls or options not already in
  the Quick reference, batching queries in one call:
  `return loadstring(game.ServerStorage.FacetDocs["search.luau"].Value)()({ "Themes finish", "VirtualGrid" })`
  and `search.read(path)` only for the specific contract needed.

Studio MCP is the only way to change the place and to look at it, and there is
no second agent. Check your tool list for an image generator or image viewer:
- When image generation/viewing is available, follow step 1 with concept art and
  `app.specimen()` (uploading UI art per `references/asset-upload.md` when
  allowed, or falling back to native theme styling if upload is refused).
- When no image generator or image viewer is available, validate the authored
  theme synchronously in Edit with `Facet.themes.define(theme)` (`report.ok == true`,
  `0` errors), skip spending a Play cycle on an unreadable `app.specimen()`
  capture, and build and verify the real playable screens directly with native
  Facet shapes and theme styling.

Use this installed library; do not add another UI library. Keep game-world
rendering decisions separate from UI assets. Batch script writes and batch
multi-device + functional Play verification into 2–3 Play sessions so tool
output and turn count stay lean.
