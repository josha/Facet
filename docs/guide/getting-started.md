# Getting started

This counter verifies installation and mounting. For product UI, [choose a visual direction](../../skills/use-facet/references/game-themes.md#choose-a-direction) first and pass its theme to `Facet.app`.

1. Put the Facet package in ReplicatedStorage.
2. Set `Workspace.PlayerScriptsUseInputActionSystem` to true.
3. Add a LocalScript in StarterPlayerScripts with this code.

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

- `Facet.app()` creates a Compose Roblox runtime and `app.UI` controls.
- `app.mount(Counter)` mounts into a PlayerGui ScreenGui with a StyleLink to one shared app StyleSheet in PlayerGui, returning a stop function.
- `UI.Screen` fills the ScreenGui with `m` padding and `gap = "s"`. See [Layout](../reference/nodes/Layout.md).
- `app.dispose` stops mounts and disposes the runtime.
- Pass a theme once via `Facet.app({ theme = package })` for controls and StyleSheet. See [Styling](styling.md).

`Facet.app` composes only public pieces (`Facet.Roblox.createRuntime`, `Facet.controls`, `Facet.themes.createStyleSheet`, `runtime.mount`, StyleLink). Use them directly for custom roots; see [Mounting](../reference/nodes/Mounting.md).

## Test a screen without Studio

Mount screens headlessly in Lute using Facet, its pinned Compose, and [Verify](https://github.com/voidmeld/verify) (pinned as a dev dependency in `pkg.luau`). `headless.luau` at the package root configures Verify with Facet's class doubles so invalid Roblox properties still error.

Save as `tests/counter.luau` and run `lute run tests/counter.luau`:

```luau
local fs = require("@std/fs")
local Lute = require("@verify/src/lute")
local VerifyRoblox = require("@verify/src/roblox")
local ComposeMount = require("@facet/compose_mount")

local FACET, COMPOSE = ".lpm/facet@<commit>", ".lpm/compose@v0.10.2"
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

- [Headless Lute loading](../reference/api.md#headless-lute-loading) owns `ComposeMount`; Verify's loader supplies `warn`, `getfenv`, and `typeof`.
- `ComposeMount.preload` reads files upfront so lazy-loaded Facet modules do not yield across metamethod/C-call boundaries; add a rule for your own screen roots.
- `Headless.world(verify, options?)` creates `world.engine`, `world.types` (Lute lacks Roblox datatype globals), and `world.new(className)` for `parent`.
- `app.mount` returns `(stop, gui)`. The StyleSheet stays in `parent` until `app.dispose()`. Caller-supplied runtimes need `runtime:dispose()` after `app.dispose()`.
- Pass `UI` into `Counter` instead of closing over an app's `UI`.
- Drive interaction with `Activated:Fire()`, `world.environment.poke(object, property, value)`, and `world.step(seconds, frames?)`.

### Mount every screen and check teardown

`Headless.mountEach(Facet, world, screens, options?)` smoke-tests `screens` (`(UI, presented, app) -> Instance`) in name order:

1. Creates a parent, runtime, and app (`motionLevel = "none"`, `GuiService`, `UserInputService`).
2. Mounts the screen with `presented` starting at `false`.
3. Steps, toggles `presented` to `true`, steps, toggles to `false`, and steps again.
4. Stops, disposes app and runtime, and checks live object and connection counts.

Append to the same script:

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

`report.ok` fails on errors, empty returns, surface build failures, or leaked objects/connections. `report.text` lists `ok Name` or `FAILED Name: reason`; `report.results` gives `{ name, ok, failures, leaked = { live, connections } }`. Options: `settle` (default `1`), `frames` (default `8`), and `app` (`Facet.app` overrides; `onError` still fires after recording).

Headless tests verify state, events, structure, and cleanup, not layout, `StyleSheet` paint, text measurement, input, or performance—check those in Studio with [`Facet.review.screens`](../reference/nodes/Review.md#review). In a repo clone, add specs under `tests/`, register in `tests/plan.json`, and run `lute run tools/facet gate spec <name>` using `tests/lib/native_engine.luau` (see [native_gallery.verify.luau](../../tests/native_gallery.verify.luau)).

## Using Facet in a game that already uses Compose

`Facet.Compose` is a pinned default. Never mix two Compose instances (they split reactive graphs, schedulers, and owners). Bind Facet once to your Compose and use the bound table everywhere:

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

- Pass `core` and `roblox` from the same Compose copy; for Design docs, pass `{ design = ComposeDesign, editor = function() return ComposeDesignEditor end }` as the third argument.
- Pin Compose yourself; `bind` checks minimum compatibility ([version check](../reference/nodes/Your-own-Compose.version.md), tested against `Facet.COMPOSE_COMMIT`) and errors on missing functions.
- Pass custom runtimes created from that same Roblox module to `Facet.app({ runtime = runtime })`. Mismatched runtimes or cells error naming the control and `Facet.bind`. See [Your own Compose](../reference/nodes/Your-own-Compose.md).

## Cleanup

Register external subscriptions with `Compose.cleanup`. `app.mount`'s stop releases one mount; `app.dispose()` releases all mounts and app-created runtimes. Dispose caller-owned runtimes after `app.dispose()`. Runtime methods use a colon (`runtime:dispose()`, `runtime:batch()`); app fields use a dot (`app.mount`, `app.dispose`). See [Call style](../reference/nodes/Call-style.md) and [Components](components.md).
