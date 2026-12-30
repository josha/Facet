--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local NavigationFixtures = require("../src/ui/navigation_types")
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("makes full-screen source transitions immediate under native reduced motion", function()
		local shown = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine, gui)
			engine.environment.poke(VerifyRoblox.assertInstance(gui), "ReducedMotionEnabled", true)
			local source = UI.Button "Card" { label = "Card" }
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = shown,
				surface = "fullScreen",
				transition = { source = Nodes.as(source, "GuiObject"), seconds = 0.4 },
			}
			return Host.Frame {
				source,
				UI.Alert(alertProps1),
			}
		end)
		shown:set(true)
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		world.engine.environment.poke(
			assert(find(world.screen, "AlertModal")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(390, 720)
		)
		expect(panel.Size.X.Offset):toBe(390)
		expect(panel.Size.Y.Offset):toBe(720)
		expect(panel.Position.X.Offset):toBe(0)
		expect(Nodes.as(find(panel, "AlertLayout"), "Frame").ClassName):toBe("Frame")
		expect(Nodes.as(find(panel, "SourcePreview"), "Frame").Visible):toBe(false)
		shown:set(false)
		expect((find(world.screen, "AlertPanel"))):toBe(nil)
		world.stop()
	end)

	case("resets the mounted callout showcase without replacing anchor identities", function()
		local build, take = Nodes.capture(require("../examples/gallery/scenarios/callout").build)
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			return build(Nodes.context {
				UI = UI,
				Host = Host,
				Compose = Compose,
				types = engine.types,
			}).screen()
		end)
		local built = take()
		local anchor = Nodes.as(find(world.screen, "Plus"), "TextButton")
		built.steps.show()
		expect(built.report().tip.state):toBe("showing")
		Nodes.fire(Nodes.as(find(world.screen, "Dismiss"), "TextButton").Activated)
		expect(built.report().tip.state):toBe("retired")
		built.steps.reset()
		expect((find(world.screen, "Plus"))):toBe(anchor)
		built.steps.show()
		expect(built.report().tip.state):toBe("showing")
		world.stop()
	end)

	case("keeps filtered multiple selections and reactive row descriptions through source replacement", function()
		local selected, query, opened =
			Compose.cell<<{ [string]: boolean }>>({ a = true }), Compose.cell(""), Compose.cell(true)
		local options = Compose.cell(typed<<{ Navigation.PickerOption<string> }>>({
			{ value = "a", label = "Alpha" },
			{ value = "b", label = "Beta", enabled = false },
		}))
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.MultiplePickerSpecInput<string> = {
				selected = selected,
				multiple = true,
				required = true,
				style = "menu",
				options = options,
				query = query,
				isPresented = opened,
			}
			local build = UI.Picker "Picker"
			return build<<string>>(controlProps)
		end)
		local first = Nodes.as(find(find(world.screen, "MenuPanel"), "a"), "TextButton")
		Nodes.fire(first.Activated)
		expect(selected:peek().a):toBe(true)
		query:set("missing")
		expect(selected:peek().a):toBe(true)
		options:set({
			typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha", description = "Added" }),
			typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
		})
		query:set("")
		local row = Nodes.as(find(find(world.screen, "MenuPanel"), "a"), "TextButton")
		expect(Nodes.as(find(row, "Description"), "TextLabel").Text):toBe("Added")
		options:set({
			typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha", description = "Changed" }),
			typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
		})
		expect((find(find(world.screen, "MenuPanel"), "a"))):toBe(row)
		expect(Nodes.as(find(row, "Description"), "TextLabel").Text):toBe("Changed")
		Nodes.fire(Nodes.as(find(find(world.screen, "MenuPanel"), "b"), "TextButton").Activated)
		expect(selected:peek().b):toBe(true)
		expect((opened:peek())):toBe(true)
		options:set({ { value = "b", label = "Coast" } })
		expect(selected:peek().a):toBe(true)
		expect(Nodes.as(find(world.screen, "Trigger"), "TextButton").Text):toBe("Coast")
		world.stop()
	end)

	case("forgives near-miss backdrop taps and closes only the top native modal", function()
		local outer, inner = Compose.cell(true), Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.Sheet {
					isPresented = outer,
					detent = Compose.cell("medium"),
					content = function(): Instance
						return UI.Button { label = "Outer" }
					end,
				},
				UI.Sheet {
					isPresented = inner,
					detent = Compose.cell("medium"),
					content = function(): Instance
						return UI.Button { label = "Inner" }
					end,
				},
			}
		end)
		local panel = assert(find(world.screen, "SheetPanel"))
		world.engine.environment.poke(panel, "AbsolutePosition", world.engine.types.Vector2.new(100, 100))
		world.engine.environment.poke(panel, "AbsoluteSize", world.engine.types.Vector2.new(200, 200))
		local backdrop = Nodes.as(find(world.screen, "DismissTarget"), "TextButton")
		Nodes.fire(backdrop.Activated, { Position = world.engine.types.Vector2.new(90, 150) })
		expect((outer:peek())):toBe(true)
		inner:set(true)
		Nodes.fire(backdrop.Activated, { Position = world.engine.types.Vector2.new(50, 150) })
		expect((outer:peek())):toBe(true)
		local top
		for _, node in world.screen:GetDescendants() do
			if node.Name == "DismissTarget" and node ~= backdrop then
				top = node
			end
		end
		expect(top ~= nil):toBe(true)
		Nodes.fire(Nodes.as(top, "TextButton").Activated, { Position = world.engine.types.Vector2.new(0, 0) })
		expect((inner:peek())):toBe(false)
		expect((outer:peek())):toBe(true)
		Nodes.fire(backdrop.Activated, { Position = world.engine.types.Vector2.new(50, 150) })
		expect((outer:peek())):toBe(false)
		world.stop()
	end)

	case("keeps the navigation handoff out of neighbouring scroll panes", function()
		for _, mode in
			typed<<{ "custom" | "false" | "limited" | "none" | "normal" }>>({
				"normal",
				"limited",
				"none",
				"false",
				"custom",
			})
		do
			local path = Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({})
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				local navigationstackProps1: NavigationProps.NavigationStackSpec<unknown> = {
					path = path,
					transition = if mode == "false" then false elseif mode == "custom" then { seconds = 0.2 } else nil,
					root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						content = function(): Instance
							return UI.VStack {
								UI.Button "RootAction" { label = "Root" },
								UI.Button "RootNext" { label = "Next" },
							}
						end,
					}),
					destinations = {
						detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
							content = function(): Instance
								return UI.Button "DetailAction" { label = "Detail" }
							end,
						}),
					},
				}
				return Host.Frame {
					UI.ScrollView "Neighbour" { UI.Button "Outside" { label = "Outside" } },
					UI.NavigationStack(navigationstackProps1),
				}
			end, { motionLevel = if mode == "none" then "none" else "normal" })
			if mode == "limited" then
				world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
			end
			local stack = Nodes.as(find(world.screen, "NavigationStack"), "Frame")
			local root = Nodes.as(find(stack, "@root"), "Frame")
			local original = Nodes.as(find(root, "RootAction"), "TextButton")
			world.gui.SelectedObject = original
			local outside, inactive = 0, 0
			local selection = world.gui:GetPropertyChangedSignal("SelectedObject"):Connect(function()
				local selected = world.gui.SelectedObject
				if selected and selected:IsDescendantOf(assert(find(world.screen, "Neighbour"))) then
					outside += 1
				end
			end)
			local function watch(panel: GuiObject)
				return panel:GetPropertyChangedSignal("Interactable"):Connect(function()
					local selected = world.gui.SelectedObject
					if not panel.Interactable and selected and selected:IsDescendantOf(panel) then
						inactive += 1
					end
				end)
			end
			local rootWatch = watch(root)
			path:set({ { id = "detail" } })
			world.settle()
			local detail = Nodes.as(find(stack, "detail"), "Frame")
			expect((assert(world.gui.SelectedObject):IsDescendantOf(detail))):toBe(true)
			local detailWatch = watch(detail)
			path:set({})
			world.settle()
			expect(world.gui.SelectedObject):toBe(original)
			path:set({ { id = "detail" } })
			world.engine.heartbeat:Fire(1 / 60)
			path:set({})
			world.settle()
			expect(world.gui.SelectedObject):toBe(original)
			original.Visible = false
			expect(world.gui.SelectedObject):toBe(find(root, "RootNext"))
			expect(outside):toBe(0)
			expect(inactive):toBe(0)
			selection:Disconnect()
			rootWatch:Disconnect()
			detailWatch:Disconnect()
			world.stop()
		end
	end)

	case("slides pages with parallax and restores selection after push and pop settle", function()
		local path = Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({})
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
					title = "Root",
					content = function(): Instance
						return UI.Button "RootAction" { label = "Root" }
					end,
				}),
				destinations = {
					detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						title = "Detail",
						content = function(): Instance
							return UI.Button "DetailAction" { label = "Detail" }
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		local stack = Nodes.as(find(world.screen, "NavigationStack"), "Frame")
		local root = Nodes.as(find(stack, "@root"), "Frame")
		world.gui.SelectedObject = Nodes.as(find(root, "RootAction"), "TextButton")
		path:set({ { id = "detail" } })
		local detail = Nodes.as(find(stack, "detail"), "Frame")
		expect(detail.Position.X.Scale):toBe(1)
		expect(detail.Interactable):toBe(true)
		expect(root.Interactable):toBe(false)
		expect(world.gui.SelectedObject):toBe(nil)
		local previous, elapsed = 1, 0
		while elapsed < 0.35 do
			world.engine.heartbeat:Fire(1 / 60)
			elapsed += 1 / 60
			local front, back = detail.Position.X.Scale, root.Position.X.Scale
			expect(front < previous):toBe(true)
			expect(back):toBeCloseTo(-0.3 * (1 - front), 1e-6)
			expect(root.Visible):toBe(true)
			expect(root.ClipsDescendants):toBe(true)
			expect(stack.ClipsDescendants):toBe(true)
			expect(Nodes.as(find(root, "Page"), "Frame").Size):toBe(world.engine.types.UDim2.fromScale(1, 1))
			expect(Nodes.as(find(root, "Dim"), "Frame").BackgroundTransparency):toBeCloseTo(1 - 0.1 * (1 - front), 1e-6)
			previous = front
		end
		expect(previous < 0.01):toBe(true)
		world.settle()
		expect(detail.Position.X.Scale):toBe(0)
		expect((assert(world.gui.SelectedObject):IsDescendantOf(detail))):toBe(true)
		expect(root.Visible):toBe(false)
		expect((find(root, "Dim"))):toBe(nil)
		expect(stack.ClipsDescendants):toBe(false)
		path:set({})
		expect(stack.ClipsDescendants):toBe(true)
		expect(detail.Position.X.Scale):toBe(0)
		expect(root.Visible):toBe(true)
		expect((not world.engine.environment.isAlive(detail))):toBe(false)
		expect(detail.Interactable):toBe(false)
		expect(root.Interactable):toBe(true)
		expect(world.gui.SelectedObject):toBe(nil)
		previous = 0
		for _ = 1, 12 do
			world.engine.heartbeat:Fire(1 / 60)
			local front = detail.Position.X.Scale
			expect(front > previous):toBe(true)
			expect(root.Position.X.Scale):toBeCloseTo(-0.3 * (1 - front), 1e-6)
			expect(not world.gui.SelectedObject or not world.gui.SelectedObject:IsDescendantOf(detail)):toBe(true)
			previous = front
		end
		world.settle()
		expect((not world.engine.environment.isAlive(detail))):toBe(true)
		expect(assert(world.gui.SelectedObject).Name):toBe("RootAction")
		expect(root.Position.X.Scale):toBe(0)
		expect(root.Visible):toBe(true)
		world.stop()
	end)

	case("slides replacement paths in without reversing and preserves distinct entry owners", function()
		for _, replacementDepth in { 1, 2, 3 } do
			local first: Navigation.NavigationEntry<number> = { id = "detail", value = 1 }
			local second: Navigation.NavigationEntry<number> = { id = "detail", value = 2 }
			local path = Compose.cell({ first, second })
			local bodies: { [number]: GuiObject } = {}
			local world = setup(function(UI: FacetControls)
				local spec: NavigationProps.NavigationStackSpec<number> = {
					path = path,
					root = {
						content = function()
							return UI.Text { text = "Root" }
						end,
					},
					destinations = {
						detail = {
							content = function(entry: Navigation.NavigationEntry<number>?): Instance
								local value = assert(assert(entry).value)
								local body = UI.Button { label = tostring(value) }
								bodies[value] = body
								return body
							end,
						},
					},
				}
				return UI.NavigationStack(spec)
			end)
			local outgoing = Nodes.as(assert(bodies[2]:FindFirstAncestor("detail")), "GuiObject")
			world.gui.SelectedObject = bodies[2]
			local replacement: { Navigation.NavigationEntry<number> } = {}
			for index = 1, replacementDepth do
				table.insert(replacement, { id = "detail", value = index + 10 })
			end
			path:set(replacement)
			local incoming = Nodes.as(assert(bodies[replacementDepth + 10]:FindFirstAncestor("detail")), "GuiObject")
			expect(incoming.Position.X.Scale):toBe(1)
			expect(outgoing.Position.X.Scale):toBe(0)
			expect(outgoing.Interactable):toBe(false)
			local previous = 1
			for _ = 1, 120 do
				world.engine.heartbeat:Fire(1 / 60)
				local position = incoming.Position.X.Scale
				expect(position >= 0 and position <= previous):toBe(true)
				if position > 0 then
					expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(outgoing))):toBe(true)
					expect(outgoing.Position.X.Scale):toBeCloseTo(-0.3 * (1 - position), 1e-6)
				end
				previous = position
			end
			expect(previous):toBe(0)
			expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(outgoing))):toBe(false)
			expect(world.gui.SelectedObject):toBe(bodies[replacementDepth + 10])
			if replacementDepth > 1 then
				local retained = bodies[replacementDepth + 9]
				local back = table.clone(replacement)
				table.remove(back)
				path:set(back)
				world.settle()
				expect(world.gui.SelectedObject):toBe(retained)
				expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(retained))):toBe(true)
			end
			world.stop()
		end
	end)

	case("places a new push above an interrupted pop", function()
		for _, elapsed in { 0, 4 } do
			local path = Compose.cell<<{ Navigation.NavigationEntry<string> }>>({ { id = "menu" } })
			local world = setup(function(UI: FacetControls)
				local controlProps: NavigationProps.NavigationStackSpec<string> = {
					path = path,
					root = {
						content = function()
							return UI.Button "HUD" { label = "Open" }
						end,
					},
					destinations = {
						menu = {
							content = function()
								return UI.Button { label = "Garage" }
							end,
						},
						garage = {
							content = function()
								return UI.Button "Equip" { label = "Equip" }
							end,
						},
					},
				}
				return UI.NavigationStack(controlProps)
			end)
			local menu = Nodes.as(find(world.screen, "menu"), "GuiObject")
			local root = Nodes.as(find(world.screen, "@root"), "GuiObject")
			world.gui.SelectedObject = menu:FindFirstChildWhichIsA("TextButton", true)
			path:set({})
			for _ = 1, elapsed do
				world.engine.heartbeat:Fire(1 / 60)
			end
			path:set({ { id = "garage" } })
			local garage = Nodes.as(find(world.screen, "garage"), "GuiObject")
			expect(garage.Position.X.Scale):toBe(1)
			expect(root.Visible):toBe(false)
			expect(menu.Interactable):toBe(false)
			for _ = 1, 8 do
				world.engine.heartbeat:Fire(1 / 60)
				expect(garage.Position.X.Scale > 0 and garage.Position.X.Scale < 1):toBe(true)
				expect(menu.Visible):toBe(true)
				expect(menu.Position.X.Scale):toBeCloseTo(-0.3 * (1 - garage.Position.X.Scale), 1e-6)
				expect(root.Visible):toBe(false)
			end
			world.settle()
			expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(menu))):toBe(false)
			expect(garage.Position.X.Scale):toBe(0)
			expect(assert(world.gui.SelectedObject).Name):toBe("Equip")
			path:set({})
			world.settle()
			expect(root.Visible):toBe(true)
			expect(assert(world.gui.SelectedObject).Name):toBe("HUD")
			world.stop()
		end
	end)
end
