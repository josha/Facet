--!strict
local Nodes = require("./lib/nodes")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local ComposeCore = require("../src/vendor/compose/src/core")
type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
type Use = <T>(ReadOnlyValue<T>) -> T
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local gallery = require("../examples/gallery/client/screen")
local Compose: ComposeModule = Facet.Compose
type Size = { width: number, height: number }
type Fixture = {
	engine: engineLib.Engine,
	target: Folder,
	node: ScreenGui?,
	viewport: Facet.Value<Size>,
}
export type World = ExampleContext & Fixture
local find = Nodes.find
local function findPath(root: Instance, path: string): Instance?
	local cursor: Instance = root
	for name in string.gmatch(path, "[^/]+") do
		local hit = find(cursor, name)
		if hit then
			cursor = hit
		end
	end
	return if cursor.Name == path:match("([^/]+)$") then cursor else nil
end
local function tap(ctx: World, path: string)
	local node = Nodes.as(findPath(assert(ctx.node), path), "TextButton")
	Nodes.fire(node.Activated)
end
local function makeWorld(): World
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local target = engine.new("Folder")
	local viewport = Compose.cell({ width = 800, height = 600 })
	local ctx = Nodes.context {
		Facet = Facet,
		Compose = Compose,
		runtime = runtime,
		Host = Facet.host(runtime),
		types = engine.types,
		inputTarget = target,
		worldTarget = engine.new("Folder"),
		guiService = engine.new("GuiService"),
		viewport = viewport,
		runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
	}
	local fixture: Fixture = {
		engine = engine,
		target = target,
		node = nil,
		viewport = viewport,
	}
	return Nodes.extend(ctx, fixture)
end
type GameScreen = { read screen: () -> Instance }
local function mountGame<G>(
	ctx: World,
	definition: { read build: (ExampleContext) -> G & GameScreen }
): (G & GameScreen, () -> ())
	local game: (G & GameScreen)? = nil
	local stop, node = Nodes.mount(ctx.runtime, function()
		gallery.configure(ctx)
		ctx.UI = Facet.controls(ctx.runtime, {
			types = ctx.types,
			environment = {
				viewportSize = Compose.formula(function(use: Use): Vector2?
					local v = use(ctx.viewport)
					return ctx.types.Vector2.new(v.width, v.height)
				end),
			},
			motionLevel = Compose.formula(function(use: Use): "normal" | "limited" | "none"
				return if ctx.reducedMotion and use(ctx.reducedMotion) then "none" else "normal"
			end),
		})
		local built = definition.build(ctx)
		game = built
		return ctx.Host.ScreenGui "GameScreen" { built.screen() }
	end, ctx.target, "ScreenGui")
	ctx.node = node
	return assert(game), function()
		stop()
		ctx.runtime:dispose()
	end
end

return {
	Compose = Compose,
	find = find,
	findPath = findPath,
	tap = tap,
	makeWorld = makeWorld,
	mountGame = mountGame,
}
