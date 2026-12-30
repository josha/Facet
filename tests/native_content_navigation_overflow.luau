--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_content_navigation_fixtures").Compose
	local Vector2 = require("./lib/native_engine").types.Vector2
	local case = Cases.harness(verifyHarness, "native_content_navigation::native content navigation deltas::")
	local tabList = require("./native_content_navigation_tab_fixtures").tabList

	case("moves more than five phone tabs from the bottom bar to the top strip", function()
		for _, count in { 5, 6 } do
			local world = worlds.new(function(UI, Host)
				local tabs = {}
				for index = 1, count do
					table.insert(
						tabs,
						typed<<FixtureNavigationTypes.Tab>>({
							id = `t{index}`,
							label = `Tab {index}`,
							content = function(): Instance
								return Host.Frame {}
							end,
						})
					)
				end
				return UI.TabView "Phone" { selection = Compose.cell("t1"), tabs = tabs }
			end, { motionLevel = "none" })
			local view = world.get("Phone", "Frame")
			world.engine.environment.poke(view, "AbsoluteSize", Vector2.new(390, 800))
			Verify.expect(Nodes.as(view:FindFirstChild("TabBand"), "Frame").Position.Y.Scale)
				:toBe(if count > 5 then 0 else 1)
			world.stop()
		end
	end)

	case("keeps a sidebar rail below the engine top bar when the page reaches the top edge", function()
		local world = worlds.new(function(UI, Host)
			return UI.TabView {
				selection = Compose.cell("home"),
				placement = "sidebar",
				tabs = tabList(Host),
			}
		end, { motionLevel = "none" })
		local engine = world.engine
		local T = engine.types
		engine.environment.fakeOn(world.gui, "GetGuiInset", function()
			return T.Vector2.new(0, 87), T.Vector2.zero
		end)
		local view = world.get("TabView", "Frame")
		world.resize(view, 749, 381)
		engine.environment.poke(view, "AbsolutePosition", T.Vector2.new(0, -87))
		engine.environment.poke(world.gui, "TopbarInset", T.Rect.new(246, 0, 749, 87))
		Verify.expect(world.get("TabBand", "Frame").Position.Y.Offset):toBe(87)
		engine.environment.poke(world.gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
		Verify.expect(world.get("TabBand", "Frame").Position.Y.Offset):toBe(0)
		world.stop()
	end)

	case("clips its tab strip only while the tabs overflow, so a tab's chrome shadow is not cut", function()
		local world = worlds.new(function(UI, Host)
			return UI.TabView {
				selection = Compose.cell("home"),
				placement = "topBar",
				tabs = tabList(Host),
			}
		end, { motionLevel = "none" })
		local tabs = world.get("Tabs", "ScrollingFrame")
		world.engine.environment.poke(tabs, "AbsoluteWindowSize", Vector2.new(300, 44))
		world.engine.environment.poke(tabs, "AbsoluteCanvasSize", Vector2.new(300, 44))
		Verify.expect(tabs.ClipsDescendants):toBe(false)
		world.engine.environment.poke(tabs, "AbsoluteCanvasSize", Vector2.new(420, 44))
		Verify.expect(tabs.ClipsDescendants):toBe(true)
		world.stop()
	end)

	case("nests a TabView that a page builds later inside one of its branches", function()
		local selection, inner = Compose.cell("home"), Compose.cell("foryou")
		local shown = Compose.cell(false)
		local world = worlds.new(function(UI, Host)
			return UI.TabView {
				Name = "Outer",
				selection = selection,
				tabs = {
					typed<<FixtureNavigationTypes.Tab>>({
						id = "home",
						label = "Home",
						content = function(): Instance
							return Host.Frame {
								Name = "Branch",
								Compose.show(shown, function()
									return UI.TabView {
										Name = "Inner",
										selection = inner,
										tabs = {
											typed<<FixtureNavigationTypes.Tab>>({
												id = "foryou",
												label = "For you",
												content = function(): Instance
													return Host.Frame {}
												end,
											}),
											typed<<FixtureNavigationTypes.Tab>>({
												id = "charts",
												label = "Charts",
												content = function(): Instance
													return Host.Frame {}
												end,
											}),
										},
									}
								end),
							}
						end,
					}),
					typed<<FixtureNavigationTypes.Tab>>({
						id = "feed",
						label = "Feed",
						content = function(): Instance
							return Host.Frame {}
						end,
					}),
				},
			}
		end, { motionLevel = "none" })
		local outer = world.get("Outer", "Frame")
		world.engine.environment.poke(outer, "AbsoluteSize", Vector2.new(390, 800))
		shown:set(true)
		local innerView = world.get("Inner", "Frame")
		world.engine.environment.poke(innerView, "AbsoluteSize", Vector2.new(390, 700))
		local innerTabs = Nodes.as(innerView:FindFirstChild("TabBand"), "Frame")
		Verify.expect(innerTabs.Position.Y.Scale):toBe(0)
		Verify.expect(innerTabs.Position.Y.Offset):toBe(0)
		Verify.expect(Nodes.as(outer:FindFirstChild("TabBand"), "Frame").Position.Y.Scale):toBe(1)
		world.stop()
	end)
end
