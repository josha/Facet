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
local Native = require("../src/ui/engine_types")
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
	h:case("a touch on the hit area drags from UserInputService moves, not the touch's own signals", function(test)
		local w = fixture(test, "none")
		local controlOptions: Facet.ControlOptions = {
			types = w.engine.types,
			motionLevel = "none",
			userInputService = w.input,
			guiService = w.gui,
			inputParent = w.screen,
			services = { Workspace = w.world },
		}
		local UI = Facet.controls(w.runtime, controlOptions)
		local starts, ended = 0, 0
		local stop = w.runtime.mount(function()
			local Host = w.ctx.Host
			local slot = Host.TextButton { Name = "SlotButton" }
			local tile = Host.Part { Anchored = true, Parent = Facet.Compose.static(w.world) }
			local options: Facet.WorldDragOptions = {
				plane = w.engine.types.CFrame.identity,
				focusTarget = slot,
				hitArea = slot,
			}
			UI.draggable(tile, {
				payload = "tile",
				world = options,
				onStart = function()
					starts += 1
				end,
				onEnd = function()
					ended += 1
				end,
			})
			local panel: Native.FrameNativeProps = { slot }
			return Host.Frame(panel)
		end, w.screen)
		test:defer(stop)
		local slot = Roblox.assertInstance(assert(w.screen:FindFirstChild("SlotButton", true)))
		local Enum = w.engine.types.Enum
		local silent = w.engine.new("BindableEvent")
		local finger = w.object(Enum.UserInputType.Touch, 10, 10)
		w.engine.environment.fakeOn(
			Roblox.assertInstance(finger),
			"GetPropertyChangedSignal",
			function(_self: unknown, _name: string)
				return silent.Event
			end
		)
		w.engine.environment.fire(slot, "InputBegan", finger)
		w.fire("InputBegan", finger, true)
		finger.Position = w.engine.types.Vector3.new(40, 10, 0)
		w.fire("InputChanged", finger, true)
		Verify.expect(starts):toBe(1)
		Verify.expect(ended):toBe(0)
		finger.UserInputState = Enum.UserInputState.End
		w.fire("InputEnded", finger, true)
		Verify.expect(ended):toBe(1)
	end)

	h:case("a tap on a Facet Button that is the hit area and focus target arms pickup", function(test)
		local w = fixture(test, "none")
		local controlOptions: Facet.ControlOptions = {
			types = w.engine.types,
			motionLevel = "none",
			userInputService = w.input,
			guiService = w.gui,
			inputParent = w.screen,
			services = { Workspace = w.world },
		}
		local UI = Facet.controls(w.runtime, controlOptions)
		local modes: { string } = {}
		local ends: { string } = {}
		local stop = w.runtime.mount(function()
			local Host = w.ctx.Host
			local slot = UI.Button "SlotButton" { label = "Tile" }
			local tile = Host.Part { Anchored = true, Parent = Facet.Compose.static(w.world) }
			local options: Facet.WorldDragOptions = {
				plane = w.engine.types.CFrame.identity,
				focusTarget = slot,
				hitArea = slot,
			}
			UI.draggable(tile, {
				payload = "tile",
				world = options,
				onStart = function(_payload: unknown, mode: "pointer" | "armed")
					table.insert(modes, mode)
				end,
				onEnd = function(_accepted: boolean, reason: string?)
					table.insert(ends, reason or "")
				end,
			})
			local panel: Native.FrameNativeProps = { slot }
			return Host.Frame(panel)
		end, w.screen)
		test:defer(stop)
		local slot = Roblox.assertInstance(assert(w.screen:FindFirstChild("SlotButton", true)))
		local Enum = w.engine.types.Enum
		local tap = w.object(Enum.UserInputType.MouseButton1, 10, 10)
		w.mouse(10, 10)
		w.engine.environment.fire(slot, "InputBegan", tap)
		w.fire("InputBegan", tap, true)
		w.mouse(11, 10)
		w.engine.environment.poke(Roblox.assertInstance(tap), "UserInputState", Enum.UserInputState.End)
		w.engine.environment.fire(slot, "Activated", tap, 1)
		w.fire("InputEnded", tap, true)
		Verify.expect(#modes):toBe(1)
		Verify.expect(modes[1]):toBe("armed")
		Verify.expect(#ends):toBe(0)
	end)

	h:case(
		"an armed world drag from a SurfaceGui shows its status in the overlay and follows the input type",
		function(test)
			local w = fixture(test, "none")
			local overlay: Frame = w.engine.new("Frame")
			overlay.Parent = w.screen
			local controlOptions: Facet.ControlOptions = {
				types = w.engine.types,
				motionLevel = "none",
				userInputService = w.input,
				guiService = w.gui,
				inputParent = w.screen,
				overlayParent = overlay,
				services = { Workspace = w.world },
			}
			local UI = Facet.controls(w.runtime, controlOptions)
			local surface: SurfaceGui = w.engine.new("SurfaceGui")
			surface.Parent = w.screen
			local stop = w.runtime.mount(function()
				local Host = w.ctx.Host
				local slot = Host.TextButton { Name = "SlotButton" }
				local tile = Host.Part { Anchored = true, Parent = Facet.Compose.static(w.world) }
				local options: Facet.WorldDragOptions = {
					plane = w.engine.types.CFrame.identity,
					focusTarget = slot,
				}
				UI.draggable(tile, { payload = "tile", world = options })
				local panel: Native.FrameNativeProps = { slot }
				return Host.Frame(panel)
			end, surface)
			test:defer(stop)
			local Enum = w.engine.types.Enum
			w.engine.environment.poke(Roblox.assertInstance(w.input), "PreferredInput", Enum.PreferredInput.Gamepad)
			local pickup = assert(surface:FindFirstChild("SlotButton", true))
			w.engine.environment.poke(Roblox.assertInstance(w.gui), "SelectedObject", pickup)
			local action: Instance? = nil
			for _, node in w.screen:GetDescendants() do
				if node:IsA("InputAction") and node.Name == "WorldDragPickUp" then
					action = node
				end
			end
			w.engine.environment.fire(Roblox.assertInstance(assert(action)), "Pressed")
			local status = assert(overlay:FindFirstChild("DragStatusText", true))
			assert(status:IsA("TextLabel"))
			Verify.expect(surface:FindFirstChild("DragStatusText", true)):toBeNil()
			Verify.expect(string.find(status.Text, "A: drop", 1, true) ~= nil):toBe(true)
			w.engine.environment.poke(
				Roblox.assertInstance(w.input),
				"PreferredInput",
				Enum.PreferredInput.KeyboardAndMouse
			)
			Verify.expect((string.find(status.Text, "A: drop", 1, true))):toBeNil()
			Verify.expect(string.find(status.Text, "Enter: drop", 1, true) ~= nil):toBe(true)
		end
	)

	h:case("a world drag keeps running when its status panel is destroyed under it", function(test)
		local w = fixture(test, "none")
		local overlay: Frame = w.engine.new("Frame")
		overlay.Parent = w.screen
		local controlOptions: Facet.ControlOptions = {
			types = w.engine.types,
			motionLevel = "none",
			userInputService = w.input,
			guiService = w.gui,
			inputParent = w.screen,
			overlayParent = overlay,
			services = { Workspace = w.world },
		}
		local UI = Facet.controls(w.runtime, controlOptions)
		local surface: SurfaceGui = w.engine.new("SurfaceGui")
		surface.Parent = w.screen
		local stop = w.runtime.mount(function()
			local Host = w.ctx.Host
			local slot = Host.TextButton { Name = "SlotButton" }
			local tile = Host.Part { Anchored = true, Parent = Facet.Compose.static(w.world) }
			local options: Facet.WorldDragOptions = {
				plane = w.engine.types.CFrame.identity,
				focusTarget = slot,
			}
			UI.draggable(tile, { payload = "tile", world = options })
			local panel: Native.FrameNativeProps = { slot }
			return Host.Frame(panel)
		end, surface)
		test:defer(stop)
		local Enum = w.engine.types.Enum
		w.engine.environment.poke(Roblox.assertInstance(w.input), "PreferredInput", Enum.PreferredInput.Gamepad)
		local pickup = assert(surface:FindFirstChild("SlotButton", true))
		w.engine.environment.poke(Roblox.assertInstance(w.gui), "SelectedObject", pickup)
		local action: Instance? = nil
		for _, node in w.screen:GetDescendants() do
			if node:IsA("InputAction") and node.Name == "WorldDragPickUp" then
				action = node
			end
		end
		w.engine.environment.fire(Roblox.assertInstance(assert(action)), "Pressed")
		local status = assert(overlay:FindFirstChild("DragStatus", true))
		status:Destroy()
		w.engine.environment.poke(
			Roblox.assertInstance(w.input),
			"PreferredInput",
			Enum.PreferredInput.KeyboardAndMouse
		)
		local held = 0
		for _, node in w.world:GetDescendants() do
			if node:GetAttribute("FacetDragHeld") == true then
				held += 1
			end
		end
		Verify.expect(held):toBe(1)
	end)

	h:case("a world mouse press through FacetPointer drags and drops where it was last moved", function(test)
		local w = fixture(test, "none")
		local Enum = w.engine.types.Enum
		local from, to = w.screenOf(w.source), w.screenOf(w.target)
		local echo = w.object(Enum.UserInputType.MouseButton1, from.X, from.Y)
		w.fire("InputBegan", echo, false)
		Verify.expect(w.session.state:peek()):toBeNil()
		w.mouse(from.X, from.Y)
		w.primary(true)
		local session = assert(w.session.state:peek())
		Verify.expect(session.mode):toBe("pointer")
		Verify.expect(session.position):toBe(from)
		w.mouse(to.X, to.Y)
		Verify.expect(w.target:GetAttribute("FacetDropState")):toBe("accepted")
		w.mouse(30, 30)
		w.mouse(to.X, to.Y)
		w.primary(false)
		w.engine.environment.poke(Roblox.assertInstance(echo), "UserInputState", Enum.UserInputState.End)
		w.fire("InputEnded", echo, false)
		Verify.expect(#w.drops):toBe(1)
		Verify.expect(w.drops[1].mode):toBe("pointer")
		Verify.expect(w.drops[1].target):toBe(w.target)
		Verify.expect(w.counts()):toEqual({ starts = 1, ends = 1, enters = 2, leaves = 2 })
	end)

	h:case("a second finger during a world touch drag neither ends nor takes it", function(test)
		local w = fixture(test, "none")
		local Enum = w.engine.types.Enum
		local from, to = w.screenOf(w.source), w.screenOf(w.target)
		local one = w.object(Enum.UserInputType.Touch, from.X, from.Y)
		w.fire("InputBegan", one, false)
		Verify.expect(assert(w.session.state:peek()).mode):toBe("pointer")
		local two = w.object(Enum.UserInputType.Touch, 100, 100)
		w.fire("InputBegan", two, false)
		w.engine.environment.poke(Roblox.assertInstance(two), "Position", w.engine.types.Vector3.new(120, 100, 0))
		w.fire("InputChanged", two, false)
		w.engine.environment.poke(Roblox.assertInstance(two), "UserInputState", Enum.UserInputState.End)
		w.fire("InputEnded", two, false)
		Verify.expect(assert(w.session.state:peek()).source):toBe(w.source)
		Verify.expect(#w.drops):toBe(0)
		w.engine.environment.poke(Roblox.assertInstance(one), "Position", w.engine.types.Vector3.new(to.X, to.Y, 0))
		w.fire("InputChanged", one, false)
		Verify.expect(w.target:GetAttribute("FacetDropState")):toBe("accepted")
		w.engine.environment.poke(Roblox.assertInstance(one), "UserInputState", Enum.UserInputState.End)
		w.fire("InputEnded", one, false)
		Verify.expect(#w.drops):toBe(1)
		Verify.expect(w.drops[1].target):toBe(w.target)
	end)

	h:case("a processed press that the world detector starts drags with FacetPointer movement", function(test)
		local w = fixture(test, "none")
		local Enum = w.engine.types.Enum
		local from, to = w.screenOf(w.source), w.screenOf(w.target)
		local press = w.object(Enum.UserInputType.MouseButton1, from.X, from.Y)
		w.fire("InputBegan", press, true)
		Verify.expect(w.session.state:peek()):toBeNil()
		local detector = Roblox.assertInstance(assert(w.source:FindFirstChild("FacetWorldDragDetector")))
		w.engine.environment.fire(detector, "DragStart")
		Verify.expect(assert(w.session.state:peek()).mode):toBe("pointer")
		w.mouse(from.X, from.Y)
		w.mouse(to.X, to.Y)
		Verify.expect(w.target:GetAttribute("FacetDropState")):toBe("accepted")
		w.engine.environment.fire(detector, "DragEnd")
		w.engine.environment.poke(Roblox.assertInstance(press), "UserInputState", Enum.UserInputState.End)
		w.fire("InputEnded", press, true)
		Verify.expect(#w.drops):toBe(1)
		Verify.expect(w.counts().ends):toBe(1)
	end)

	h:case("where FacetPointer is inert a world mouse drag comes from UserInputService as before", function(test)
		local w = fixture(test, "none", true)
		local Enum = w.engine.types.Enum
		local from, to = w.screenOf(w.source), w.screenOf(w.target)
		local press = w.object(Enum.UserInputType.MouseButton1, from.X, from.Y)
		w.fire("InputBegan", press, false)
		Verify.expect(assert(w.session.state:peek()).mode):toBe("pointer")
		w.fire("InputChanged", w.object(Enum.UserInputType.MouseMovement, to.X, to.Y), false)
		Verify.expect(w.target:GetAttribute("FacetDropState")):toBe("accepted")
		w.engine.environment.poke(Roblox.assertInstance(press), "UserInputState", Enum.UserInputState.End)
		w.fire("InputEnded", press, false)
		Verify.expect(#w.drops):toBe(1)
		Verify.expect(actions.find(w.screen, "FacetPointer", "MousePosition")):toBeNil()
	end)
end
