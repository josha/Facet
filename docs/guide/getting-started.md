# Getting started

This counter checks installation and mounting. Its default theme is not a
finished design for every product. For product UI, [choose a visual direction](../../skills/use-facet/references/game-themes.md#choose-a-direction)
before building screens, then pass its theme to `Facet.app`.

1. Put the Facet package in ReplicatedStorage.
2. Set `Workspace.PlayerScriptsUseInputActionSystem` to true in the place.
3. Make a LocalScript in StarterPlayerScripts with this content.

```luau
local Facet = require(game.ReplicatedStorage:WaitForChild("Facet"))
local Compose = Facet.Compose
local app = Facet.app({ name = "Counter" })
local UI = app.UI

local function Counter()
    local count = Compose.cell(0)
    return UI.Screen {
        gap = "s",
        UI.Text {
            text = function(use) return `Clicked {use(count)} times` end,
        },
        UI.Button {
            label = "Add one",
            onActivate = function() count:update(function(n) return n + 1 end) end,
        },
    }
end

app.mount(Counter)
script.Destroying:Connect(app.dispose)
```

## What the script does

- `Facet.app()` makes a Compose Roblox runtime and the controls for it.
  `app.UI` is the table of control constructors.
- `app.mount(Counter)` runs the component and mounts its result into a
  ScreenGui in PlayerGui. The ScreenGui also holds a StyleLink to the app
  StyleSheet. The app makes that sheet one time, in PlayerGui, and all its
  mounts share it. `app.mount` returns a stop function.
- `UI.Screen` fills the ScreenGui and pads its content by the `m` spacing
  step. `gap = "s"` puts the `s` step between the children. See
  [Layout](../reference/nodes/Layout.md).
- `app.dispose` stops the mounts and disposes the runtime.
- To use a theme package, give it one time: `Facet.app({ theme = package })`.
  The controls and the StyleSheet both use it. See [Styling](styling.md).

`Facet.app` uses only public pieces: `Facet.Roblox.createRuntime`,
`Facet.controls`, `Facet.themes.createStyleSheet`, `runtime.mount` and a
StyleLink. When you need a different root, use these pieces directly. See
[Mounting](../reference/nodes/Mounting.md).

## Test a screen without Studio

You can mount a screen headlessly with Lute, from the installed package. You
need three packages side by side: Facet, the Compose that Facet pins, and
[Verify](https://github.com/voidmeld/verify), which supplies the simulated
Roblox engine. Pin Verify as a development dependency in your `pkg.luau`. You
do not need a clone of this repository.

`headless.luau` under the installed package root makes the engine and mounts
screens. It requires no other module. It configures Verify's engine with the
class doubles that Facet's own tests use, so a property that the Roblox class
does not have still stops the test with an error.

Save this script as `tests/counter.luau` and run `lute run tests/counter.luau`:

```luau
local fs = require("@std/fs")
local Lute = require("@verify/src/lute")
local VerifyRoblox = require("@verify/src/roblox")
local ComposeMount = require("@facet/compose_mount")

local FACET, COMPOSE = ".lpm/facet@<commit>", ".lpm/compose@v0.9.2"
local paths = Lute.corpus.discover({
	listDir = fs.listDirectory,
	rules = {
		{ root = FACET, pattern = "%.luau$" },
		{ root = COMPOSE .. "/src", pattern = "%.luau$" },
	},
})
local sources = ComposeMount.preload(paths, { exists = fs.exists, readFile = fs.readFileToString })
local loader = Lute.loader.new({ files = ComposeMount.files(FACET, COMPOSE, sources) })
local Facet = loader.require(FACET)
local Headless = loader.require(FACET .. "/headless")
local Compose = Facet.Compose

local world = Headless.world({ lute = Lute, roblox = VerifyRoblox })
local playerGui = world.new("Folder")
local app = Facet.app({
	runtime = Facet.Roblox.createRuntime(world.engine),
	types = world.types,
	parent = playerGui,
})

local function Counter(UI)
	local count = Compose.cell(0)
	return UI.Screen "Counter" {
		UI.Text "Count" {
			text = function(use) return `Count: {use(count)}` end,
		},
		UI.Button "Add" {
			label = "Add one",
			onActivate = function()
				count:update(function(n) return n + 1 end)
			end,
		},
	}
end

local stop, gui = app.mount(function()
	return Counter(app.UI)
end)
local screen = gui:FindFirstChild("Counter")
screen:FindFirstChild("Add", true).Activated:Fire()
assert(screen:FindFirstChild("Count", true).Text == "Count: 1")
stop()
app.dispose()
app.runtime:dispose()
assert(#playerGui:GetChildren() == 0)
```

- The [headless loader](../reference/api.md#headless-lute-loading) owns the
  `ComposeMount` mapping. Verify's loader gives the loaded code the Roblox
  globals `warn`, `getfenv` and `typeof` that Lute does not have.
- `ComposeMount.preload` reads every source before the loader starts. Facet
  loads some modules at their first use. A file read then would yield inside a
  metamethod, and Lute stops with `attempt to yield across metamethod/C-call
  boundary`. Add a rule for your own source root when a screen module must
  load through the same loader.
- `Headless.world(verify, options?)` makes one simulated engine. Give
  `world.engine` to `Facet.Roblox.createRuntime`, and give that runtime to
  `Facet.app`.
- The app needs `types = world.types`, because Lute does not have the Roblox
  datatypes as globals.
- Lute has no PlayerGui. Make a `parent` with `world.new(className)`.
- `app.mount` returns the stop function and the ScreenGui. The app StyleSheet
  stays in the `parent` until `app.dispose()`.
- The app does not dispose a runtime that you give. Call `runtime:dispose()`
  after `app.dispose()`.
- `Counter` takes `UI` as its argument. A component that closes over the
  `UI` of one app stops working when that app is disposed.
- `Activated:Fire()` sends the event that a click or a gamepad press sends.
  `world.environment.poke(object, property, value)` sets a property that only
  the engine writes, such as `AbsoluteSize`. `world.step(seconds, frames?)`
  moves the virtual clock and runs each frame phase and the frame signal.

### Mount every screen and check teardown

`Headless.mountEach(Facet, world, screens, options?)` is a smoke test for a
whole interface. `screens` maps a name to a function
`(UI, presented, app) -> Instance`. For each name, in name order, it:

1. makes a parent, a runtime and an app with `motionLevel = "none"`, a
   `GuiService` and a `UserInputService`;
2. mounts the function. `presented` is a boolean cell that starts `false`;
3. steps the clock, sets `presented` to `true`, steps, sets it to `false`
   and steps again, so a Sheet or a Dialog that binds `isPresented` to it
   opens and closes;
4. stops the mount, disposes the app and the runtime, and compares the live
   objects and connections of the engine with the count before the mount.

Add this to the end of the same script:

```luau
local report = Headless.mountEach(Facet, world, {
	Counter = function(UI) return Counter(UI) end,
	Shop = function(UI, presented)
		return UI.Sheet "Shop" { isPresented = presented, title = "Shop",
			content = function() return UI.Button "Buy" { label = "Buy" } end }
	end,
})
assert(report.ok, report.text)
```

`report.ok` is false when a screen raises an error or returns nothing, a
Sheet, an Alert or another surface fails to build its content, a screen leaves
an object under its parent, or it leaves an object or a connection alive. `report.text` has one line
for each screen: `ok Name` or `FAILED Name: reason`. `report.results` has the
`name`, `ok`, `failures` and `leaked = { live, connections }` of each screen.
`options.settle` is the seconds of each step (default `1`), `options.frames`
the frames in it (default `8`) and `options.app` adds or replaces `Facet.app`
options, such as a `theme`. An `onError` in `options.app` still gets each
build failure, after the report records it. Write each screen as a function of `UI`, as above,
so that the same function mounts here and in the game.

A headless test proves state, events, structure and cleanup. It does not prove
native layout, `StyleSheet` paint, text measurement, device input or engine
performance. Those need a Studio check; in Play,
[`Facet.review.screens`](../reference/nodes/Review.md#review) opens each screen for a
design review.

Inside a clone of this repository, put a spec under `tests/`, add it to
`tests/plan.json` and run it with `lute run tools/facet gate spec <name>`. The
specs load `tests/lib/native_engine.luau`, which adds test-only probes to the
same `Headless.world`. The [standalone consumer test](../../tests/native_gallery.verify.luau)
mounts the screen module of `examples/consumer` in that way.

## Using Facet in a game that already uses Compose

`Facet.Compose` is a pinned copy of Compose. It is only the default for a game
that does not bring its own Compose. If your game requires its own Compose, the
game and Facet must use the same Compose instance. Two instances
make two reactive graphs, two schedulers and two owner trees. A control then
does not reliably update when your cell changes, and its cleanup does not
belong to your owner.

Bind Facet to your Compose one time. Use the bound table everywhere:

```luau
local Compose = require(game.ReplicatedStorage.Packages.Compose.core)
local ComposeRoblox = require(game.ReplicatedStorage.Packages.Compose.roblox)
local Facet = require(game.ReplicatedStorage.Packages.Facet).bind(Compose, ComposeRoblox)

local app = Facet.app()
local UI = app.UI
local enabled = Compose.cell(false)
app.mount(function()
    return UI.Screen {
        UI.Toggle { value = enabled, label = "Music" },
    }
end)
```

- Give the core module and the Roblox module from the same Compose copy.
- If the game renders Design documents, give the third argument
  `{ design = ComposeDesign, editor = function() return ComposeDesignEditor end }`.
  Facet loads the editor only for Design authoring.
- A Compose release does not need a Facet release. Pin Compose yourself.
  Facet stops only for a Compose that is older than it needs. See the
  [version check](../reference/nodes/Your-own-Compose.version.md).
- `app` of the bound table makes its runtime with that Roblox module. If you
  make the runtime yourself, use that Roblox module and give the runtime to
  `Facet.app({ runtime = runtime })`.
- The Facet tests use the commit in `Facet.COMPOSE_COMMIT`. Facet supports a
  later commit when it keeps the functions that Facet uses. `bind` stops with an
  error that names a missing function.
- When a runtime or a cell from a different Compose instance reaches a control,
  the control stops with an error that names the control. The error tells you
  to use `Facet.bind`.

The [API reference](../reference/nodes/Your-own-Compose.md) gives the full
contract.

## Cleanup

Use Compose cleanup for external subscriptions that a component makes. The stop
function from `app.mount` releases its component. `app.dispose()` releases every
mount of the app and the runtime that the app made. A runtime that you give to
the app stays yours. Call `runtime:dispose()` on it after `app.dispose()`.

The runtime methods `dispose` and `batch` use a colon: `runtime:dispose()`. The
fields of the app use a dot: `app.mount`, `app.dispose`. See
[Call style](../reference/nodes/Call-style.md).

You can make persistent model cells outside the mounted component. See
[Components](components.md) for state and ownership.
