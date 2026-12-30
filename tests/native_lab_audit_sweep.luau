--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_lab_audit_fixtures").Compose
	local catalogPages = require("./native_lab_audit_fixtures").catalogPages
	type Bounded = { width: unknown?, label: unknown?, Size: unknown?, AutomaticSize: unknown? }
	type MatrixProps = {
		width: unknown?,
		label: unknown?,
		Size: unknown?,
		AutomaticSize: unknown?,
		[string]: unknown,
	}
	local case = Cases.harness(verifyHarness, "native_lab_audit::native lab audit: drag and drop::")

	case("Lab sweep restores options and detects reset and stale focus faults", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		Verify.expect(sweep.options({
			axes = { { key = "style", values = { "first", "second" } } },
			states = { { name = "disabled" }, { name = "matrix", matrixOnly = true } },
		})):toEqual({ "style=first", "style=second", "style=first", "+disabled", "-disabled" })
		local engine = engineLib.new()
		local screen = engine.new("ScreenGui")
		local root = engine.new("Frame")
		root.Parent = screen
		local button = engine.new("TextButton")
		button.Parent = root
		button.Text = "Before"
		local before = sweep.snapshot(root)
		engine.environment.poke(button, "AbsolutePosition", engine.types.Vector2.new(200, 500))
		Verify.expect(sweep.same(before, sweep.snapshot(root))):toBe(true)
		button.Text = "After"
		Verify.expect(sweep.same(before, sweep.snapshot(root))):toBe(false)
		Verify.expect(sweep.detached(button, screen)):toBe(false)
		button.Parent = nil
		Verify.expect(sweep.detached(button, screen)):toBe(true)
		Verify.expect(sweep.same(before, sweep.snapshot(root))):toBe(false)
	end)

	case("Lab sweep records engine parent conflicts without treating every warning as a fault", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		Verify.expect(
			sweep.engineFault(
				"Something unexpectedly tried to set the parent of Slide to Fade while trying to set the parent of Slide. Current parent is Picker.",
				"MessageWarning"
			)
		):toBe(true)
		Verify.expect(sweep.engineFault("Asset request was retried", "MessageWarning")):toBe(false)
		Verify.expect(sweep.engineFault("An input callback failed", "MessageError")):toBe(true)
	end)

	case("Lab sweep finds a dialog cancel command by role instead of its translated label", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local w = worlds.new(function(UI)
			return UI.Button { Name = "KeepLobby", label = "Stay", role = "cancel" }
		end)
		Verify.expect(sweep.dismissCommand(w.get("KeepLobby", "TextButton"))):toBe(true)
		w.get("KeepLobby", "TextButton"):RemoveTag("facet-role-cancel")
		Verify.expect(sweep.dismissCommand(w.get("KeepLobby", "TextButton"))):toBe(false)
		w.stop()
	end)

	case("Lab sweep includes editing and helper sections outside the standard matrix", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local page = engine.new("ScrollingFrame")
		for _, name in { "Header", "Controls", "Content", "Playground", "Editing", "Helper_Label", "States" } do
			local child = engine.new("Frame")
			child.Name = name
			child.Parent = page
		end
		Verify.expect(sweep.sections(page)):toEqual({ "Playground", "Editing", "Helper_Label", "States" })
	end)

	case("Lab sweep keeps a finite inventory when an interaction adds a new row", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local page = engine.new("ScrollingFrame")
		local group = engine.new("Frame")
		group.Name = "States"
		group.Parent = page
		local button = engine.new("TextButton")
		button.Name = "Copy"
		button.Parent = group
		local inventory = sweep.inventory(group, page)
		local copy = engine.new("TextButton")
		copy.Name = "NewCopy"
		copy.Parent = group
		Verify.expect(inventory["States[1].Copy[1]"]):toBe(true)
		Verify.expect(inventory["States[1].NewCopy[1]"]):toBe(nil)
		Verify.expect(sweep.inventory(group, page)["States[1].NewCopy[1]"]):toBe(true)
	end)

	case("Lab sweep keeps commands outside a virtual collection in the section pass", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local page = engine.new("Frame")
		local group = engine.new("Frame")
		group.Name, group.Parent = "Playground", page
		local add = engine.new("TextButton")
		add.Name, add.Parent = "Add", group
		local collection = engine.new("ScrollingFrame")
		collection.Name, collection.Parent = "Rows", group
		collection:AddTag("facet-collection")
		local row = engine.new("TextButton")
		row.Name, row.Parent = "Row", collection
		local inventory = sweep.inventory(group, page, false, true)
		Verify.expect(inventory["Playground[1].Add[1]"]):toBe(true)
		Verify.expect(inventory["Playground[1].Rows[1].Row[1]"]):toBe(nil)
		Verify.expect(sweep.inventory(collection, page)["Playground[1].Rows[1].Row[1]"]):toBe(true)
	end)

	case("Lab sweep distinguishes controls with the same native name", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local page = engine.new("ScrollingFrame")
		local group = engine.new("Frame")
		group.Parent = page
		for _ = 1, 2 do
			local button = engine.new("TextButton")
			button.Name = "Action"
			button.Parent = group
		end
		local count = 0
		for _ in sweep.inventory(group, page) do
			count += 1
		end
		Verify.expect(count):toBe(2)
	end)

	case("Lab sweep bounds virtual targets to three native scroll windows", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local scroll = engine.new("ScrollingFrame")
		engine.environment.poke(scroll, "AbsoluteCanvasSize", engine.types.Vector2.new(900, 1200))
		engine.environment.poke(scroll, "AbsoluteWindowSize", engine.types.Vector2.new(300, 200))
		local positions = sweep.scrollStops(scroll)
		Verify.expect(#positions):toBe(3)
		Verify.expect(positions[1]):toEqual({ x = 0, y = 0 })
		Verify.expect(positions[2]):toEqual({ x = 300, y = 500 })
		Verify.expect(positions[3]):toEqual({ x = 600, y = 1000 })
		engine.environment.poke(scroll, "AbsoluteCanvasSize", engine.types.Vector2.new(20, 40))
		Verify.expect(#sweep.scrollStops(scroll)):toBe(1)
	end)

	case("Lab sweep does not activate a preparing presentation or its drag detector", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local page = engine.new("Frame")
		local group = engine.new("CanvasGroup")
		engine.environment.poke(page, "AbsoluteSize", engine.types.Vector2.new(100, 100))
		engine.environment.poke(group, "AbsoluteSize", engine.types.Vector2.new(100, 100))
		group.Parent = page
		local button = engine.new("TextButton")
		engine.environment.poke(button, "AbsoluteSize", engine.types.Vector2.new(20, 20))
		button.Parent = group
		local detector = engine.new("UIDragDetector")
		detector.Parent = button
		group.GroupTransparency = 1
		Verify.expect(sweep.targetVisible(button)):toBe(false)
		Verify.expect(sweep.targetVisible(detector)):toBe(false)
		group.GroupTransparency = 0
		Verify.expect(sweep.targetVisible(button)):toBe(true)
		Verify.expect(sweep.targetVisible(detector)):toBe(true)
	end)

	case("sweep reveals offscreen ordinary cells but bounds virtual window visits", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local clip = engine.new("ScrollingFrame")
		clip.ClipsDescendants = true
		engine.environment.poke(clip, "AbsolutePosition", engine.types.Vector2.zero)
		engine.environment.poke(clip, "AbsoluteSize", engine.types.Vector2.new(300, 200))
		local button = engine.new("TextButton")
		button.Parent = clip
		engine.environment.poke(button, "AbsolutePosition", engine.types.Vector2.new(20, 300))
		engine.environment.poke(button, "AbsoluteSize", engine.types.Vector2.new(80, 40))
		Verify.expect(sweep.targetVisible(button)):toBe(false)
		Verify.expect(sweep.targetVisible(button, true)):toBe(true)
		local preparing = engine.new("CanvasGroup")
		preparing.Parent = clip
		preparing.GroupTransparency = 1
		button.Parent = preparing
		Verify.expect(sweep.targetVisible(button, true)):toBe(false)
	end)

	case("sweep Reset differences identify changed structural rows", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		Verify.expect(sweep.difference({ "A|old", "B|same" }, { "A|new", "B|same" })):toEqual({
			"before: A|old",
			"after: A|new",
		})
		Verify.expect(sweep.difference({ "B|same" }, { "B|same" })):toEqual({})
	end)

	case("sweep reads native destination failures even when the Lab error map is empty", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local engine = engineLib.new()
		local root = engine.new("Frame")
		root:SetAttribute("FacetError", "destination mount failed")
		Verify.expect(sweep.failure(root)):toBe("destination mount failed")
		root:SetAttribute("FacetError", nil)
		Verify.expect(sweep.failure(root)):toBe(nil)
		local label = engine.new("TextLabel")
		label.Name = "DestinationError"
		label.Text = "This page could not be displayed."
		Verify.expect(sweep.failure(label)):toBe(label.Text)
		label.Name = "OrdinaryLabel"
		label.Text = "Track loaded"
		Verify.expect(sweep.failure(label)):toBe(nil)
	end)

	case("Lab Screen body rows wrap inside the scroll window", function()
		local w = worlds.new(function(UI, Host, engine)
			local data = catalogPages(engine.types).Screen
			return data.make(UI, {}, { Compose = Compose })
		end)
		local rows = 0
		for _, node in w.screen:GetDescendants() do
			if node:IsA("TextLabel") and string.find(node.Text, "Body row", 1, true) then
				rows += 1
				Verify.expect(node.TextWrapped):toBe(true)
				Verify.expect(node.Size.X.Scale):toBe(1)
				Verify.expect(node.AutomaticSize):toBe(w.engine.types.Enum.AutomaticSize.Y)
			end
		end
		Verify.expect(rows):toBe(8)
		w.stop()
	end)

	case("Lab pinned AdaptiveStack keeps all four commands in a native scroll window", function()
		local w = worlds.new(function(UI, Host, engine)
			local data = catalogPages(engine.types).AdaptiveStack
			local props = data.base({ UI = UI })
			props.axis = "x"
			props.width = 240
			return data.make(UI, props)
		end)
		local root = assert(w.screen:FindFirstChildWhichIsA("ScrollingFrame", true))
		Verify.expect(root:IsA("ScrollingFrame")):toBe(true)
		Verify.expect(root.ScrollingDirection):toBe(w.engine.types.Enum.ScrollingDirection.X)
		Verify.expect(root.ClipsDescendants):toBe(true)
		local labels = {}
		for _, node in root:GetDescendants() do
			if node:IsA("TextButton") then
				table.insert(labels, node.Text)
			end
		end
		Verify.expect(labels):toEqual({ "Start race", "Garage", "Leaderboard", "Settings" })
		w.stop()
	end)

	case("pure helper output fills its declared cell without changing decision arguments", function()
		local w = worlds.new(function(UI, Host, engine)
			local data = catalogPages(engine.types)
			local nodes: { TextLabel } = {}
			for _, id in { "adaptive", "civilDate" } do
				Verify.expect(data[id].cellWidth):toBe(360)
				local node = Nodes.as(data[id].make(UI, { width = 700 }, { Facet = Facet }), "TextLabel")
				Verify.expect(node.Size.X.Scale):toBe(1)
				Verify.expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
				table.insert(nodes, node)
			end
			Verify.expect(nodes[1].Text):toContain("sizeClass(700) = regular")
			return UI.VStack { width = 360, table.unpack(nodes) }
		end)
		w.stop()
	end)

	case("pure adaptive matrix decisions keep numeric arguments", function()
		local fields: Bounded = { width = 360 }
		local bounded = require("../examples/facet-lab/src/matrix_width")(Compose, fields, Compose.cell(300), false)
		Verify.expect(bounded.width):toBe(360)
		Verify.expect(Facet.adaptive.sizeClass(assert(tonumber(bounded.width)))):toBe("compact")
	end)

	case("fixed width matrix controls use the offered phone width", function()
		local available = Compose.cell(353)
		local w = worlds.new(function(UI)
			local fields: MatrixProps = { Name = "FixedMatrixControl", width = 460, maxWidth = 280 }
			local props = require("../examples/facet-lab/src/matrix_width")(Compose, fields, available)
			return Nodes.invoke(UI.AdaptiveStack, props)
		end)
		local node = w.get("FixedMatrixControl", "Frame")
		Verify.expect(node.Size.X.Offset):toBe(353)
		available:set(807)
		Verify.expect(node.Size.X.Offset):toBe(460)
		Verify.expect(assert(node:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize.X):toBe(280)
		w.stop()
	end)

	case("audit checks text only inside its visible clipping window", function()
		local visible = require("../examples/facet-lab/src/audit_visible")
		local engine = engineLib.new()
		local screen = engine.new("ScreenGui")
		local clip = engine.new("ScrollingFrame")
		clip.Parent = screen
		clip.ClipsDescendants = true
		engine.environment.poke(clip, "AbsolutePosition", engine.types.Vector2.new(0, 0))
		engine.environment.poke(clip, "AbsoluteSize", engine.types.Vector2.new(300, 200))
		local label = engine.new("TextLabel")
		label.Parent = clip
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(100, 20))
		engine.environment.poke(label, "AbsolutePosition", engine.types.Vector2.new(20, 220))
		Verify.expect(visible(label)):toBe(false)
		engine.environment.poke(label, "AbsolutePosition", engine.types.Vector2.new(20, 190))
		Verify.expect(visible(label)):toBe(true)
		engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(0, 20))
		Verify.expect(visible(label)):toBe(true)
		screen.Enabled = false
		Verify.expect(visible(label)):toBe(false)
	end)

	case("AdaptiveStack matrix cells contain the fixed width variants", function()
		local engine = engineLib.new()
		local catalog = catalogPages(engine.types)
		local data = catalog.AdaptiveStack
		for _, axis in data.axes do
			if axis.key == "width" then
				for _, width in axis.values do
					if type(width) == "number" then
						Verify.expect(data.cellWidth >= width):toBe(true)
					end
				end
			end
		end
	end)

	case("matrix pages display with native Vector2 viewport facts", function()
		local available: Facet.Value<number> = Compose.cell(0)
		local w = worlds.new(function(UI, Host, engine)
			return require("../examples/facet-lab/src/matrix_row")(UI, Compose, {
				Name = "Cells",
				width = "fill",
				wrap = true,
				Host.TextLabel { Text = "DefaultButton", Size = engine.types.UDim2.fromOffset(200, 44) },
			}, available)
		end)
		local row = w.get("Cells", "Frame")
		w.resize(row, 560, 200)
		Verify.expect(available:peek()):toBe(560)
		w.resize(row, 340, 400)
		Verify.expect(available:peek()):toBe(340)
		w.stop()
	end)

	case("Sheet lab keeps a Close command when interactive dismissal is disabled", function()
		local engine = engineLib.new()
		local catalog = catalogPages(engine.types)
		local data = catalog.Sheet
		local spec = data.base({
			cell = function(_, value)
				return Compose.cell(value)
			end,
		})
		for _, state in data.states do
			if state.name == "no interactive dismiss" then
				for key, value in state.props do
					spec[key] = value
				end
			end
		end
		Verify.expect(spec.interactiveDismissDisabled):toBe(true)
		Verify.expect(spec.closeButton):toBe(true)
	end)

	case("loads the canvas without mesh APIs and supports touch apply undo and reset", function()
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local Host = Facet.host(runtime)
		local world = engine.new("Folder")
		local screen = engine.new("ScreenGui")
		local input = engine.new("UserInputService")
		engine.environment.poke(FixtureRoblox.assertInstance(input), "TouchEnabled", true)
		engine.environment.poke(FixtureRoblox.assertInstance(input), "KeyboardEnabled", false)
		engine.environment.poke(FixtureRoblox.assertInstance(input), "GamepadEnabled", false)
		engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		engine.environment.fakeOn(input, "IsKeyDown", function()
			return false
		end)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			inputParent = screen,
			userInputService = input,
			services = { UserInputService = input },
			motionLevel = "none",
		})
		local demo = require("../examples/facet-lab/src/drag_drop_demo")
		local stop, node = Nodes.mount(runtime, function()
			return demo({
				UI = UI,
				Host = Host,
				Compose = Compose,
				runtime = runtime,
				types = engine.types,
				worldTarget = world,
			})
		end, screen, "Frame")
		local grid = Nodes.as(node:FindFirstChild("AppearanceAssets", true), "ScrollingFrame")
		engine.environment.poke(grid, "AbsoluteWindowSize", engine.types.Vector2.new(480, 120))
		local canvas = Nodes.as(world:FindFirstChild("ImageCanvas", true), "Part")
		Verify.expect(canvas:IsA("Part")):toBe(true)
		Verify.expect(canvas:FindFirstChildWhichIsA("Decal") ~= nil):toBe(true)
		local function apply(id: string)
			local tap = {
				UserInputType = engine.types.Enum.UserInputType.Touch,
				UserInputState = engine.types.Enum.UserInputState.Begin,
			}
			Nodes.fire(
				Nodes.as(Nodes.as(node:FindFirstChild(id, true), "Frame"):FindFirstChild("RowHit", true), "TextButton").Activated,
				tap,
				1
			)
			local choice = Nodes.as(node:FindFirstChild("ChooseCanvas", true), "TextButton")
			Verify.expect(choice.Visible):toBe(true)
			Nodes.fire(choice.InputBegan, tap)
		end
		apply("portrait")
		for _, decal in canvas:GetChildren() do
			if decal:IsA("Decal") then
				Verify.expect(decal.Texture):toBe("rbxassetid://75342910516929")
			end
		end
		Nodes.fire(Nodes.as(node:FindFirstChild("UndoAppearance", true), "TextButton").Activated)
		Verify.expect(assert(canvas:FindFirstChildWhichIsA("Decal")).Texture):toBe("")
		engine.heartbeat:Fire(1)
		apply("Red")
		Verify.expect(canvas.Color):toBe(engine.types.Color3.fromRGB(245, 92, 97))
		Nodes.fire(Nodes.as(node:FindFirstChild("ResetAppearance", true), "TextButton").Activated)
		Verify.expect(canvas.Color):toBe(engine.types.Color3.fromRGB(180, 180, 180))
		stop()
		Verify.expect(#world:GetChildren()):toBe(0)
		runtime:dispose()
	end)
end
