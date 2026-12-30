--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Roblox = require("./lib/native_engine").types
local Compose: ComposeModule = Facet.Compose
local adaptive = Facet.adaptive
local function world(
	services: Nodes.Fields?,
	options: Nodes.Fields?,
	engineOptions: engineLib.Options?,
	setup: { phases: boolean }?
)
	local engine = engineLib.new(engineOptions)
	if setup and not setup.phases then
		engine.phase = nil
	end
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
	local gui = engine.new("GuiService")
	local input = engine.new("UserInputService")
	local frames = { Heartbeat = engine.environment.newSignal() }
	local config: ControlOptions = {
		types = engine.types,
		guiService = gui,
		userInputService = input,
		services = { GuiService = gui, UserInputService = input, RunService = Nodes.service(frames, "RunService") },
	}
	Nodes.merge(config.services, services)
	Nodes.merge(config, options)
	local UI = Facet.controls(runtime, config)
	return {
		engine = engine,
		runtime = runtime,
		UI = UI,
		gui = gui,
		input = input,
		frames = frames,
		Enum = engine.types.Enum,
		stop = function()
			runtime:dispose()
		end,
	}
end
local function owned(runtime: ComposeRuntime, body: () -> ()): () -> ()
	local owner = Compose.createRootOwner(function()
		body()
	end, runtime.reactor)
	return function()
		owner.dispose()
	end
end
type World = typeof(world())
local function renderStep(w: World)
	return assert(w.engine.phase)("RenderStep", w.Enum.RenderPriority.Last.Value)
end
local function fixture(setup: { phases: boolean }?)
	local state = { live = true }
	local camera = Nodes.service({
		NearPlaneZ = -0.5,
		ViewportSize = Roblox.Vector2.new(800, 600),
		WorldToViewportPoint = function(_: unknown, p: Vector3)
			return { X = 400 + p.X * 100 / -p.Z, Y = 300 - p.Y * 100 / -p.Z, Z = -p.Z }
		end,
	}, "Camera")
	local scene = Nodes.service({ CurrentCamera = camera }, "Workspace")
	local part = Nodes.service({
		CFrame = Roblox.CFrame.new(0, 0, -10),
		Size = Roblox.Vector3.new(4, 2, 2),
		IsA = function(_: unknown, name: string)
			return name == "BasePart"
		end,
		IsDescendantOf = function(_: unknown, root: Instance)
			return root == scene and state.live
		end,
	}, "Part")
	local w = world({ Workspace = scene }, nil, nil, setup)
	return w, scene, part, state
end
local function box(w: World, parent: Instance, position: Vector2, size: Vector2)
	local node = w.engine.new("Frame")
	w.engine.environment.poke(node, "AbsolutePosition", position)
	w.engine.environment.poke(node, "AbsoluteSize", size)
	node.Parent = parent
	return node
end

return {
	Compose = Compose,
	adaptive = adaptive,
	world = world,
	owned = owned,
	renderStep = renderStep,
	fixture = fixture,
	box = box,
}
