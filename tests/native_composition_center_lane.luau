--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Facet = require("../src")
	local Compose = require("./native_composition_fixtures").Compose
	local make = require("./native_composition_fixtures").make
	local sized = require("./native_composition_fixtures").sized
	local scenario = Cases.bdd(it, "native_composition::Composition::")

	scenario("stacks a center-lane zone under its corners when no region can give way", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local item: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { wide(92, 149) } }
		local map: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { wide(96, 96) } }
		local panel: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(200, 150) } }
		local forms, _, shift = resolver.resolve(327, 628, 8, { item, map, panel })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(1)
		expect(forms[3]):toBe(1)
		expect(shift.top):toBe(157)
		expect(shift.bottom):toBe(0)
		local list: Declared = { zone = "left", rank = 4, mayDrop = true, sizes = { wide(60, 94) } }
		forms, _, shift = resolver.resolve(327, 628, 8, { item, map, panel, list })
		expect(forms[4]):toBe(0)
		expect(shift.top):toBe(157)
		local narrow: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(100, 40) } }
		forms, _, shift = resolver.resolve(327, 628, 8, { item, map, narrow })
		expect(shift.top):toBe(0)
		local tip: Declared = { zone = "top", rank = 2, mayDrop = true, sizes = { wide(200, 60) } }
		forms, _, shift = resolver.resolve(327, 628, 8, { item, map, tip })
		expect(forms[3]):toBe(0)
		expect(shift.top):toBe(0)
		local banner: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(400, 60) } }
		local overflow
		forms, _, shift, overflow = resolver.resolve(327, 628, 8, { item, map, banner })
		expect(shift.top):toBe(157)
		expect(#overflow):toBe(1)
		expect(overflow[1]):toBe(3)

		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local root: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			root = UI.Composition {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region { Name = "Item", zone = "topLeft", rank = 1, Host.Frame { Name = "ItemFull" } },
				UI.Region { Name = "Map", zone = "topRight", rank = 1, Host.Frame { Name = "MapFull" } },
				UI.Region { Name = "Panel", zone = "top", rank = 1, Host.Frame { Name = "PanelFull" } },
			}
			return root
		end, layer)
		sized(engine, Nodes.as(root:FindFirstChild("ItemFull", true), "Frame"), 92, 149)
		sized(engine, Nodes.as(root:FindFirstChild("MapFull", true), "Frame"), 96, 96)
		sized(engine, Nodes.as(root:FindFirstChild("PanelFull", true), "Frame"), 200, 150)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 327, 628)
		local top = Nodes.as(root:FindFirstChild("Top", true), "Frame")
		expect(top.Position):toBe(engine.types.UDim2.new(0.5, 0, 0, 157))
		sized(engine, Nodes.as(root:FindFirstChild("PanelFull", true), "Frame"), 100, 40)
		expect(top.Position):toBe(engine.types.UDim2.new(0.5, 0, 0, 0))
		runtime:dispose()
	end)

	scenario("moves a center-lane zone beside its row's one occupied corner before it stacks the zone", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local function wide(x: number, y: number)
			return { x = x, y = y }
		end
		local wallet: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { wide(103, 102) } }
		local goals: Declared = {
			zone = "top",
			rank = 2,
			mayDrop = false,
			sizes = { wide(308, 27), wide(180, 27), wide(308, 31), wide(180, 27) },
		}
		local forms, _, shift, overflow = resolver.resolve(373, 688, 8, { wallet, goals })
		expect(forms[1]):toBe(1)
		expect(forms[2]):toBe(2)
		expect(shift.top):toBe(0)
		expect(shift.leanTop):toBe(55.5)
		expect(#overflow):toBe(0)
		local map: Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { wide(44, 44) } }
		forms, _, shift = resolver.resolve(373, 688, 8, { wallet, goals, map })
		expect(forms[2]):toBe(1)
		expect(shift.top):toBe(110)
		expect(shift.leanTop):toBe(0)
		local mirrored: Declared = { zone = "bottomRight", rank = 1, mayDrop = false, sizes = { wide(70, 70) } }
		local notice: Declared = { zone = "bottom", rank = 3, mayDrop = false, sizes = { wide(260, 40) } }
		forms, _, shift = resolver.resolve(373, 688, 8, { mirrored, notice })
		expect(forms[2]):toBe(1)
		expect(shift.bottom):toBe(0)
		expect(shift.leanBottom):toBe(-39)
		local roomy: Declared = { zone = "top", rank = 2, mayDrop = false, sizes = { wide(140, 27) } }
		forms, _, shift = resolver.resolve(373, 688, 8, { wallet, roomy })
		expect(shift.leanTop):toBe(0)

		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local root: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			root = UI.Composition {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region { Name = "Wallet", zone = "topLeft", rank = 1, Host.Frame { Name = "WalletFull" } },
				UI.Region {
					Name = "Goals",
					zone = "top",
					rank = 2,
					Host.Frame { Name = "GoalsWide" },
					Host.Frame { Name = "GoalsLine" },
				},
			}
			return root
		end, layer)
		sized(engine, Nodes.as(root:FindFirstChild("WalletFull", true), "Frame"), 103, 102)
		sized(engine, Nodes.as(root:FindFirstChild("GoalsWide", true), "Frame"), 308, 27)
		sized(engine, Nodes.as(root:FindFirstChild("GoalsLine", true), "Frame"), 180, 27)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 373, 688)
		local top = Nodes.as(root:FindFirstChild("Top", true), "Frame")
		expect(top.Position):toBe(engine.types.UDim2.new(0.5, 55.5, 0, 0))
		sized(engine, Nodes.as(root:FindFirstChild("GoalsLine", true), "Frame"), 120, 27)
		sized(engine, Nodes.as(root:FindFirstChild("GoalsWide", true), "Frame"), 140, 27)
		expect(top.Position):toBe(engine.types.UDim2.new(0.5, 0, 0, 0))
		runtime:dispose()
	end)

	scenario("discloses a stepped-down region's richest content in context, anchored at the region", function()
		local overlay = require("./lib/overlay_world")
		local form = Compose.cell(1)
		local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Rounds" {
					zone = "topLeft",
					rank = 1,
					Host.Frame { Name = "RoundsFull" },
				},
				UI.Region "Tasks" {
					zone = "left",
					rank = 2,
					form = form,
					expand = function(): Instance
						return Host.TextLabel "TasksRich" { Text = "Win a round" }
					end,
					Host.Frame { Name = "TasksFull" },
					Host.Frame { Name = "TasksChip" },
				},
			}
		end))
		for name, size in
			typed<<{ [string]: { number } }>>({
				RoundsFull = { 120, 44 },
				TasksFull = { 240, 130 },
				TasksChip = { 90, 30 },
			})
		do
			w.size(Nodes.as(w.find(name), "Frame"), size[1], size[2])
		end
		local zones = Nodes.as(w.find("Zones"), "Frame")
		w.size(zones, 800, 400)
		local cover = Nodes.as(Nodes.as(w.find("Tasks"), "Frame"):FindFirstChild("Expand"), "TextButton")
		expect((form:peek())):toBe(1)
		expect(cover.Visible):toBe(false)
		w.size(zones, 800, 150)
		expect((form:peek())):toBe(2)
		expect(cover.Visible):toBe(true)
		expect(cover.ZIndex < 0):toBe(true)
		expect(Nodes.as(w.find("Tasks"), "Frame").AutomaticSize):toBe(w.Enum.AutomaticSize.None)
		expect(Nodes.as(w.find("Tasks"), "Frame").Size):toBe(w.engine.types.UDim2.fromOffset(90, 44))
		expect(cover.Size):toBe(w.engine.types.UDim2.fromScale(1, 1))
		Nodes.fire(cover.Activated)
		expect(w.find("TasksRich") ~= nil):toBe(true)
		expect((assert(w.find("ExpandModal")):GetAttribute("FacetRoute"))):toBe("popover")
		w.size(zones, 800, 400)
		expect((form:peek())):toBe(1)
		expect((w.find("TasksRich"))):toBeNil()
		w.stop()
	end)

	scenario("pops a region's new form through the theme StyleSheet scale transition", function()
		local overlay = require("./lib/overlay_world")
		local transitionOf = require("./lib/transition")
		local package = Facet.themes.neutralPackage()
		local form = Compose.cell(1)
		local sheet: StyleSheet? = nil
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, engine, _gui, runtime)
			local made = Facet.themes.createStyleSheet(runtime, package, { types = engine.types })
			sheet = made
			return Host.Frame {
				Size = engine.types.UDim2.fromScale(1, 1),
				made,
				Host.StyleLink { StyleSheet = Compose.static(made) },
				UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Tasks" {
						zone = "left",
						rank = 1,
						form = form,
						reveal = false,
						Host.Frame { Name = "TasksFull" },
						Host.Frame { Name = "TasksChip" },
					},
				},
			}
		end, nil, { runService = true })
		local rules: { [string]: StyleRule } = {}
		for _, rule in assert(sheet):GetChildren() do
			if rule:IsA("StyleRule") then
				rules[rule.Selector] = rule
			end
		end
		local base, rest = rules[".facet-region-pop"], rules[".facet-region-pop#Rest"]
		expect(base:GetProperties().Scale):toBe(1)
		expect(rest:GetProperties().Scale):toBe(assert(package.metrics.motion.materialize).modal)
		expect(assert(transitionOf(base, "Scale")).Time):toBeFloat32(assert(package.metrics.motion.durations).regionPop)
		expect(assert(transitionOf(rest, "Scale")).Time):toBe(0)
		w.size(Nodes.as(w.find("TasksFull"), "Frame"), 240, 130)
		w.size(Nodes.as(w.find("TasksChip"), "Frame"), 90, 30)
		local zones = Nodes.as(w.find("Zones"), "Frame")
		w.size(zones, 800, 400)
		local pop = assert(Nodes.as(w.find("Tasks"), "Frame"):FindFirstChildWhichIsA("UIScale"))
		expect(pop:HasTag("facet-region-pop")):toBe(true)
		expect(pop.Name):toBe("Pop")
		w.size(zones, 800, 100)
		expect((form:peek())):toBe(2)
		expect(pop.Name):toBe("Rest")
		w.advance(1 / 60)
		expect(pop.Name):toBe("Pop")
		w.size(zones, 800, 400)
		expect((form:peek())):toBe(1)
		expect(pop.Name):toBe("Rest")
		w.advance(1)
		expect(pop.Name):toBe("Pop")
		w.stop()
	end)

	scenario("leaves a Show hidden disc in place of a dropped region that can reveal, unless reveal is off", function()
		local overlay = require("./lib/overlay_world")
		for _, reveal in { true, false } do
			local form = Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Rounds" {
						zone = "topLeft",
						rank = 1,
						Host.Frame { Name = "RoundsFull" },
					},
					UI.Region "Feed" {
						zone = "left",
						rank = 2,
						mayDrop = true,
						reveal = if reveal then nil else false,
						form = form,
						expand = function(): Instance
							return Host.TextLabel "FeedRich" { Text = "Ravi eliminated Mo" }
						end,
						Host.Frame { Name = "FeedFull" },
					},
				}
			end)
			w.size(Nodes.as(w.find("RoundsFull"), "Frame"), 120, 44)
			w.size(Nodes.as(w.find("FeedFull"), "Frame"), 240, 130)
			local disc = Nodes.maybe(w.find("Reveal"), "Frame")
			expect(disc ~= nil):toBe(reveal)
			if disc then
				w.size(disc, 28, 20)
			end
			local zones = Nodes.as(w.find("Zones"), "Frame")
			w.size(zones, 800, 400)
			expect((form:peek())):toBe(1)
			w.size(zones, 800, 160)
			expect((form:peek())):toBe(if reveal then 2 else 0)
			if disc then
				expect(Nodes.as(disc.Parent, "Frame").Visible):toBe(true)
				expect(Nodes.as(Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Expand"), "TextButton").Visible):toBe(
					true
				)
				Nodes.fire(Nodes.as(Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Expand"), "TextButton").Activated)
				expect(w.find("FeedRich") ~= nil):toBe(true)
				w.size(zones, 800, 400)
				expect((w.find("FeedRich"))):toBeNil()
			end
			w.stop()
		end
	end)

	scenario("brings a dropped region back when its content shrinks while the region is hidden", function()
		local overlay = require("./lib/overlay_world")
		for _, reveal in { true, false } do
			local form = Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Place" {
						zone = "topRight",
						rank = 1,
						Host.Frame { Name = "PlaceFull" },
					},
					UI.Region "Map" {
						zone = "topRight",
						rank = 2,
						mayDrop = true,
						reveal = reveal,
						form = form,
						Host.Frame { Name = "MapFull" },
					},
				}
			end)
			local function laidOut(name: string, x: number, y: number)
				local node = Nodes.as(w.find(name), "Frame")
				local hidden, at = 0, node
				while at:IsA("GuiObject") do
					hidden += if at.Visible then 0 else 1
					at = at.Parent
				end
				if hidden < 2 then
					w.size(node, x, y)
				end
			end
			local map, region = Nodes.as(w.find("MapFull"), "Frame"), Nodes.as(w.find("Map"), "Frame")
			local home = Nodes.as(map.Parent, "Frame")
			laidOut("PlaceFull", 80, 40)
			laidOut("MapFull", 160, 160)
			if reveal then
				w.size(Nodes.as(w.find("Reveal"), "Frame"), 28, 160)
			end
			local zones = Nodes.as(w.find("Zones"), "Frame")
			w.size(zones, 390, 700)
			expect((form:peek())):toBe(1)
			w.size(zones, 390, 150)
			expect((form:peek())):toBe(0)
			expect(region.Visible):toBe(false)
			expect(home.Visible):toBe(false)
			laidOut("MapFull", 90, 90)
			expect((form:peek())):toBe(1)
			expect(region.Visible):toBe(true)
			expect(map.Parent):toBe(home)
			expect(home.Parent):toBe(region)
			expect(home.Visible):toBe(true)
			w.stop()
		end
	end)

	scenario(
		"reveals a dropped region's own content in place when it has no expand, and puts the same node back",
		function()
			local overlay = require("./lib/overlay_world")
			local form = Compose.cell(1)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Rounds" {
						zone = "topLeft",
						rank = 1,
						Host.Frame { Name = "RoundsFull" },
					},
					UI.Region "Feed" {
						zone = "left",
						rank = 2,
						mayDrop = true,
						form = form,
						Host.Frame { Name = "FeedFull" },
					},
				}
			end)
			local feed = Nodes.as(w.find("FeedFull"), "Frame")
			local home = Nodes.as(feed.Parent, "Frame")
			w.size(Nodes.as(w.find("RoundsFull"), "Frame"), 120, 44)
			w.size(feed, 240, 130)
			w.size(Nodes.as(w.find("Reveal"), "Frame"), 28, 20)
			local zones = Nodes.as(w.find("Zones"), "Frame")
			w.size(zones, 800, 400)
			w.size(zones, 800, 160)
			expect((form:peek())):toBe(2)
			local target = Nodes.as(Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Expand"), "TextButton")
			expect(target.Visible):toBe(true)
			Nodes.fire(target.Activated)
			expect(w.find("ExpandModal") ~= nil):toBe(true)
			expect(assert(feed.Parent).Name):toBe("Hosted")
			expect((feed:IsDescendantOf(Nodes.as(w.find("ExpandModal"), "Frame")))):toBe(true)
			w.size(feed, 200, 100)
			w.size(zones, 800, 400)
			expect((form:peek())):toBe(1)
			expect(feed.Parent):toBe(home)
			expect(feed.Parent ~= nil and home.Visible):toBe(true)
			w.stop()
		end
	)
end
