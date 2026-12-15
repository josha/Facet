### Your own Compose

<!-- aliases: Your own Compose | your-own-compose -->

A game that already uses Compose must use one Compose instance for its state
and for Facet. Two instances make two reactive graphs. A value from one graph
does not reliably update a reader in the other graph.

Facet requires Compose from `vendor/compose` under its own module, and it does
not ship a copy there in source. `lute pkg install` installs the Compose release
that Facet pins beside Facet. Mount that Compose once, at `vendor/compose` under
Facet, and require it from there in your own code. Facet and the game then share
one Compose and one set of types, so `Facet.Runtime` and the other Compose types
that Facet exports are the types of your Compose:

```json
"Facet": {
	"$path": "Packages/facet",
	"vendor": { "$className": "Folder", "compose": { "$path": "Packages/compose/src" } }
}
```

```luau
local Packages = game.ReplicatedStorage.Packages
local Compose = require(Packages.Facet.vendor.compose.core)
local ComposeRoblox = require(Packages.Facet.vendor.compose.roblox)
local ComposeDesign = require(Packages.Facet.vendor.compose.design)
local Facet = require(Packages.Facet).bind(Compose, ComposeRoblox, {
	design = ComposeDesign,
})
local runtime: Facet.Runtime = ComposeRoblox.createRuntime()
local UI = Facet.controls(runtime)
```

Facet's Roblox model release bundles the Compose release that Facet pins at
`vendor/compose`, for a game that does not bring its own.

A game that mounts Compose somewhere else calls `Facet.bind` one time at startup
and uses the bound table everywhere. `bind` checks the functions that Facet uses,
not the whole module type, so modules from any copy type-check. Facet's exported
Compose types still come from the Compose under `vendor/compose`.

`Facet.bind(Compose, Roblox, designs?)` returns a table with the same fields as
`Facet`. Its `Compose` and `Roblox` fields are the modules that you give. Its
controls, themes, motion and Design library use only those modules. They do not
call a function of the default copy.

The third argument is optional. Give it when the game renders Design documents
or opens `Facet.composeDesign`:

- `design` is the Compose Design module. `Facet.design().Design` returns it, and
  the Design library makes its cells with your Compose.
- `editor` is a function that returns the Compose Design editor module. Facet
  calls it only in `Facet.composeDesign`, or when a Design library gets a `host`
  and needs the 3D kinds. A game that does not author designs does not load the
  editor.

Without the third argument, `design()` and `composeDesign` use the Design
modules of the Compose under `vendor/compose`. A shipped game gives `design`
and no `editor`, so it never loads the Design editor.

The default `Facet` table is made the first time that you read one of its
fields other than `bind`, `VERSION` and `COMPOSE_COMMIT`. A game that calls
`bind` does not make it.

A Compose release does not need a Facet release. Pin Compose in your own
`pkg.luau` and update it when you want. Facet makes a release with a newer
pinned Compose only when Facet itself needs a newer Compose.

Give all modules from the same Compose copy. Make the runtime with that
`Roblox` module.

`bind` rules:

- The Facet tests use the Compose commit in `COMPOSE_COMMIT`. Facet supports a
  later Compose commit when it keeps the functions that Facet uses and their
  behavior.
- `bind` stops with an error when the Compose module does not have a function
  that Facet uses. The error names the function and the tested commit. `bind`
  cannot find a change in behavior. Run your tests when you change Compose.
- A control stops with an error that names the control when no owner of its
  Compose instance is active. This occurs when you build a control outside
  `runtime.mount`, or when the runtime comes from a different Compose instance.
- A control stops with an error that names the control and the option when an
  option is a cell or formula from a different Compose instance. `read` of a
  value from a different Compose instance also stops with an error.
