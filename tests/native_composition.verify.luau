--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local Roblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_composition_fixtures").Compose

	verifyHarness:case("diagonal HUD regions compact before they collide in short landscape", function(t)
		local resolver = require("../src/ui/composition_resolve")
		local regions: { resolver.Declared } = {
			{ zone = "topLeft", rank = 3, mayDrop = true, sizes = { { x = 400, y = 160 }, { x = 160, y = 48 } } },
			{ zone = "bottomRight", rank = 1, mayDrop = false, sizes = { { x = 400, y = 160 } } },
		}
		local forms, _, _, overflow = resolver.resolve(740, 280, 8, regions)
		t:expect(forms[1]):toBe(2)
		t:expect(forms[2]):toBe(1)
		t:expect(#overflow):toBe(0)
		forms = resolver.resolve(1200, 800, 8, regions)
		t:expect(forms[1]):toBe(1)
		regions[1].sizes = { { x = 400, y = 160 } }
		forms = resolver.resolve(740, 280, 8, regions)
		t:expect(forms[1]):toBe(0)
	end)

	verifyHarness:case("an empty corner region does not hold its corner to a third of a portrait screen", function(t)
		local resolver = require("../src/ui/composition_resolve")
		local regions: { resolver.Declared } = {
			{ zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 0, y = 0 }, { x = 0, y = 0 } } },
			{ zone = "topLeft", rank = 2, mayDrop = false, sizes = { { x = 52, y = 52 } } },
			{ zone = "topRight", rank = 2, mayDrop = true, sizes = { { x = 96, y = 96 }, { x = 54, y = 54 } } },
			{ zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 166, y = 66 } } },
			{
				zone = "top",
				rank = 2,
				mayDrop = false,
				sizes = { { x = 900, y = 44 }, { x = 333, y = 44 }, { x = 230, y = 73 } },
			},
		}
		local forms, _, shift, overflow = resolver.resolve(369, 687, 8, regions)
		t:expect(#overflow):toBe(0)
		t:expect(forms[4]):toBe(1)
		t:expect(forms[5]):toBe(2)
		t:expect(shift.top):toBe(134)
		regions[1].sizes = { { x = 90, y = 74 }, { x = 68, y = 54 } }
		_, _, _, overflow = resolver.resolve(369, 687, 8, regions)
		t:expect(#overflow > 0):toBe(true)
	end)

	verifyHarness:case("an empty corner region does not give the top center a lane it cannot use", function(t)
		local resolver = require("../src/ui/composition_resolve")
		local left: resolver.Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 170, y = 40 } } }
		local empty: resolver.Declared =
			{ zone = "topLeft", rank = 3, mayDrop = true, sizes = { { x = 0, y = 0 }, { x = 0, y = 0 } } }
		local right: resolver.Declared =
			{ zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 170, y = 40 } } }
		local top: resolver.Declared =
			{ zone = "top", rank = 2, mayDrop = false, sizes = { { x = 150, y = 40 }, { x = 60, y = 40 } } }
		local regions: { resolver.Declared } = { left, empty, right, top }
		local forms, _, _, overflow = resolver.resolve(500, 400, 8, regions)
		local alone, _, _, aloneOverflow = resolver.resolve(500, 400, 8, { left, right, top })
		t:expect(forms[4]):toBe(2)
		t:expect(forms[4]):toBe(alone[3])
		t:expect(#overflow):toBe(#aloneOverflow)
	end)

	verifyHarness:case("the top center leans away from a lone corner whose last form is wider than a lane", function(t)
		local resolver = require("../src/ui/composition_resolve")
		local tip: resolver.Declared = { zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 145, y = 30 } } }
		local map: resolver.Declared =
			{ zone = "topRight", rank = 2, mayDrop = true, sizes = { { x = 96, y = 96 }, { x = 60, y = 60 } } }
		local button: resolver.Declared = { zone = "top", rank = 3, mayDrop = false, sizes = { { x = 87, y = 44 } } }
		local forms, _, shift, overflow, _, colliding = resolver.resolve(369, 686, 8, { tip, map, button })
		t:expect(#overflow):toBe(0)
		t:expect(#colliding):toBe(0)
		t:expect(forms[1]):toBe(1)
		t:expect(forms[2]):toBe(1)
		t:expect(forms[3]):toBe(1)
		t:expect((369 + 87) / 2 + shift.leanTop + 8 <= 369 - 145):toBe(true)
		local _, _, alone = resolver.resolve(369, 686, 8, { tip, map })
		t:expect(alone.leanTop):toBe(0)
		local wide: resolver.Declared =
			{ zone = "topRight", rank = 2, mayDrop = true, sizes = { { x = 145, y = 30 }, { x = 100, y = 30 } } }
		local narrowed = resolver.resolve(369, 686, 8, { wide, button })
		t:expect(narrowed[1]):toBe(2)
		local slim: resolver.Declared =
			{ zone = "topRight", rank = 1, mayDrop = false, sizes = { { x = 126, y = 90 } } }
		local slimForms, _, slimShift, slimOverflow, _, slimColliding =
			resolver.resolve(369, 686, 8, { slim, map, button })
		t:expect(#slimOverflow):toBe(0)
		t:expect(#slimColliding):toBe(0)
		t:expect(slimShift.leanTop):toBe(0)
		t:expect(slimForms[1]):toBe(1)
		t:expect(slimForms[3]):toBe(1)
	end)

	verifyHarness:case("collection row values wrap within narrow rows and release room after edits", function(t)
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
		t:defer(function()
			bridge.close()
		end)
		local runtime = Facet.Roblox.createRuntime(engine)
		t:defer(function()
			runtime:dispose()
		end)
		local Host = Facet.host(runtime)
		local UI = Facet.controls(runtime, { types = engine.types })
		local player: PlayerGui = engine.new("PlayerGui")
		table.insert(roots, Roblox.assertInstance(player))
		local value = "123456789012345678901234567890123456789012345678901234567890"
		local row: TextButton? = nil
		runtime.mount(function()
			return Host.ScreenGui {
				UI.VStack {
					width = "fill",
					padding = "m",
					UI.Button "Record" {
						row = { title = "Record", description = "Details", value = value },
						onActivate = function() end,
						ref = function(node)
							row = node
						end,
					},
				},
			}
		end, player)
		for _, width in { 390, 240, 844 } do
			viewport.X = width
			for _, text in { "123456789012345678901234567890123456789012345678901234567890", "42" } do
				local button = assert(row)
				local trailing = assert(button:FindFirstChild("Value", true))
				assert(trailing:IsA("TextLabel"))
				trailing.Text = text
				for _ = 1, 8 do
					assert(bridge.layout).step()
				end
				local title = assert(button:FindFirstChild("Title", true))
				assert(title:IsA("TextLabel"))
				t:expect(trailing.Text):toBe(text)
				t:expect(
					trailing.AbsolutePosition.X + trailing.AbsoluteSize.X
						<= button.AbsolutePosition.X + button.AbsoluteSize.X
				):toBe(true)
				t:expect(title.AbsoluteSize.X > 0):toBe(true)
				t:expect(title.AbsolutePosition.X + title.AbsoluteSize.X <= trailing.AbsolutePosition.X):toBe(true)
				t:expect(trailing.AbsoluteSize.Y <= button.AbsoluteSize.Y):toBe(true)
			end
		end
	end)

	for _, kind in { "Composition", "Screen" } do
		it(`keeps {kind} actions above native touch controls through rotation and visibility changes`, function()
			local roots: { Roblox.Instance } = {}
			local viewport = { X = 844, Y = 390 }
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
			local Host = Facet.host(runtime)
			local UI = Facet.controls(
				runtime,
				{ types = T, motionLevel = "none", services = { UserInputService = input, GuiService = gui } }
			)
			local jumps, activations, contacts = 0, 0, 0
			local contact = input.TouchStarted:Connect(function()
				contacts += 1
			end)
			local native = engine.new("ScreenGui")
			native.Name, native.IgnoreGuiInset, native.DisplayOrder, native.Parent = "TouchGui", true, 10, player
			local jump: TextButton = engine.new("TextButton")
			jump.Name, jump.Size, jump.Position, jump.Parent =
				"JumpButton", T.UDim2.fromOffset(70, 70), T.UDim2.new(1, -95, 1, -90), native
			local jumped = jump.Activated:Connect(function()
				jumps += 1
			end)
			local thumb: Frame = engine.new("Frame")
			thumb.Name, thumb.Size, thumb.Position, thumb.Parent =
				"DynamicThumbstickFrame", T.UDim2.fromScale(0.5, 0.4), T.UDim2.fromScale(0, 0.6), native
			local app = Facet.app({
				runtime = runtime,
				types = T,
				parent = player,
				motionLevel = "none",
				services = { UserInputService = input, GuiService = gui },
			})
			app.mount(function()
				local button = UI.Button "Continue" {
					label = "Continue",
					Size = T.UDim2.fromOffset(120, 48),
					onActivate = function()
						activations += 1
					end,
				}
				if kind == "Composition" then
					return UI.Composition "HUD" {
						padding = 8,
						topbar = false,
						UI.Region { zone = "bottomRight", rank = 1, button },
					}
				end
				return UI.Screen { padding = 8, UI.Spacer {}, button }
			end)
			local backend = Roblox.inputHost.simulated(bridge.environment, {
				playerGui = Roblox.assertInstance(player),
				inputService = Roblox.assertInstance(input),
				layout = assert(bridge.layout),
				inset = function()
					return { X = 0, Y = 0 }
				end,
				library = Roblox.reflectionSnapshot.library(Lute.fixture.load()),
				activationWindowSeconds = 0.5,
				read = assert(bridge.ui).styled,
			})
			local function settle()
				for _ = 1, 8 do
					assert(bridge.layout).step()
					engine.environment.step(1 / 60)
					engine.heartbeat:Fire(1 / 60)
				end
			end
			local function tap(button: GuiObject)
				local point = button.AbsolutePosition + button.AbsoluteSize / 2
				backend.pointer({ x = point.X, y = point.Y, button = "left", down = true })
				backend.pointer({ x = point.X, y = point.Y, button = "left", down = false })
			end
			for _, size in { { X = 844, Y = 390 }, { X = 1024, Y = 768 }, { X = 390, Y = 844 } } do
				viewport.X, viewport.Y = size.X, size.Y
				settle()
				local button = Nodes.as(player:FindFirstChild("Continue", true), "TextButton")
				expect(button.AbsoluteSize.Y >= 48):toBe(true)
				expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= jump.AbsolutePosition.Y):toBe(true)
				if kind == "Screen" then
					expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= thumb.AbsolutePosition.Y):toBe(true)
				else
					expect(button.AbsolutePosition.Y > thumb.AbsolutePosition.Y):toBe(true)
				end
				tap(button)
			end
			expect(activations):toBe(3)
			expect(jumps):toBe(0)
			expect(contacts):toBe(3)
			tap(jump)
			expect(jumps):toBe(1)
			thumb.Visible = false
			settle()
			local button = Nodes.as(player:FindFirstChild("Continue", true), "TextButton")
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= jump.AbsolutePosition.Y):toBe(true)
			local gameplayHold = require("../src/ui/gameplay_hold")
			local resting = button.AbsolutePosition.Y
			local release = Nodes.invoke(
				gameplayHold.hold,
				{ Compose = Compose, types = T, config = { guiService = gui, services = {} } },
				gui,
				true
			)
			jump.Visible = false
			settle()
			expect(gui.TouchControlsEnabled):toBe(false)
			expect(button.AbsolutePosition.Y):toBe(resting)
			jump.Parent = nil
			jump.Parent = native
			settle()
			expect(button.AbsolutePosition.Y):toBe(resting)
			viewport.X, viewport.Y = 844, 390
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= jump.AbsolutePosition.Y):toBe(true)
			viewport.X, viewport.Y = 390, 844
			settle()
			expect(button.AbsolutePosition.Y):toBe(resting)
			release()
			jump.Visible = true
			settle()
			expect(gui.TouchControlsEnabled):toBe(true)
			expect(button.AbsolutePosition.Y):toBe(resting)
			gui.TouchControlsEnabled = false
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y > jump.AbsolutePosition.Y):toBe(true)
			gui.TouchControlsEnabled = true
			native.Enabled = false
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y > jump.AbsolutePosition.Y):toBe(true)
			native.Enabled = true
			jump.Parent = nil
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y > viewport.Y - 90):toBe(true)
			jump.Parent = native
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= jump.AbsolutePosition.Y):toBe(true)
			thumb.Visible = true
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= thumb.AbsolutePosition.Y):toBe(kind == "Screen")
			local art: ImageLabel = engine.new("ImageLabel")
			art.Name, art.Image = "ThumbstickStart", "rbxassetid://1"
			art.Size, art.Position = T.UDim2.fromOffset(60, 60), T.UDim2.new(0, 30, 1, -80)
			art.Parent = thumb
			settle()
			expect(button.AbsolutePosition.Y > thumb.AbsolutePosition.Y):toBe(true)
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= jump.AbsolutePosition.Y):toBe(true)
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= art.AbsolutePosition.Y):toBe(true)
			local held = button.AbsolutePosition.Y
			local tip: ImageLabel = engine.new("ImageLabel")
			tip.Name, tip.Image = "ThumbstickEnd", "rbxassetid://1"
			tip.Size, tip.Position = T.UDim2.fromOffset(30, 30), T.UDim2.new(0, 45, 1, -65)
			tip.Parent = thumb
			settle()
			held = button.AbsolutePosition.Y
			tip.Position = T.UDim2.new(0, 45, 0, 0)
			art.Position = T.UDim2.new(0, 30, 0, 10)
			settle()
			expect(button.AbsolutePosition.Y):toBe(held)
			tip.Parent = nil
			art.Parent = nil
			thumb.Visible = false
			settle()
			engine.environment.poke(Roblox.assertInstance(input), "TouchEnabled", false)
			settle()
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y > jump.AbsolutePosition.Y):toBe(true)
			backend.close()
			contact:Disconnect()
			jumped:Disconnect()
			app.dispose()
			runtime:dispose()
			jump:Destroy()
			player:Destroy()
			bridge.close()
		end)
	end

	it("reports a HUD button that spells out a standard command, from a live Composition", function()
		local roots: { Roblox.Instance } = {}
		local viewport = { X = 844, Y = 390 }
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
			return UI.Composition "HUD" {
				topbar = false,
				UI.Region "Commands" {
					zone = "topRight",
					rank = 1,
					UI.HStack {
						gap = "s",
						UI.Button "Shop" { label = "Shop", onActivate = noop },
						UI.Button "Gear" { label = "Settings", icon = "settings", onActivate = noop },
						UI.Button "Race" { label = "Race", onActivate = noop },
					},
				},
			}
		end)
		for _ = 1, 8 do
			assert(bridge.layout).step()
			engine.environment.step(1 / 60)
			engine.heartbeat:Fire(1 / 60)
		end
		local snapshot = Facet.review.collect({ root = player })
		snapshot.width, snapshot.height = viewport.X, viewport.Y
		local details: { string } = {}
		for _, finding in require("../src/ui/review_rules").analyze(snapshot).findings do
			if finding.rule == "worded-command" then
				table.insert(details, finding.detail)
			end
		end
		table.sort(details)
		expect(details):toEqual({ '"Settings" already has its icon; drop the label', '"Shop" can be icon = "bag"' })
		app.dispose()
		runtime:dispose()
		player:Destroy()
		bridge.close()
	end)

	require("./native_composition_close_button")(verifyHarness)
end
