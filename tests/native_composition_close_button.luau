--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Roblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_composition_fixtures").Compose

	it("reports a Close button that repeats the Close in a Sheet's header", function()
		local function findings(closeButton: boolean?, label: string?): { string }
			local roots: { Roblox.Instance } = {}
			local viewport = { X = 390, Y = 844 }
			local engine, bridge = engineLib.new({
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return viewport
					end,
				},
			})
			local T = engine.types
			local player: PlayerGui = engine.new("PlayerGui")
			player.Parent = engine.new("DataModel")
			table.insert(roots, Roblox.assertInstance(player))
			local runtime = Facet.Roblox.createRuntime(engine)
			local UI = Facet.controls(runtime, { types = T, motionLevel = "none" })
			local app = Facet.app({ runtime = runtime, types = T, parent = player, motionLevel = "none" })
			local function noop() end
			app.mount(function()
				return UI.Sheet "ShopSheet" {
					title = "Shop",
					isPresented = Compose.cell(true),
					placement = "center",
					detents = { "hug" },
					closeButton = closeButton,
					content = function(): Instance
						return UI.VStack {
							width = "fill",
							gap = "s",
							UI.Button "Buy" { label = "Buy", onActivate = noop },
							UI.Button "Close" { label = label or "Close", appearance = "emphasis", onActivate = noop },
							UI.Button "Order" { label = "Cancel order", onActivate = noop },
						}
					end,
				}
			end)
			for _ = 1, 12 do
				assert(bridge.layout).step()
				engine.environment.step(1 / 60)
				engine.heartbeat:Fire(1 / 60)
			end
			local snapshot = Facet.review.collect({ root = player })
			snapshot.width, snapshot.height = viewport.X, viewport.Y
			local details: { string } = {}
			for _, finding in require("../src/ui/review_rules").analyze(snapshot).findings do
				if finding.rule == "duplicate-close" then
					table.insert(details, finding.detail)
				end
			end
			app.dispose()
			runtime:dispose()
			player:Destroy()
			bridge.close()
			return details
		end
		expect(findings(nil)):toEqual({ '"Close" repeats the Close in the header' })
		expect(findings(false)):toEqual({})
		expect(findings(nil, "Close Shop")):toEqual({ '"Close Shop" repeats the Close in the header' })
	end)

	it("reserves the columns around a dynamic stick's resting art, not its whole touch frame", function()
		local roots: { Roblox.Instance } = {}
		local viewport = { X = 390, Y = 844 }
		local engine, bridge = engineLib.new({
			layout = {
				roots = function()
					return roots
				end,
				viewport = function()
					return viewport
				end,
			},
		})
		local T = engine.types
		local player: PlayerGui = engine.new("PlayerGui")
		player.Parent = engine.new("DataModel")
		table.insert(roots, Roblox.assertInstance(player))
		local input: UserInputService = engine.new("UserInputService")
		local gui: GuiService = engine.new("GuiService")
		input.Parent, gui.Parent = player.Parent, player.Parent
		engine.environment.fakeOn(gui, "GetInsetArea", function()
			return T.Rect.new(0, 0, viewport.X, viewport.Y)
		end)
		engine.environment.poke(Roblox.assertInstance(input), "TouchEnabled", true)
		engine.environment.poke(Roblox.assertInstance(input), "MouseEnabled", false)
		local runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(
			runtime,
			{ types = T, motionLevel = "none", services = { UserInputService = input, GuiService = gui } }
		)
		local native = engine.new("ScreenGui")
		native.Name, native.IgnoreGuiInset, native.Parent = "TouchGui", true, player

		local thumb: Frame = engine.new("Frame")
		thumb.Name, thumb.Size, thumb.Position, thumb.Parent =
			"DynamicThumbstickFrame", T.UDim2.new(1, 100, 0.5, 0), T.UDim2.new(0, -100, 0.5, 0), native
		local modifier: ImageButton = engine.new("ImageButton")
		modifier.Name, modifier.Size, modifier.Parent = "DynamicThumbstickUIModifier", T.UDim2.fromScale(1, 1), thumb
		local art: Frame = engine.new("Frame")
		art.Name, art.Size, art.Position, art.Parent =
			"ThumbstickStart", T.UDim2.fromOffset(74, 74), T.UDim2.new(0, 400, 1, -300), thumb
		local finger = engine.new("InputObject")
		engine.environment.fire(Roblox.assertInstance(input), "TouchStarted", finger, false)
		local app = Facet.app({
			runtime = runtime,
			types = T,
			parent = player,
			motionLevel = "none",
			services = { UserInputService = input, GuiService = gui },
		})
		app.mount(function()
			return UI.Composition "HUD" {
				padding = 8,
				topbar = false,
				UI.Region { zone = "bottomLeft", rank = 1, UI.Text "Left" { text = "AMMO" } },
				UI.Region { zone = "bottomRight", rank = 1, UI.Text "Right" { text = "SCORE" } },
			}
		end)
		local function settle()
			for _ = 1, 8 do
				assert(bridge.layout).step()
				engine.environment.step(1 / 60)
				engine.heartbeat:Fire(1 / 60)
			end
		end
		settle()
		local left = Nodes.as(player:FindFirstChild("Left", true), "TextLabel")
		local right = Nodes.as(player:FindFirstChild("Right", true), "TextLabel")
		local dragged = right.AbsolutePosition.Y
		art.Position = T.UDim2.new(0, 300, 1, -300)
		settle()
		expect(right.AbsolutePosition.Y):toBe(dragged)
		art.Position = T.UDim2.new(0, 164, 1, -240)
		engine.environment.fire(Roblox.assertInstance(input), "TouchEnded", finger, false)
		settle()
		expect(left.AbsolutePosition.Y + left.AbsoluteSize.Y <= art.AbsolutePosition.Y):toBe(true)
		expect(right.AbsolutePosition.Y + right.AbsoluteSize.Y > art.AbsolutePosition.Y + art.AbsoluteSize.Y):toBe(true)
		local resting = right.AbsolutePosition.Y
		local second = engine.new("InputObject")
		engine.environment.fire(Roblox.assertInstance(input), "TouchStarted", second, false)
		art.Position = T.UDim2.new(0, 300, 1, -300)
		settle()
		expect(right.AbsolutePosition.Y):toBe(resting)
		art.Position = T.UDim2.new(0, 164, 1, -240)
		engine.environment.fire(Roblox.assertInstance(input), "TouchEnded", second, false)
		settle()
		expect(right.AbsolutePosition.Y):toBe(resting)
		app.dispose()
		runtime:dispose()
		player:Destroy()
		bridge.close()
	end)

	describe("Composition", function()
		require("./native_composition_region_names")(verifyHarness)
		require("./native_composition_top_bar")(verifyHarness)
		require("./native_composition_center_lane")(verifyHarness)
		require("./native_composition_drop_zones")(verifyHarness)
		require("./native_composition_center_clearance")(verifyHarness)
		require("./native_composition_region_bounds")(verifyHarness)
		require("./native_composition_caption_overhang")(verifyHarness)
	end)
end
