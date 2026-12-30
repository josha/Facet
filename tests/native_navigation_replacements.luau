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
	local Shared = require("../src/ui/types")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local engines = require("./lib/native_engine")
	local play = require("./native_navigation_fixtures").play
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("settles interrupted replacements and retains Back history across motion policies", function()
		for _, mode in { "normal", "limited", "none", "false", "custom" } do
			local path = Compose.cell<<{ Navigation.NavigationEntry<number> }>>({ { id = "detail", value = 1 } })
			local bodies: { [number]: GuiObject } = {}
			local world = setup(function(UI: FacetControls)
				local spec: NavigationProps.NavigationStackSpec<number> = {
					path = path,
					transition = if mode == "false" then false elseif mode == "custom" then { seconds = 0.2 } else nil,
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
			end, {
				motionLevel = if mode == "limited" then "limited" elseif mode == "none" then "none" else "normal",
			})
			world.gui.SelectedObject = bodies[1]
			local retained: Navigation.NavigationEntry<number> = { id = "detail", value = 2 }
			path:set({ retained, { id = "detail", value = 3 } })
			local retainedBody = bodies[2]
			for _ = 1, 4 do
				world.engine.heartbeat:Fire(1 / 60)
			end
			path:set({ retained })
			world.settle()
			expect(bodies[2]):toBe(retainedBody)
			expect(world.gui.SelectedObject):toBe(retainedBody)
			expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(bodies[1]))):toBe(false)
			expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(bodies[3]))):toBe(false)
			path:set({ { id = "detail", value = 4 } })
			for _ = 1, 4 do
				world.engine.heartbeat:Fire(1 / 60)
			end
			path:set({ { id = "detail", value = 5 } })
			local incoming = Nodes.as(assert(bodies[5]:FindFirstAncestor("detail")), "GuiObject")
			local previous = incoming.Position.X.Scale
			for _ = 1, 120 do
				world.engine.heartbeat:Fire(1 / 60)
				local position = incoming.Position.X.Scale
				expect(position >= 0 and position <= previous):toBe(true)
				if mode ~= "normal" then
					expect(position):toBe(0)
				end
				previous = position
			end
			expect(previous):toBe(0)
			expect(world.gui.SelectedObject):toBe(bodies[5])
			for value = 1, 4 do
				expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(bodies[value]))):toBe(false)
			end
			path:set({})
			world.settle()
			expect(world.engine.environment.isAlive(VerifyRoblox.assertInstance(bodies[5]))):toBe(false)
			world.stop()
		end
	end)

	case("keeps a stack that fills its ScreenGui unclipped while its pages move", function()
		local path = Compose.cell<<{ NavigationFixtures.NavigationEntry<string> }>>({})
		local world = setup(function(UI: FacetControls)
			local controlProps: NavigationProps.NavigationStackSpec<string> = {
				path = path,
				root = typed<<NavigationFixtures.NavigationDestination<string>>>({
					title = "Root",
					content = function(): Instance
						return UI.Button "RootAction" { label = "Root" }
					end,
				}),
				destinations = {
					detail = typed<<NavigationFixtures.NavigationDestination<string>>>({
						title = "Detail",
						content = function(): Instance
							return UI.Button "DetailAction" { label = "Detail" }
						end,
					}),
				},
			}
			return UI.NavigationStack(controlProps)
		end)
		local V2 = world.engine.types.Vector2
		local stack = Nodes.as(find(world.screen, "NavigationStack"), "Frame")
		world.engine.environment.poke(world.screen, "AbsoluteSize", V2.new(1280, 720))
		world.engine.environment.poke(stack, "AbsoluteSize", V2.new(1280, 720))
		path:set({ { id = "detail" } })
		expect(Nodes.as(find(stack, "detail"), "Frame").Position.X.Scale):toBe(1)
		expect(stack.ClipsDescendants):toBe(false)
		world.settle()
		path:set({})
		expect(Nodes.as(find(stack, "detail"), "Frame").Position.X.Scale):toBe(0)
		expect(stack.ClipsDescendants):toBe(false)
		world.settle()
		world.engine.environment.poke(stack, "AbsoluteSize", V2.new(640, 720))
		path:set({ { id = "detail" } })
		expect(stack.ClipsDescendants):toBe(true)
		world.settle()
		expect(stack.ClipsDescendants):toBe(false)
		world.stop()
	end)

	case("pushes and pops without travel under reduced motion (a fade) or a false transition (none)", function()
		for _, mode in typed<<{ "false" | "reduced" }>>({ "reduced", "false" }) do
			local path = Compose.cell<<{ NavigationFixtures.NavigationEntry<unknown> }>>({})
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
					path = path,
					transition = if mode == "false" then false else nil,
					root = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
						title = "Root",
						content = Host.Frame "RootBody" {},
					}),
					destinations = {
						detail = typed<<NavigationFixtures.NavigationDestination<unknown>>>({
							title = "Detail",
							content = Host.Frame "DetailBody" {},
						}),
					},
				}
				return UI.NavigationStack(controlProps)
			end)
			world.engine.environment.poke(
				VerifyRoblox.assertInstance(world.gui),
				"ReducedMotionEnabled",
				mode == "reduced"
			)
			local stack = Nodes.as(find(world.screen, "NavigationStack"), "Frame")
			local root = Nodes.as(find(stack, "@root"), "Frame")
			path:set({ { id = "detail" } })
			local detail = Nodes.as(find(stack, "detail"), "Frame")
			expect(detail.Position.X.Scale):toBe(0)
			expect(root.Visible):toBe(false)
			expect(stack.ClipsDescendants):toBe(false)
			world.engine.heartbeat:Fire(1 / 60)
			if mode == "reduced" then
				expect(detail.Position.X.Scale):toBe(0)
				world.engine.heartbeat:Fire(0.16)
			end
			expect((engines.connections(world.engine.heartbeat))):toBe(0)
			path:set({})
			expect((not world.engine.environment.isAlive(detail))):toBe(true)
			expect(root.Visible):toBe(true)
			world.stop()
		end
	end)

	it("keeps the outgoing tab visible until incoming collection rows can paint", function(_own, t)
		for _, grouped in { true, false } do
			local selection = Compose.cell("one")
			local hidden = Compose.cell(1)
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				return UI.TabView {
					selection = selection,
					placement = "none",
					retention = "top",
					tabs = {
						{
							id = "one",
							content = function()
								return Host.Frame "OneBody" {}
							end,
						},
						{
							id = "two",
							content = function(): GuiObject
								if not grouped then
									return Host.Frame "TwoBody" {
										Attributes = typed<<Shared.Attributes>>({
											FacetCollectionRow = true,
											FacetCollectionReady = function(use)
												return use(hidden) == 0
											end,
										}),
									}
								end
								return Host.CanvasGroup "TwoBody" {
									Attributes = typed<<Shared.Attributes>>({ FacetCollectionRow = true }),
									GroupTransparency = hidden,
								}
							end,
						},
					},
				}
			end, { preRender = true })
			t:defer(world.stop)
			local function step()
				for _, node in world.screen:GetDescendants() do
					if node:IsA("GuiObject") then
						world.engine.environment.poke(node, "AbsoluteSize", world.engine.types.Vector2.new(400, 240))
					end
					if node:IsA("TextLabel") or node:IsA("TextButton") then
						world.engine.environment.poke(node, "TextBounds", world.engine.types.Vector2.new(40, 20))
					end
				end
				world.engine.heartbeat:Fire(1 / 60)
			end
			for _ = 1, 30 do
				step()
			end
			local one = Nodes.as(fadeKit.layer(assert(find(world.screen, "OneBody"))), "Frame")
			selection:set("two")
			for _ = 1, 20 do
				step()
				t:expect(fadeKit.of(one)):toBe(0)
			end
			hidden:set(0)
			for _ = 1, 30 do
				step()
			end
			t:expect(find(world.screen, "OneBody")):toBe(nil)
			t:expect(fadeKit.of(Nodes.as(fadeKit.layer(assert(find(world.screen, "TwoBody"))), "Frame"))):toBe(0)
		end
	end)

	it("shows the incoming tab when its collection rows have no area to paint", function(_own, t)
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = selection,
				placement = "none",
				retention = "top",
				tabs = {
					{
						id = "one",
						content = function()
							return Host.Frame "OneBody" {}
						end,
					},
					{
						id = "two",
						content = function()
							return Host.Frame "TwoBody" {
								Host.CanvasGroup "EmptyRow" {
									Attributes = typed<<Shared.Attributes>>({
										FacetCollectionRow = true,
										FacetCollectionReady = false,
									}),
									GroupTransparency = 1,
								},
							}
						end,
					},
				},
			}
		end, { preRender = true })
		t:defer(world.stop)
		local function step()
			for _, node in world.screen:GetDescendants() do
				if node:IsA("GuiObject") and node.Name ~= "EmptyRow" then
					world.engine.environment.poke(node, "AbsoluteSize", world.engine.types.Vector2.new(400, 240))
				end
				if node:IsA("TextLabel") or node:IsA("TextButton") then
					world.engine.environment.poke(node, "TextBounds", world.engine.types.Vector2.new(40, 20))
				end
			end
			world.engine.heartbeat:Fire(1 / 60)
		end
		for _ = 1, 30 do
			step()
		end
		selection:set("two")
		for _ = 1, 60 do
			step()
		end
		t:expect(find(world.screen, "OneBody")):toBe(nil)
		t:expect(fadeKit.of(Nodes.as(fadeKit.layer(assert(find(world.screen, "TwoBody"))), "Frame"))):toBe(0)
	end)

	it("reveals the tab view while collection rows outside their scroll window stay unprepared", function(_own, t)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = Compose.cell("one"),
				placement = "none",
				tabs = {
					{
						id = "one",
						content = function()
							return Host.ScrollingFrame "Feed" {
								Host.CanvasGroup "SpareRow" {
									Attributes = typed<<Shared.Attributes>>({
										FacetCollectionRow = true,
										FacetCollectionReady = false,
									}),
									GroupTransparency = 1,
								},
							}
						end,
					},
				},
			}
		end, { preRender = true })
		t:defer(world.stop)
		local Vector2 = world.engine.types.Vector2
		for _ = 1, 60 do
			for _, node in world.screen:GetDescendants() do
				if node:IsA("GuiObject") then
					world.engine.environment.poke(node, "AbsoluteSize", Vector2.new(400, 240))
					world.engine.environment.poke(
						node,
						"AbsolutePosition",
						if node.Name == "SpareRow" then Vector2.new(0, 900) else Vector2.new(0, 0)
					)
				end
				if node:IsA("ScrollingFrame") then
					world.engine.environment.poke(node, "AbsoluteWindowSize", Vector2.new(400, 240))
				end
			end
			world.engine.heartbeat:Fire(1 / 60)
		end
		t:expect(fadeKit.of(Nodes.as(find(world.screen, "TabView"), "Frame"))):toBe(0)
	end)

	it("reveals the tab view within the rest limit when a visible collection row never prepares", function(_own, t)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = Compose.cell("one"),
				placement = "none",
				tabs = {
					{
						id = "one",
						content = function()
							return Host.Frame "Feed" {
								Host.CanvasGroup "StuckRow" {
									Attributes = typed<<Shared.Attributes>>({
										FacetCollectionRow = true,
										FacetCollectionReady = false,
									}),
									GroupTransparency = 1,
								},
							}
						end,
					},
				},
			}
		end, { preRender = true })
		t:defer(world.stop)
		for _ = 1, 600 do
			for _, node in world.screen:GetDescendants() do
				if node:IsA("GuiObject") then
					world.engine.environment.poke(node, "AbsoluteSize", world.engine.types.Vector2.new(400, 240))
				end
			end
			world.engine.heartbeat:Fire(1 / 60)
		end
		t:expect(fadeKit.of(Nodes.as(find(world.screen, "TabView"), "Frame"))):toBe(0)
	end)

	case("crossfades tab pages without blocking the incoming page and shows the first page at once", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = selection,
				tabs = {
					{ id = "one", content = Host.Frame "OneBody" {} },
					{ id = "two", content = Host.Frame "TwoBody" {} },
				},
			}
		end)
		local one = Nodes.as(fadeKit.layer(assert(find(world.screen, "OneBody"))), "Frame")
		expect(one.ClassName):toBe("Frame")
		expect((fadeKit.of(one))):toBe(0)
		selection:set("two")
		local two = Nodes.as(fadeKit.layer(assert(find(world.screen, "TwoBody"))), "Frame")
		expect((fadeKit.of(two))):toBe(1)
		expect(two.Interactable):toBe(true)
		expect(one.Interactable):toBe(false)
		local previous = 1
		for _ = 1, 6 do
			world.engine.heartbeat:Fire(1 / 60)
			expect(fadeKit.of(two) < previous):toBe(true)
			expect((fadeKit.of(one))):toBeCloseTo(1 - fadeKit.of(two), 1e-6)
			expect(one.Visible):toBe(true)
			previous = fadeKit.of(two)
		end
		expect(previous > 0):toBe(true)
		for _ = 1, 7 do
			world.engine.heartbeat:Fire(1 / 60)
		end
		expect((fadeKit.of(two))):toBe(0)
		expect(one.Visible):toBe(false)
		world.engine.environment.poke(VerifyRoblox.assertInstance(world.gui), "ReducedMotionEnabled", true)
		selection:set("one")
		expect(one.Visible):toBe(true)
		play(world.engine, 0.16)
		expect((fadeKit.of(one))):toBe(0)
		expect(two.Visible):toBe(false)
		world.stop()
	end)
end
