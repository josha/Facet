# Build with Facet

The use-facet skill follows these instructions in full. Follow it and do not read `SKILL.md` again from Studio (a second copy stays in context for every remaining turn). Use this installed library (`ReplicatedStorage.Packages.Facet`, including Compose); do not add another UI library.

Reference pages, examples and control contracts live in `ServerStorage.FacetDocs` (matching repository paths, e.g. `FacetDocs.skills["use-facet"].references["runtime.md"].Value`). Start from the Quick reference below; only query `FacetDocs` in Edit if you need an option not listed there:
`return loadstring(game.ServerStorage.FacetDocs["search.luau"].Value)()({ "query1", "query2" })` (batch queries; do not dump full `.props` files, `Icons.names`, or unrelated examples).

Studio MCP is your only tool. When an image generator and upload tool are available, follow `references/concept-and-art.md` and `references/asset-upload.md` (and compare `app.specimen()` beside the concept). When no image generator or visual/file viewer is available, validate `Facet.themes.define` synchronously in Edit (`report.ok == true`, `finish` explicitly stated), skip `screen_capture` (its offloaded files cannot be viewed without a file-read tool), and go straight to building the playable screens and verifying them in one concise Play pass.

Keep UI assets separate from game world rendering when reporting uploads and assessing the interface.
