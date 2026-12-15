# Host Design workspace

Use `Facet.composeDesign(options)` to open registered components in Facet's
Compose Design workspace. Supply the `Facet.DesignRegistered` entries that
`Facet.DesignContext.designs` accepts. Names must be distinct from Facet kinds.

`Facet.DesignStudioOptions` has these fields:

| Field | Contract |
| --- | --- |
| `registry` | Optional map from Design name to `Facet.DesignRegistered`. Without a registry, `edit` opens any named Design. |
| `samples` | Optional ordered list of `Facet.DesignStudioSample`: `{ design, name, props, bindings? }`. `props` maps contract fields to Design literals. Each registered Design needs at least one sample. |
| `stages` | Optional ordered list of `Facet.DesignStudioStage` device profiles. The default is Compose's device list. Profiles include size, insets, input mode and text scale. |
| `resolution` | Optional `{ X, Y }` with finite positive pixel dimensions. It opens one canvas at that logical resolution. Supply `resolution` or `stages`. |
| `theme` | Optional base `Facet.ReadOnlyThemePackage`. The default is Facet Neutral. |
| `themes` | Optional ordered list of base palette names or `Facet.DesignStudioTheme` entries: `{ name, theme }`. Entries register full packages and use their default palette. The default list is all base palettes, or `"Light"`, then `"Dark"` without a host package. |
| `textSizes` | Optional ordered list of `"Medium"`, `"Large"`, `"Larger"` and `"Largest"`. The default is all four, in that order. |
| `extension` | Optional `Facet.DesignExtension` with the game's own kinds and prelude, as `Facet.design().library` takes it. |
| `tokens` | Optional `{ path, require }` for the game's design tokens, as `Facet.design().library` takes it. |
| `resolveToken` | Optional `(name) -> Facet.DesignResolved` that gives the canvas each token's value, as Compose's editor takes it. |
| `tokenPaths` | Optional list of token names the inspector offers. |
| `capture` | Optional `(name, frame: Facet.DesignStudioFrame) -> { string }` callback. The host saves the frame and returns its file paths. |

Options need a registry with samples, an extension or tokens. Lists must be nonempty. Stage ids and preview choices must be unique.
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

Call `kit.edit(parent, designName)` with the existing host container and a
registered Design name. It opens that Design's first sample. The workspace
creates one Compose runtime and mounts its editor under `parent`. It creates
no host ScreenGui. The host keeps ownership of `parent`.

The preview uses the selected palette's surface behind transparent content.
The Design library includes icon names from `options.theme`. If you omit it,
the library uses the first preview theme. Switching previews changes the
paint and keeps the same set of icon choices.

The returned `Facet.DesignStudioEditor` is Compose's editor handle. See
[workspace commands](Design-workspace.commands.md) for its `execute` and
`canvas` APIs.

Close, its visible control, and `dispose()` release the editor and its runtime
once. After the Close command, Read reports `closed = true` and later edit
commands fail.

Without options, `Facet.composeDesign()` opens the base Facet library with a
Screen document. It returns the same editor handle. `edit` also accepts
Compose's optional source `link`; the editor owns its subscription and cleanup.
