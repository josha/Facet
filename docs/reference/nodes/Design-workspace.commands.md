# Host Design workspace commands

The returned `Facet.DesignStudioEditor` is Compose's editor handle. Use its
`execute` and `canvas` APIs. These commands use the same actions as the visible
controls:

| Task | Command |
| --- | --- |
| Read selections, available choices and errors | `{ action = "Read" }` |
| Open another Design and sample | `{ action = "Preview", name = "Sample", choice = "Emblem/Ready" }` |
| Select a stage | `{ action = "Device", id = "phone-portrait" }` |
| Select a theme | `{ action = "Preview", name = "Theme", choice = "Dark" }` |
| Select a text size | `{ action = "Preview", name = "Text size", choice = "Largest" }` |
| Capture the selected frame | `{ action = "Capture", name = "EmblemReady" }` |
| Close the workspace | `{ action = "Close" }` |

`Facet.DesignStudioResult` is Compose's structured command result. Check `ok`
and `problem`. `design`, `device` and `previews` report the current selections.
`devices` and `previewChoices` list the available choices. Capture returns the
host's paths in `files`. Without a capture callback, Capture reports a problem.
`canvas.current()` returns the selected frame; `canvas.frames()` returns the
frames built so far.

See [host Design workspace](Design-workspace.md) for the options and lifetime.
