--!strict
local Verify = require("@verify/src/core")
local Roblox = require("@verify/src/roblox")
local Facet = require("../src")
local context = require("../src/ui/context")
local sessionOf = require("../src/ui/drag_session")
local worldOf = require("../src/ui/drag_world")
local engines = require("./lib/native_engine")
local actions = require("./lib/actions")
local pointerInput = require("./lib/pointer_input")
local function fixture(test: Verify.Context, level: ("normal" | "limited" | "none")?, inert: boolean?)
	local engine, bridge = engines.new()
	local runtime = Facet.Roblox.createRuntime(engine)
	local world: Workspace = engine.new("Workspace")
	local screen: ScreenGui = engine.new("ScreenGui")
	local input: UserInputService = engine.new("UserInputService")
	local gui: GuiService = engine.new("GuiService")
	local parent: Folder = engine.new("Folder")
	parent.Parent = engine.new("DataModel")
	screen.Parent = parent
	local camera: Camera = engine.new("Camera")
	camera.CFrame = engine.types.CFrame.lookAt(engine.types.Vector3.new(2, 20, 6), engine.types.Vector3.new(2, 0, 0))
	engine.environment.poke(Roblox.assertInstance(camera), "ViewportSize", engine.types.Vector2.new(800, 600))
	camera.Parent = world
	world.CurrentCamera = camera
	local config: Facet.ControlOptions = {
		types = engine.types,
		motionLevel = level or "normal",
		inputParent = if inert then nil else screen,
		userInputService = input,
		guiService = gui,
		services = { Workspace = world },
	}
	local ctx = context(Facet.Compose, runtime, config)
	local session = sessionOf(ctx)
	local Host = Facet.host(runtime)
	local source: BasePart = engine.new("Part")
	source.Anchored = true
	source.CFrame = engine.types.CFrame.new(0, 1, 0)
	source.Size = engine.types.Vector3.new(2, 1, 2)
	source.Parent = world
	local focus: GuiObject = engine.new("TextButton")
	focus.Parent = screen
	local target: BasePart = engine.new("Part")
	target.CFrame = engine.types.CFrame.new(4, 0, 0)
	target.Size = engine.types.Vector3.new(2, 1, 2)
	target.Parent = world
	local goal = engine.types.CFrame.new(4, 1, 0)
	local drops: { Facet.DropInfo } = {}
	local starts, ends, enters, leaves = 0, 0, 0, 0
	local options: Facet.WorldDragOptions = { plane = engine.types.CFrame.identity, lift = 0.5, focusTarget = focus }
	local spec: Facet.DraggableSpec = {
		payload = "tile",
		world = options,
		onStart = function()
			starts += 1
		end,
		onEnd = function()
			ends += 1
		end,
	}
	local nativeBeforeMount = engine.census()
	local registrations = function(): number
		return 0
	end
	local stop = runtime.mount(function()
		local owner = assert(Facet.Compose.currentOwner())
		registrations = function(): number
			return Facet.Compose.owner.size(owner)
		end
		worldOf(ctx, source, spec, session)
		session.register(target, {
			worldPlacement = goal,
			onEnter = function()
				enters += 1
			end,
			onLeave = function()
				leaves += 1
			end,
			onDrop = function(payload: unknown, info: Facet.DropInfo): boolean
				Verify.expect(payload):toBe("tile")
				table.insert(drops, info)
				return true
			end,
		})
		return Host.Folder { Name = "WorldDragOwner" }
	end, parent)
	test:defer(function()
		stop()
		runtime:dispose()
		world:Destroy()
		parent:Destroy()
		input:Destroy()
		gui:Destroy()
	end)
	return {
		engine = engine,
		runtime = runtime,
		ctx = ctx,
		world = world,
		screen = screen,
		input = input,
		gui = gui,
		source = source,
		target = target,
		focus = focus,
		session = session,
		options = options,
		goal = goal,
		drops = drops,
		stop = stop,
		nativeBeforeMount = nativeBeforeMount,
		registrations = registrations,
		counts = function()
			return { starts = starts, ends = ends, enters = enters, leaves = leaves }
		end,
		screenOf = function(part: BasePart): Vector2
			local point = camera:WorldToScreenPoint(part.Position)
			return engine.types.Vector2.new(point.X, point.Y)
		end,
		mouse = function(x: number, y: number)
			for _, node in screen:GetDescendants() do
				if node:IsA("InputAction") and node.Name == "MousePosition" then
					node:Fire(engine.types.Vector2.new(x, y))
				end
			end
		end,
		primary = function(down: boolean)
			assert(actions.find(screen, "FacetPointer", "MousePrimary")):Fire(down)
		end,
		fire = function(name: string, event: InputObject, processed: boolean?)
			engine.environment.fire(Roblox.assertInstance(input), name, event, processed == true)
		end,
		object = function(kind: Enum.UserInputType, x: number, y: number): InputObject
			return pointerInput.object(engine, {
				UserInputType = kind,
				Position = engine.types.Vector3.new(x, y, 0),
			})
		end,
		begin = function(mode: "pointer" | "armed")
			session.begin(source, {
				payload = spec.payload,
				world = options,
				onStart = spec.onStart,
				onEnd = spec.onEnd,
			}, mode, nil, false)
		end,
	}
end

return function(h: Verify.Harness)
	h:case("world pending completion validates once and ignores late replies", function(test)
		local w = fixture(test, "none")
		local legal = true
		local pending: Facet.DropInfo? = nil
		local rejections = 0
		local stop = w.runtime.mount(function()
			w.session.register(w.target, {
				worldPlacement = w.goal,
				accepts = function()
					return legal, "Occupied"
				end,
				onReject = function()
					rejections += 1
				end,
				onDrop = function(_payload: unknown, info: Facet.DropInfo): "pending"
					pending = info
					return "pending"
				end,
			})
			return w.runtime.constructors.Folder {}
		end, w.screen)
		test:defer(stop)
		w.begin("armed")
		w.session.commit(w.target)
		Verify.expect(w.target:GetAttribute("FacetDropState")):toBe("pending")
		Verify.expect(w.session.commit(w.target)):toBe(false)
		legal = false
		Verify.expect(assert(pending).complete(true)):toBe(false)
		Verify.expect(assert(pending).complete(true)):toBe(false)
		Verify.expect(rejections):toBe(1)
		Verify.expect(w.source:GetPivot()):toBe(w.engine.types.CFrame.new(0, 1, 0))
	end)

	h:case("world model pivots snap and restore together", function(test)
		local w = fixture(test, "none")
		local model: Model = w.engine.new("Model")
		model.Parent = w.world
		w.source.Parent = model
		local original = model:GetPivot()
		w.session.begin(model, { payload = "tile", world = w.options }, "armed", nil, false)
		w.session.hover(w.target)
		Verify.expect(model:GetPivot()):toBe(w.goal)
		w.session.finish(false)
		Verify.expect(model:GetPivot()):toBe(original)
	end)

	h:case("the engine reduced motion preference suppresses world lift", function(test)
		local w = fixture(test)
		w.engine.environment.poke(Roblox.assertInstance(w.gui), "ReducedMotionEnabled", true)
		w.begin("armed")
		w.engine.heartbeat:Fire(1)
		Verify.expect(w.source:GetPivot().Position.Y):toBe(1)
		w.session.commit(w.target)
		Verify.expect(#w.drops):toBe(1)
	end)
end
