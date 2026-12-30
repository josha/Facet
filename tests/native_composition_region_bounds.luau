--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Facet = require("../src")
	local Compose = require("./native_composition_fixtures").Compose
	local compositionEnv = require("./native_composition_fixtures").compositionEnv
	local make = require("./native_composition_fixtures").make
	local sized = require("./native_composition_fixtures").sized
	local actionRow = require("./native_composition_fixtures").actionRow
	local scenario = Cases.bdd(it, "native_composition::Composition::")

	scenario("gives the regions of a top row the height of the tallest one unless rows is fit", function()
		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local rows = Compose.cell<<"match" | "fit">>("match")
		local root: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			root = UI.Composition {
				gap = 8,
				padding = 0,
				topbar = false,
				rows = rows,
				UI.Region {
					Name = "Planet",
					zone = "top",
					rank = 1,
					Host.Frame {
						Name = "PlanetFull",
						AutomaticSize = engine.types.Enum.AutomaticSize.XY,
						Host.Frame { Name = "PlanetInner" },
					},
				},
				UI.Region {
					Name = "Order",
					zone = "top",
					rank = 2,
					Host.Frame {
						Name = "OrderFull",
						AutomaticSize = engine.types.Enum.AutomaticSize.XY,
						Host.Frame { Name = "OrderInner" },
					},
				},
			}
			return root
		end, layer)
		local planet = assert(root:FindFirstChild("PlanetFull", true))
		local order = assert(root:FindFirstChild("OrderFull", true))
		local function lift(node: Instance): number
			local floor = Nodes.maybe(node:FindFirstChild("Lift"), "UISizeConstraint")
			return if floor then floor.MinSize.Y else 0
		end
		local function size(node: Instance, width: number, inner: number, outer: number)
			sized(engine, assert(node:FindFirstChildWhichIsA("Frame")), width, inner)
			sized(engine, Nodes.as(node, "Frame"), width, outer)
		end
		size(planet, 230, 60, 60)
		size(order, 240, 40, 40)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1280, 720)
		expect(lift(order)):toBe(60)
		expect(lift(planet)):toBe(0)
		size(order, 240, 40, 60)
		expect(lift(order)):toBe(60)
		size(planet, 230, 30, 30)
		expect(lift(planet)):toBe(40)
		expect(lift(order)):toBe(0)
		rows:set("fit")
		expect(lift(planet)):toBe(0)
		expect(lift(order)):toBe(0)
		runtime:dispose()
	end)

	scenario("matches only the regions of a row whose heights are similar", function()
		local engine, runtime, UI = make()
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local root: Frame
		runtime.mount(function()
			local Host = Facet.host(runtime)
			local function region(name: string, rank: number): Frame
				return UI.Region {
					Name = name,
					zone = "top",
					rank = rank,
					Host.Frame {
						Name = name .. "Full",
						AutomaticSize = engine.types.Enum.AutomaticSize.XY,
						Host.Frame { Name = name .. "Inner" },
					},
				}
			end
			root = UI.Composition {
				gap = 8,
				padding = 0,
				topbar = false,
				region("Lap", 1),
				region("Place", 2),
				region("Board", 3),
			}
			return root
		end, layer)
		local lap = assert(root:FindFirstChild("LapFull", true))
		local place = assert(root:FindFirstChild("PlaceFull", true))
		local board = assert(root:FindFirstChild("BoardFull", true))
		local function lift(node: Instance): number
			local floor = Nodes.maybe(node:FindFirstChild("Lift"), "UISizeConstraint")
			return if floor then floor.MinSize.Y else 0
		end
		local function size(node: Instance, width: number, height: number)
			sized(engine, assert(node:FindFirstChildWhichIsA("Frame")), width, height)
			sized(engine, Nodes.as(node, "Frame"), width, height)
		end
		size(lap, 200, 44)
		size(place, 200, 52)
		size(board, 290, 343)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1280, 720)
		expect(lift(board)):toBe(0)
		expect(lift(place)):toBe(0)
		expect(lift(lap)):toBe(52)
		size(board, 290, 80)
		expect(lift(board)):toBe(0)
		expect(lift(place)):toBe(80)
		expect(lift(lap)):toBe(80)
		size(board, 290, 343)
		expect(lift(place)):toBe(0)
		expect(lift(lap)):toBe(52)
		runtime:dispose()
	end)

	scenario("lists the zones that hold a visible region outside the top bar strip", function()
		local resolver = require("../src/ui/composition_resolve")
		type Declared = resolver.Declared
		local declared: { Declared } = {
			{ zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 120, y = 44 } } },
			{ zone = "topRight", rank = 1, mayDrop = true, sizes = { { x = 96, y = 96 } } },
			{ zone = "bottom", rank = 1, mayDrop = false, sizes = { { x = 0, y = 0 } } },
			{ zone = "topbar", rank = 1, mayDrop = false, sizes = { { x = 44, y = 44 } } },
		}
		local zones = resolver.occupied(declared, { 1, 0, 1, 1 }, { false, false, false, false }, true)
		expect(zones.topLeft):toBe(true)
		expect(zones.topRight):toBeNil()
		expect(zones.bottom):toBeNil()
		expect(zones.top):toBeNil()
		zones = resolver.occupied(declared, { 1, 0, 1, 1 }, { false, false, false, true }, true)
		expect(zones.top):toBe(true)
	end)

	it("separates cached preview scopes while warning about duplicate zones within one scope", function()
		local env = compositionEnv()
		local warnings: { string } = {}
		env.warn = function(message: string)
			table.insert(warnings, message)
		end
		local ok, failure = pcall(function()
			local engine, runtime, _, gui = make()
			local layer = engine.new("ScreenGui")
			local stages: { Frame } = {}
			local stops: { () -> () } = {}
			local function preview(stage: Frame, name: string): () -> ()
				local UI = Facet.controls(runtime, {
					types = engine.types,
					guiService = gui,
					compositionScope = stage,
				})
				local root: Frame
				local stop = runtime.mount(function()
					local Host = Facet.host(runtime)
					root = UI.Composition(name) {
						padding = 0,
						topbar = false,
						UI.Region { zone = "topLeft", rank = 1, Host.Frame "Full" {} },
					}
					return root
				end, stage)
				sized(engine, Nodes.as(root:FindFirstChild("Full", true), "Frame"), 120, 44)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 390)
				return stop
			end
			for index = 1, 3 do
				local stage = engine.new("Frame")
				stage.Parent = layer
				stages[index] = stage
				stops[index] = preview(stage, "Composition")
			end
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(0)
			local stopDuplicate = preview(stages[1], "Duplicate")
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(1)
			expect(string.find(warnings[1], "'Duplicate' and 'Composition'", 1, true) ~= nil):toBe(true)
			stopDuplicate()
			stops[1]()
			preview(stages[1], "Replacement")
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(1)
			runtime:dispose()
			layer:Destroy()
		end)
		env.warn = nil
		if not ok then
			error(failure, 0)
		end
	end)

	scenario("warns once when two Compositions on one screen place regions in the same zone", function()
		local env = compositionEnv()
		local warnings: { string } = {}
		env.warn = function(...)
			local parts = {}
			for index = 1, select("#", ...) do
				table.insert(parts, tostring((select(index, ...))))
			end
			table.insert(warnings, table.concat(parts, " "))
		end
		local ok, err = pcall(function()
			local engine, runtime, UI = make()
			local screens = engine.new("Folder")
			local elsewhere = engine.new("Folder")
			local function hud(name: string, zone: "topLeft" | "topRight" | "bottom", parent: Instance)
				local layer = engine.new("ScreenGui")
				layer.Parent = parent
				local root: Frame
				local stop = runtime.mount(function()
					local Host = Facet.host(runtime)
					root = UI.Composition(name)({
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region {
							Name = name .. "Region",
							zone = zone,
							rank = 1,
							Host.Frame {
								Name = name .. "Full",
							},
						},
					})
					return root
				end, layer)
				sized(engine, Nodes.as(root:FindFirstChild(name .. "Full", true), "Frame"), 120, 44)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 390)
				return root, layer, stop
			end
			local _, _, stopScore = hud("Score", "topLeft", screens)
			local _, _, stopChat = hud("Chat", "topLeft", screens)
			hud("Map", "topRight", screens)
			hud("Other", "topLeft", elsewhere)
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(1)
			expect(warnings[1]):toBe(
				"Facet Composition: Compositions 'Chat' and 'Score' both place regions in the topLeft zone of one screen. Each Composition lays out only its own regions, so the regions can overlap. Keep the HUD of a screen in one Composition"
			)
			local _, hiddenLayer = hud("Quest", "topRight", screens)
			hiddenLayer.Enabled = false
			local empty = hud("Toast", "bottom", screens)
			sized(engine, Nodes.as(empty:FindFirstChild("ToastFull", true), "Frame"), 0, 0)
			hud("Banner", "bottom", screens)
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(1)
			hiddenLayer.Enabled = true
			engine.heartbeat:Fire(1)
			expect(#warnings):toBe(1)
			engine.heartbeat:Fire(1.5)
			expect(#warnings):toBe(2)
			expect(string.find(warnings[2], "'Quest' and 'Map'", 1, true) ~= nil):toBe(true)
			stopScore()
			stopChat()
			hud("Again", "topLeft", screens)
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(2)
			local _, movedLayer = hud("Moved", "bottom", elsewhere)
			movedLayer.Parent = screens
			engine.heartbeat:Fire(2.5)
			expect(#warnings):toBe(3)
			expect(string.find(warnings[3], "'Moved' and 'Banner'", 1, true) ~= nil):toBe(true)
			runtime:dispose()
		end)
		env.warn = nil
		if not ok then
			error(err, 0)
		end
	end)

	it("explains branch placement and reacts inside a stable Region form", function(_own, t)
		local engine, runtime, UI = make()
		local Host = Facet.host(runtime)
		local shown = Compose.cell(false)
		local layer = engine.new("ScreenGui")
		local ok, message = pcall(function()
			runtime.mount(function()
				return UI.Composition {
					Compose.show(shown, function()
						return UI.Region { zone = "top", rank = 1, Host.Frame {} }
					end),
				}
			end, layer)
		end)
		expect(ok):toBe(false)
		expect(string.find(tostring(message), "Put Compose.show inside a stable Region form", 1, true) ~= nil):toBe(
			true
		)
		runtime.mount(function()
			return UI.Composition {
				UI.Region "Controls" {
					zone = "top",
					rank = 1,
					Host.Frame "StableForm" {
						Compose.show(shown, function()
							return Host.Frame "DrivingControls" {}
						end),
					},
				},
			}
		end, layer)
		local stable = Nodes.as(layer:FindFirstChild("StableForm", true), "Frame")
		expect(stable ~= nil):toBe(true)
		expect(layer:FindFirstChild("DrivingControls", true)):toBe(nil)
		shown:set(true)
		expect(Nodes.as(layer:FindFirstChild("DrivingControls", true), "Frame").Parent):toBe(stable)
		shown:set(false)
		expect(layer:FindFirstChild("DrivingControls", true)):toBe(nil)
		expect(layer:FindFirstChild("StableForm", true)):toBe(stable)
		runtime:dispose()
	end)

	it("reports invalid form values at the Region boundary", function(_own, t)
		local candidates: { unknown } = { false, 42, "form", {}, function() end }
		for _, candidate in candidates do
			local engine, runtime, UI = make()
			local ok, message = pcall(function()
				runtime.mount(function()
					return Nodes.invoke(UI.Region, { zone = "top", rank = 1, candidate })
				end, engine.new("ScreenGui"))
			end)
			runtime:dispose()
			expect(ok):toBe(false)
			expect(string.find(tostring(message), "Facet Region forms must be GuiObjects", 1, true) ~= nil):toBe(true)
		end
	end)

	scenario(
		"refuses an unknown anchor, a rank that is not a whole number, and a child that is not a Region",
		function()
			local function refusal(body: (Facet.Controls, Facet.Host) -> Instance): string
				local engine, madeRuntime, madeControls = make()
				local runtime: Facet.Runtime = madeRuntime
				local UI: Facet.Controls = madeControls
				local ok, message = pcall(function()
					runtime.mount(function()
						return body(UI, Facet.host(runtime))
					end, engine.new("ScreenGui"))
				end)
				runtime:dispose()
				return if ok then "" else tostring(message)
			end
			expect(string.find(
				refusal(function(UI, Host)
					return Nodes.invoke(UI.Region, { zone = "middle", rank = 1, Host.Frame {} })
				end),
				"zone",
				1,
				true
			) ~= nil):toBe(true)
			expect(string.find(
				refusal(function(UI, Host)
					return UI.Region { zone = "top", rank = 1.5, Host.Frame {} }
				end),
				"rank",
				1,
				true
			) ~= nil):toBe(true)
			expect(string.find(
				refusal(function(UI, Host)
					return UI.Composition { Host.Frame {} }
				end),
				"UI.Region",
				1,
				true
			) ~= nil):toBe(true)
			expect(string.find(
				refusal(function(UI: Facet.Controls)
					return UI.Region { zone = "top", rank = 1 }
				end),
				"form",
				1,
				true
			) ~= nil):toBe(true)
			expect((refusal(function(UI: Facet.Controls)
				return UI.Composition { UI.fill() }
			end))):toBe("")
		end
	)

	it("lifts the bottom zones by the caption overhang so the row shares one baseline", function(_own, t)
		local root, engine, stop = actionRow({ captions = true })
		local T = engine.types
		local left = Nodes.as(root:FindFirstChild("BottomLeft", true), "Frame")
		local right = Nodes.as(root:FindFirstChild("BottomRight", true), "Frame")
		expect(left.Position):toBe(T.UDim2.new(0, 0, 1, -18))
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		local function centre(zone: Frame): number
			return 700 * zone.Position.Y.Scale + zone.Position.Y.Offset - 44 * zone.AnchorPoint.Y + 22
		end
		expect(centre(left)):toBe(centre(right))
		expect(centre(left)):toBe(660)
		sized(
			engine,
			Nodes.as(
				(Nodes.as(root:FindFirstChild("Garage", true), "TextButton")):FindFirstChild("Caption"),
				"TextLabel"
			),
			52,
			20
		)
		expect(left.Position):toBe(T.UDim2.new(0, 0, 1, -24))
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -24))
		stop()
		root, engine, stop = actionRow({ captions = false })
		T = engine.types
		expect((Nodes.as(root:FindFirstChild("BottomLeft", true), "Frame")).Position):toBe(T.UDim2.new(0, 0, 1, 0))
		expect((Nodes.as(root:FindFirstChild("BottomRight", true), "Frame")).Position):toBe(T.UDim2.new(1, 0, 1, 0))
		stop()
	end)

	it("drops the caption overhang of a bottom region that its author hides", function(_own, t)
		local shown = Compose.cell(true)
		local root, engine, stop = actionRow({ captions = true, shown = shown })
		local T = engine.types
		local left = Nodes.as(root:FindFirstChild("BottomLeft", true), "Frame")
		local right = Nodes.as(root:FindFirstChild("BottomRight", true), "Frame")
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		shown:set(false)
		expect(left.Position):toBe(T.UDim2.new(0, 0, 1, 0))
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, 0))
		shown:set(true)
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		stop()
	end)

	it("drops the caption overhang of a bottom region that gives way", function(_own, t)
		local form = Compose.cell(1)
		local root, engine, stop = actionRow({ captions = true, mayDrop = true, reveal = false, form = form })
		local T = engine.types
		local right = Nodes.as(root:FindFirstChild("BottomRight", true), "Frame")
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 240, 700)
		expect(form:peek()):toBe(0)
		expect(right.Position.Y.Offset):toBe(0)
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
		expect(form:peek()):toBe(1)
		expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
		stop()
	end)
end
