### Your own Compose

<!-- aliases: Your own Compose | your-own-compose -->

A game must use one Compose instance for its state and for Facet. Two
instances make two reactive graphs that do not update each other.

Facet requires Compose from `vendor/compose/src` under its own module, and it
does not ship a copy there in source. `lute pkg install` installs the Compose
release that Facet pins beside Facet. Mount that Compose's `src` once, at
`vendor/compose/src` under Facet, and require it from there in your own code. Facet and the game then share
one Compose and one set of types, so `Facet.Runtime` and the other Compose types
that Facet exports are the types of your Compose:

```json
"Facet": {
	"$path": "Packages/facet",
	"vendor": { "$className": "Folder", "compose": {
		"$className": "Folder", "src": { "$path": "Packages/compose/src" } } }
}
```

```luau
local Packages = game.ReplicatedStorage.Packages
local Facet = require(Packages.Facet)
local runtime: Facet.Runtime = Facet.Roblox.createRuntime()
local UI = Facet.controls(runtime)
```

`Facet.Compose` and `Facet.Roblox` are the Compose that you mounted, so game
code can use them or require the same modules from the mount.

That is the whole setup. Do not call `Facet.bind`: Facet already runs on the
Compose that you mounted, and `Facet.design()` uses its Design module.

Facet does not require the Compose Design editor. An authoring project that
opens `Facet.composeDesign` supplies it once:
`Facet.designEditor(function() return ComposeDesignEditor end)`, and mounts
Compose's `design-editor` beside `src` in `vendor/compose`, so the editor uses
the same Compose. Without it, `composeDesign` stops with an error that says this.
A shipped game mounts only `src`.

Facet's Roblox model release bundles the pinned Compose `src` at
`vendor/compose/src`.

`Facet.bind` remains for games that call it. They still mount Compose under
Facet for its types.

`Facet.bind(Compose, Roblox, designs?)` returns a table with the same fields as
`Facet`. Its `Compose` and `Roblox` fields are the modules that you give. Its
controls, themes, motion and Design library use only those modules. They do not
call a function of the default copy.

The third argument is optional. Give it when the game renders Design documents
or opens `Facet.composeDesign`:

- `design` is the Compose Design module. `Facet.design().Design` returns it, and
  the Design library makes its cells with your Compose.
- `editor` is a function that returns the Compose Design editor module, the
  same as `designEditor` on the bound table. Facet calls it only in
  `Facet.composeDesign`.

Without the third argument, `design()` uses the mounted Design module.

The default `Facet` table is made the first time that you read one of its
fields other than `bind`, `VERSION`, `COMPOSE_COMMIT` and `COMPOSE_VERSION`. A
game that calls `bind` does not make it.

A Compose patch release does not need a Facet release. Pin Compose in your own
`pkg.luau` inside the release line of `Facet.COMPOSE_VERSION`. Facet stops with
an error for any other version: see the
[version check](Your-own-Compose.version.md).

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
