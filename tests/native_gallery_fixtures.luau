--!strict
local Nodes = require("./lib/nodes")
local Facet = require("../src")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
local galleryModules = require("./lib/gallery_modules")
type Use = Facet.Use
local engineLib = require("./lib/native_engine")
local gallery = require("../examples/gallery/client/screen")
local Compose: ComposeModule = Facet.Compose
local function configureControls(ctx: ExampleContext): ()
	ctx.UI = Facet.controls(ctx.runtime, {
		types = ctx.types,
		viewport = ctx.viewport,
		guiService = ctx.guiService,
		motionLevel = Compose.formula(function(use: Use): "normal" | "limited" | "none"
			return if ctx.reducedMotion and use(ctx.reducedMotion) then "none" else "normal"
		end),
	})
end
local function nativeContext(width: number?, height: number?)
	local engine = engineLib.new()
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local viewport = Compose.cell({ width = width or 1280, height = height or 720 })
	local target = engine.new("Folder")
	local guiService = engine.new("GuiService")
	local ctx = Nodes.context {
		Facet = Facet,
		Compose = Compose,
		runtime = runtime,
		Host = Facet.host(runtime),
		types = engine.types,
		viewport = viewport,
		inputTarget = target,
		worldTarget = engine.new("Folder"),
		guiService = guiService,
		runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
	}
	configureControls(ctx)
	return ctx, engine, target, viewport
end
local load = galleryModules.load
local find = Nodes.find
local function capture<G>(build: (ExampleContext) -> G)
	local current: G? = nil
	return function(ctx: ExampleContext): G
		local result = build(ctx)
		current = result
		return result
	end, function(): G
		return assert(current)
	end
end
type Screen = { read screen: () -> Instance, read dispose: (() -> ())? }
local function mountExample<G>(definition: { read build: (ExampleContext) -> G & Screen })
	local ctx, engine, target = nativeContext()
	local built: (G & Screen)? = nil
	local scope: ExampleContext = ctx
	local runtime: Facet.Runtime = ctx.runtime
	local stop, node = Nodes.mount(runtime, function(): Instance
		gallery.configure(scope)
		configureControls(scope)
		local result = definition.build(scope)
		built = result
		if result.dispose then
			Compose.cleanup(result.dispose)
		end
		return result.screen()
	end, target, "GuiObject")
	return assert(built), node, stop, ctx, engine, target
end

return {
	Compose = Compose,
	configureControls = configureControls,
	nativeContext = nativeContext,
	load = load,
	find = find,
	capture = capture,
	mountExample = mountExample,
}
