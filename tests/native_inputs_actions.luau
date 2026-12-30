--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local FixtureBridge = require("@verify/src/roblox/fixture-bridge")
local VerifyRoblox = require("@verify/src/roblox")

return function(
	verifyHarness: Verify.Harness,
	propsFor: (typeof(require("../src/vendor/compose/src/core").cell(""))) -> InputProps.TextInputCellProps
)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local pointerInput = require("./lib/pointer_input")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	it("actions share ancestry while retaining independent conditions and owner lifetimes", function()
		local node, stop, engine, runtime, ctx = world(function(_, _, runtime)
			return Facet.host(runtime).Frame({})
		end)
		local first = Compose.createOwner(runtime.reactor)
		local second = Compose.createOwner(runtime.reactor)
		local enabled = Compose.cell(true)
		local _, firstContext = Compose.withOwner(first, function()
			return ctx.action(node, "First", { "A" }, enabled, function() end)
		end)
		local _, groupedContext = Compose.withOwner(first, function()
			return ctx.action(node, "Grouped", { "B" }, nil, function() end, { group = "Shared" })
		end)
		local _, sameContext = Compose.withOwner(first, function()
			return ctx.action(node, "GroupedAgain", { "C" }, nil, function() end, { group = "Shared" })
		end)
		local _, secondContext = Compose.withOwner(second, function()
			return ctx.action(node, "Second", { "D" }, nil, function() end)
		end)
		expect(sameContext):toBe(groupedContext)
		expect(firstContext.Enabled):toBe(true)
		enabled:set(false)
		expect(firstContext.Enabled):toBe(false)
		expect(groupedContext.Enabled):toBe(true)
		local screen = node.Parent
		local parent = engine.new("Frame")
		parent.Parent = screen
		node.Parent = parent
		parent.Visible = false
		expect(groupedContext.Enabled):toBe(false)
		expect(secondContext.Enabled):toBe(false)
		parent.Visible = true
		enabled:set(true)
		expect(firstContext.Enabled):toBe(true)
		expect(groupedContext.Enabled):toBe(true)
		node.Parent = nil
		expect(firstContext.Parent):toBeNil()
		expect(secondContext.Enabled):toBe(false)
		node.Parent = screen
		parent.Visible = false
		expect(firstContext.Enabled):toBe(true)
		Compose.owner.dispose(first)
		node.Interactable = false
		expect(secondContext.Enabled):toBe(false)
		node.Interactable = true
		expect(secondContext.Enabled):toBe(true)
		Compose.owner.dispose(second)
		parent:Destroy()
		stop()
	end)

	it("icon Buttons in one row share a single layout unit probe on touch", function()
		local cells = Compose.cell(3)
		local row, stop = world(function(UI, engine, runtime)
			local Host = Facet.host(runtime)
			return Host.Frame {
				Name = "Row",
				Size = engine.types.UDim2.fromOffset(200, 30),
				Compose.show(function(use: Compose.Use): boolean
					return use(cells) >= 1
				end, function()
					return UI.Button {
						name = "One",
						icon = "close",
						label = "",
						Size = engine.types.UDim2.fromOffset(30, 30),
						AutomaticSize = engine.types.Enum.AutomaticSize.None,
					}
				end),
				Compose.show(function(use: Compose.Use): boolean
					return use(cells) >= 2
				end, function()
					return UI.Button {
						name = "Two",
						icon = "close",
						label = "",
						Size = engine.types.UDim2.fromOffset(30, 30),
						AutomaticSize = engine.types.Enum.AutomaticSize.None,
					}
				end),
				Compose.show(function(use: Compose.Use): boolean
					return use(cells) >= 3
				end, function()
					return UI.Button {
						name = "Three",
						icon = "close",
						label = "",
						Size = engine.types.UDim2.fromOffset(30, 30),
						AutomaticSize = engine.types.Enum.AutomaticSize.None,
					}
				end),
			}
		end, function(engine)
			local input = engine.new("UserInputService")
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", false)
			return { services = { UserInputService = input } }
		end)
		local function probes(): number
			local count = 0
			for _, child in row:GetChildren() do
				if child.Name == "LayoutUnit" then
					count += 1
				end
			end
			return count
		end
		expect(probes()):toBe(1)
		cells:set(1)
		expect(probes()):toBe(1)
		cells:set(0)
		expect(probes()):toBe(0)
		stop()
	end)

	it("inline targets keep touch height while compacting adjacent choices", function()
		local input: UserInputService
		local node, stop, engine = world(function(UI, engine)
			return UI.Button {
				name = "Page one",
				target = "inline",
				Size = engine.types.UDim2.fromOffset(24, 28),
				AutomaticSize = engine.types.Enum.AutomaticSize.None,
			}
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", false)
			return { services = { UserInputService = input } }
		end)
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(24, 28))
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		local hit = node
		expect(Nodes.as(find(hit, "HitTop"), "TextButton").Size.X.Offset):toBe(24)
		expect(Nodes.as(find(hit, "HitTop"), "TextButton").Size.Y.Offset):toBe(8)
		expect(Nodes.as(find(hit, "HitLeading"), "TextButton").Visible):toBe(false)
		expect(Nodes.as(find(hit, "HitTrailing"), "TextButton").Visible):toBe(false)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
		expect(find(node, "HitTop")):toBe(nil)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", true)
		expect(find(node, "HitTop")):toBe(nil)
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		stop()
	end)

	it("a new press releases consumption left by an earlier control", function()
		local activation = require("../src/ui/activation")
		local press = {}
		activation.consume(press)
		local input
		local calls = 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = "Next",
				onActivate = function()
					calls += 1
				end,
			}
		end, function(engine)
			input = engine.new("UserInputService")
			return { services = { UserInputService = input } }
		end)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, press)
		expect(calls):toBe(0)
		engine.environment.fire(VerifyRoblox.assertInstance(input), "InputBegan", press)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, press)
		expect(calls):toBe(1)
		activation.release(press)
		stop()
	end)

	it("a press releases a mark whose object already reads End, and a press that never left Begin", function()
		local activation = require("../src/ui/activation")
		local input
		local calls = 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = "Next",
				onActivate = function()
					calls += 1
				end,
			}
		end, function(engine)
			input = engine.new("UserInputService")
			return { services = { UserInputService = input } }
		end)
		local E = engine.types.Enum
		local ended = pointerInput.object(engine, { UserInputType = E.UserInputType.MouseButton1 })
		activation.consume(ended)
		ended.UserInputState = E.UserInputState.End
		Nodes.fire(Nodes.as(node, "TextButton").Activated, ended, 0)
		expect(calls):toBe(0)
		engine.environment.fire(VerifyRoblox.assertInstance(input), "InputBegan", ended, false)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, ended, 0)
		expect(calls):toBe(1)
		local stuck = pointerInput.object(engine, { UserInputType = E.UserInputType.MouseButton1 })
		activation.consume(stuck)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, stuck, 0)
		expect(calls):toBe(1)
		engine.environment.fire(VerifyRoblox.assertInstance(input), "InputBegan", stuck, false)
		expect(stuck.UserInputState):toBe(E.UserInputState.Begin)
		Nodes.fire(Nodes.as(node, "TextButton").Activated, stuck, 0)
		expect(calls):toBe(2)
		stop()
	end)

	scenario("floors default button widths on touch and releases the idle constraint", function()
		local input: UserInputService
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button { label = "All" }
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", false)
			return { services = { UserInputService = input } }
		end)
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
		expect(Nodes.as(node:FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.X):toBe(44)
		expect(Nodes.as(node:FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.Y):toBe(44)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", false)
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", true)
		expect(Nodes.as(node:FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.X):toBe(44)
		stop()
	end)

	scenario("keeps an icon-only Button at its plate size and floors only its touch hit target", function()
		local input: UserInputService
		local label = Compose.cell("")
		local calls = 0
		local node, stop, engine = world(function(UI: FacetControls)
			return UI.Button {
				label = label,
				name = "Close",
				icon = "close",
				controlSize = "compact",
				onActivate = function()
					calls += 1
				end,
			}
		end, function(engine)
			input = engine.new("UserInputService")
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", false)
			return { services = { UserInputService = input } }
		end)
		local service = VerifyRoblox.assertInstance(input)
		local P = engine.types.Enum.PreferredInput
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(32, 36))
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		local hit = Nodes.as(find(node, "HitTarget"), "Frame")
		expect(hit.Parent):toBe(node)
		expect(hit.Size):toBe(engine.types.UDim2.new())
		expect(hit.Position):toBe(engine.types.UDim2.fromScale(0.5, 0.5))
		expect(assert(hit:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize):toBe(engine.types.Vector2.zero)
		expect(hit.Active or hit.Selectable):toBe(false)
		for _, name in { "HitTop", "HitBottom", "HitLeading", "HitTrailing" } do
			expect(Nodes.as(find(node, name), "TextButton").Parent):toBe(hit)
		end
		expect(node:FindFirstChildWhichIsA("UIPadding")):toBe(nil)
		local top, leading =
			Nodes.as(find(hit, "HitTop"), "TextButton"), Nodes.as(find(hit, "HitLeading"), "TextButton")
		expect(top.Size):toBe(engine.types.UDim2.fromOffset(44, 4))
		expect(top.Position):toBe(engine.types.UDim2.fromOffset(0, -18))
		expect(leading.Size):toBe(engine.types.UDim2.fromOffset(6, 36))
		expect(leading.Position):toBe(engine.types.UDim2.fromOffset(-16, 0))
		expect(top.Visible and leading.Visible):toBe(true)
		expect(leading.Selectable):toBe(false)
		Nodes.fire(leading.Activated)
		expect(calls):toBe(1)
		label:set("Close panel")
		expect(find(node, "HitTop")):toBe(nil)
		expect(Nodes.as(node:FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.Y):toBe(44)
		label:set("")
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		expect(find(node, "HitTop") ~= nil):toBe(true)
		engine.environment.poke(service, "MouseEnabled", true)
		engine.environment.poke(service, "PreferredInput", P.KeyboardAndMouse)
		expect(find(node, "HitTop")):toBe(nil)
		label:set("Close panel")
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		engine.environment.poke(service, "PreferredInput", P.Touch)
		expect(Nodes.as(node:FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.Y):toBe(44)
		label:set("")
		expect(node:FindFirstChild("TargetFloor")):toBe(nil)
		expect(find(node, "HitTop") ~= nil):toBe(true)
		stop()
	end)

	scenario("does not floor the plate of a sized Button while its label is empty", function()
		local label = Compose.cell("")
		local node, stop = world(function(UI: FacetControls, engine)
			return UI.Button {
				label = label,
				name = "Close",
				icon = "close",
				controlSize = "compact",
				Size = engine.types.UDim2.fromOffset(32, 0),
			}
		end, function(engine)
			local input = engine.new("UserInputService")
			engine.environment.poke(VerifyRoblox.assertInstance(input), "TouchEnabled", true)
			engine.environment.poke(VerifyRoblox.assertInstance(input), "GamepadEnabled", false)
			return { services = { UserInputService = input } }
		end)
		local constraint = Nodes.as(node:FindFirstChild("UISizeConstraint"), "UISizeConstraint")
		expect(constraint.MinSize.X):toBe(32)
		expect(constraint.MinSize.Y):toBe(0)
		label:set("Close")
		expect(constraint.MinSize.Y):toBe(44)
		label:set("")
		expect(constraint.MinSize.X):toBe(32)
		expect(constraint.MinSize.Y):toBe(0)
		stop()
	end)

	scenario("tracks modal portal eligibility after entering and leaving a modal", function()
		local node, stop, engine, runtime, ctx = world(function(UI: FacetControls)
			return UI.Button { label = "Portal" }
		end)
		local modal = engine.new("Frame")
		modal.Parent = node.Parent
		local available = false
		local owner = Compose.createRootOwner(function(root)
			Compose.owner.watch(root, function(use)
				available = ctx.available(node, use)
			end)
		end)
		expect(available):toBe(true)
		ctx.modalPortals:set({ { node = node, anchor = modal } })
		ctx.modalScopes:set({ modal })
		expect(available):toBe(true)
		ctx.modalPortals:set({})
		expect(available):toBe(false)
		ctx.modalScopes:set({})
		expect(available):toBe(true)
		ctx.modalScopes:set({ modal })
		expect(available):toBe(false)
		ctx.modalPortals:set({ { node = node, anchor = modal } })
		expect(available):toBe(true)
		owner.dispose()
		stop()
		modal:Destroy()
		runtime:dispose()
	end)

	scenario("installs text editing contexts once on first focus", function()
		local tracking: FixtureBridge.Tracking
		local value = Compose.cell("Player")
		local node, stop, engine = world(function(UI: FacetControls)
			local props = propsFor(value)
			return UI.TextInput(props)
		end, function(_, fixture)
			tracking = fixture.track()
			return {}
		end)
		local function contexts(): number
			local count = 0
			for _, instance in tracking.created do
				if instance.ClassName == "InputContext" then
					count += 1
				end
			end
			return count
		end
		expect(contexts()):toBe(0)
		Nodes.as(node, "TextBox"):CaptureFocus()
		expect(contexts()):toBe(2)
		Nodes.as(node, "TextBox"):ReleaseFocus(false)
		Nodes.as(node, "TextBox"):CaptureFocus()
		expect(contexts()):toBe(2)
		Nodes.as(node, "TextBox"):ReleaseFocus(false)
		stop()
		tracking.stop()
		expect(engine.census().connections):toBe(0)
	end)

	scenario("shares native property observations until the last owner releases them", function()
		local node, stop, engine, runtime, ctx = world(function(_UI: FacetControls, _engine, runtime)
			return Facet.host(runtime).TextButton { Text = "Save" }
		end)
		local firstOwner, secondOwner = Compose.createOwner(runtime.reactor), Compose.createOwner(runtime.reactor)
		local before = engine.census().connections
		local first = Compose.withOwner(firstOwner, function()
			return ctx.observe.Text(Nodes.as(node, "TextButton"))
		end)
		local second = Compose.withOwner(secondOwner, function()
			return ctx.observe.Text(Nodes.as(node, "TextButton"))
		end)
		expect(first):toBe(second)
		expect(engine.census().connections):toBe(before + 1)
		Nodes.as(node, "TextButton").Text = "First"
		expect(first:peek()):toBe("First")
		Compose.owner.dispose(firstOwner)
		Nodes.as(node, "TextButton").Text = "Second"
		expect(second:peek()):toBe("Second")
		expect(engine.census().connections):toBe(before + 1)
		Compose.owner.dispose(secondOwner)
		expect(engine.census().connections):toBe(before)
		Nodes.as(node, "TextButton").Text = "Released"
		expect(second:peek()):toBe("Second")
		for _, property in { "AbsoluteSize", "SelectedObject" } do
			local gui = engine.new("GuiService")
			local target: Instance = if property == "AbsoluteSize" then node else gui
			local function observe(): Compose.ReadOnlyValue<unknown>
				return if property == "AbsoluteSize"
					then ctx.observe.AbsoluteSize(node)
					else ctx.observe.SelectedObject(gui)
			end
			local a, b = Compose.createOwner(runtime.reactor), Compose.createOwner(runtime.reactor)
			local baseline = engine.census().connections
			local left, right = Compose.withOwner(a, observe), Compose.withOwner(b, observe)
			expect(left):toBe(right)
			expect(engine.census().connections):toBe(baseline + 1)
			Compose.owner.dispose(a)
			local value: unknown = if property == "AbsoluteSize" then engine.types.Vector2.new(80, 40) else node
			engine.environment.poke(VerifyRoblox.assertInstance(target), property, value)
			expect(right:peek()):toBe(value)
			expect(engine.census().connections):toBe(baseline + 1)
			Compose.owner.dispose(b)
			expect(engine.census().connections):toBe(baseline)
		end
		stop()
		runtime:dispose()
	end)
end
