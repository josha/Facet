### Your own Compose

<!-- aliases: Your own Compose | your-own-compose -->

A game that already uses Compose must use one Compose instance for its state
and for Facet. Two instances make two reactive graphs. A value from one graph
does not reliably update a reader in the other graph.

The Compose copy inside Facet is only the default for a game that does not
bring its own Compose. A game with its own Compose calls `Facet.bind` one time
at startup and uses the bound table everywhere:

```luau
local Packages = game.ReplicatedStorage.Packages
local Compose = require(Packages.Compose.core)
local ComposeRoblox = require(Packages.Compose.roblox)
local ComposeDesign = require(Packages.Compose.design)
local Facet = require(Packages.Facet).bind(Compose, ComposeRoblox, {
	design = ComposeDesign,
	editor = function()
		return require(Packages.Compose["design-editor"])
	end,
})
local runtime = ComposeRoblox.createRuntime()
local UI = Facet.controls(runtime)
```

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
modules of the default copy, and the Design library makes its cells with your
Compose.

The default `Facet` table is made the first time that you read one of its
fields other than `bind`, `VERSION` and `COMPOSE_COMMIT`. A game that calls
`bind` does not make it.

A Compose release does not need a Facet release. Pin Compose in your own
`pkg.luau` and update it when you want. Facet makes a release with a newer
default copy only when Facet itself needs a newer Compose.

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
