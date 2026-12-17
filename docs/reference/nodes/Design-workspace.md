# Host Design workspace

Use `Facet.composeDesign(options)` to open registered components in Facet's
Compose Design workspace. Supply the `Facet.DesignRegistered` entries that
`Facet.DesignContext.designs` accepts. Names must be distinct from Facet kinds.

`Facet.DesignStudioOptions` accepts these optional fields.

| Field | Contract |
| --- | --- |
| `registry` | Map from Design name to `Facet.DesignRegistered`. Without a registry, `edit` opens any named Design. |
| `samples` | Ordered list of `Facet.DesignStudioSample`: `{ design, name, props, bindings? }`. `props` maps contract fields to Design literals. Each registered Design needs at least one sample. |
| `slotSamples` | Map by linked Design name and slot id. Factories take the projected `Facet.DesignLibrary` and `Facet.DesignStudioStage` and return fresh children. Missing required slots show placeholders. |
| `stages` | Ordered list of `Facet.DesignStudioStage` device profiles. The default is Compose's device list. Profiles include size, insets, input mode and text scale. |
| `resolution` | `{ X, Y }` with finite positive pixel dimensions. It opens one canvas at that logical resolution. Supply `resolution` or `stages`. |
| `theme` | Base `Facet.ReadOnlyThemePackage`. The default is Facet Neutral. |
| `themes` | Ordered list of base palette names or `Facet.DesignStudioTheme` entries: `{ name, theme }`. Entries register full packages and use their default palette. The default list is all base palettes, or `"Light"`, then `"Dark"` without a host package. |
| `textSizes` | Ordered list of `"Medium"`, `"Large"`, `"Larger"` and `"Largest"`. The default is all four, in that order. |
| `extension` | `Facet.DesignExtension` with the game's own kinds and prelude. |
| `tokens` | `{ path, require }` for the game's design tokens. |
| `resolveToken` | `(name) -> Facet.DesignResolved` that gives the canvas each token's value. |
| `tokenPaths` | List of token names the inspector offers. |
| `capture` | `(name, frame: Facet.DesignStudioFrame) -> { string }` callback. The host saves the frame and returns its file paths. |

Options need a registry with samples, an extension, tokens or slot samples. Lists must be nonempty. Stage ids and preview choices must be unique.
Theme names must be nonempty. Unknown names fail with a clear error.
Sample choices use `design/name`; the combined name must be unique.
Sample props must match the registered contract. Omitted props use the
contract's preview defaults. Samples belong to the host, outside Design source.

See [samples and themes](Design-workspace.samples.md) for examples. Sample
selection preserves authored source. Theme selection updates the mounted
StyleSheet and control theme. It preserves instances, source and undo history.
Explicit edit commands change the authored document.

Every kind builds inside the workspace controls' `provide`. In a build,
`Facet.controls(runtime)` for the workspace runtime returns those controls.
They read the selected theme, so host metrics such as motion durations resolve
in each stage.

`kit.edit(parent, designName)` mounts the first registered sample under
the host's `parent` with one Compose runtime. It creates no ScreenGui.

The selected palette supplies the preview surface. Icon choices come
from `options.theme` or the first preview theme and stay fixed when
you switch previews. Overlays stay inside the device. For a ScreenGui host,
use sibling Z ordering so the dialog body paints above its background.

The returned `Facet.DesignStudioEditor` is Compose's editor handle. See
[workspace commands](Design-workspace.commands.md) for its `execute` and
`canvas` APIs.

Close, its visible control, and `dispose()` release the editor and its runtime
once. After the Close command, Read reports `closed = true` and later edit
commands fail.

Without options, `Facet.composeDesign()` opens the base Facet library with a
Screen document. It returns the same editor handle. `edit` also accepts
Compose's optional source `link`; the editor owns its subscription and cleanup.
