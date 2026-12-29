--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local LayoutProps = require("../src/ui/layout_props")
local Roblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose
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
				local button = player:FindFirstChild("Continue", true) :: TextButton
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
			local button = player:FindFirstChild("Continue", true) :: TextButton
			expect(button.AbsolutePosition.Y + button.AbsoluteSize.Y <= jump.AbsolutePosition.Y):toBe(true)
			local gameplayHold = require("../src/ui/gameplay_hold")
			local resting = button.AbsolutePosition.Y
			local release = gameplayHold.hold(
				{ Compose = Compose, types = T, config = { guiService = gui, services = {} } } :: never,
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
		local left = player:FindFirstChild("Left", true) :: TextLabel
		local right = player:FindFirstChild("Right", true) :: TextLabel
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

	local function compositionEnv(): { [string]: unknown }
		return (getfenv(require("../src/ui/composition"))) :: { [string]: unknown }
	end

	local function make(options: Nodes.Fields?)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = (engine.new("GuiService")) :: GuiService
		local T = engine.types
		engine.environment.fakeOn(gui, "GetGuiInset", function()
			return T.Vector2.new(0, 58), T.Vector2.zero
		end)
		engine.environment.fakeOn(gui, "GetInsetArea", function()
			return T.Rect.new(0, 0, 1280, 720)
		end)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
		local config: ControlOptions = { types = T, guiService = gui, services = { GuiService = gui } }
		local given: Nodes.Fields = options or {}
		for key, value in given do
			if key == "tenFootInterface" then
				engine.environment.fakeOn(gui, "IsTenFootInterface", function()
					return value == true
				end)
			elseif key == "studio" then
				config.services = {
					GuiService = gui,
					RunService = Nodes.service({
						Heartbeat = engine.heartbeat,
						IsStudio = function(): boolean
							return value == true
						end,
					}, "RunService"),
				}
			else
				Nodes.merge(config, { [key] = value })
			end
		end
		return engine, runtime, Facet.controls(runtime, config), gui
	end

	local function sized(engine: engineLib.Engine, node: Instance?, width: number, height: number)
		engine.environment.poke(assert(node), "AbsoluteSize", engine.types.Vector2.new(width, height))
	end

	local function parentOf(node: Instance): Instance
		return assert(node.Parent)
	end

	local function slotOf(node: Instance): GuiObject
		local parent = parentOf(node)
		assert(parent:IsA("GuiObject"))
		return parent
	end

	local function form(Host: RobloxHost, name: string)
		return Host.Frame { Name = name }
	end

	local NAMES = { "Rounds", "Tasks", "Health", "Clock", "Strip", "Rail", "Readout", "Actions" }

	type Form = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
	type Topbar = boolean | typeof(require("@repo/tools/typecheck/aliases").BooleanCell)

	local function hud(UI: FacetControls, Host: RobloxHost, forms: { [string]: Form }, topbar: Topbar?)
		local function region(name: string, spec: Facet.RegionProps)
			Nodes.merge(spec, { form = forms[name], Name = name })
			return UI.Region(spec)
		end
		return UI.Composition "Hud" {
			gap = 8,
			padding = 0,
			topbar = topbar,
			region("Rounds", { zone = "topLeft", rank = 1, form(Host, "RoundsFull") }),
			region("Tasks", {
				zone = "left",
				rank = 7,
				mayDrop = true,
				form(Host, "TasksFull"),
				form(Host, "TasksChip"),
			}),
			region("Health", { zone = "bottomLeft", rank = 5, form(Host, "HealthFull"), form(Host, "HealthChip") }),
			region("Clock", { zone = "top", rank = 2, form(Host, "ClockFull"), form(Host, "ClockChip") }),
			region("Strip", { zone = "topbar", rank = 6, form(Host, "Objective") }),
			region("Rail", { zone = "topRight", rank = 4, form(Host, "RailFull"), form(Host, "RailChip") }),
			region("Readout", { zone = "topRight", rank = 9, mayDrop = true, form(Host, "ReadoutText") }),
			region("Actions", { zone = "bottomRight", rank = 3, form(Host, "ActionsFull") }),
		}
	end

	local SIZES: { [string]: { number } } = {
		RoundsFull = { 120, 44 },
		TasksFull = { 240, 130 },
		TasksChip = { 90, 44 },
		HealthFull = { 150, 40 },
		HealthChip = { 60, 44 },
		ClockFull = { 170, 60 },
		ClockChip = { 80, 44 },
		Objective = { 130, 32 },
		RailFull = { 130, 132 },
		RailChip = { 80, 44 },
		ReadoutText = { 110, 16 },
		ActionsFull = { 44, 148 },
	}

	type Forms = { cells: { [string]: Form }, peek: () -> { [string]: number } }

	local function mount(
		options: Nodes.Fields?,
		topbar: Topbar?
	): (GuiObject, engineLib.Engine, Forms, GuiService, () -> ())
		local engine, runtime, UI, gui = make(options)
		local cells: { [string]: Form } = {}
		for _, name in NAMES do
			cells[name] = Compose.cell(1)
		end
		local forms = {
			cells = cells,
			peek = function(): { [string]: number }
				local chosen: { [string]: number } = {}
				for name, cell in cells do
					chosen[name] = cell:peek()
				end
				return chosen
			end,
		}
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local _, root = Nodes.mount(runtime, function()
			return hud(UI, Facet.host(runtime), cells, topbar)
		end, layer, "Frame")
		for name, size in SIZES do
			sized(engine, Nodes.as(root:FindFirstChild(name, true), "Frame"), size[1], size[2])
		end
		for _, node in root:GetDescendants() do
			if node.Name == "Reveal" then
				sized(engine, Nodes.as(node, "Frame"), 28, 20)
			end
		end
		return root, engine, forms, gui, function()
			runtime:dispose()
		end
	end

	type RowOptions = {
		captions: boolean,
		padding: Facet.Padding?,
		mayDrop: boolean?,
		reveal: boolean?,
		form: typeof(require("@repo/tools/typecheck/aliases").NumberCell)?,
		shown: typeof(require("@repo/tools/typecheck/aliases").BooleanCell)?,
		studio: boolean?,
	}

	local function actionRow(options: RowOptions)
		local engine, runtime, UI = make(if options.studio then { studio = true } else nil)
		local layer = engine.new("ScreenGui")
		layer.Parent = engine.new("Folder")
		local root: Frame
		runtime.mount(function()
			local function circle(name: string)
				return UI.Button(name)({
					name = name,
					icon = "view.grid",
					shape = "circle",
					caption = if options.captions then name else nil,
					controlSize = "regular",
				})
			end
			root = UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Actions" {
					zone = "bottomLeft",
					rank = 2,
					mayDrop = options.mayDrop,
					reveal = options.reveal,
					form = options.form,
					Visible = options.shown,
					UI.HStack "Circles" {
						gap = 12,
						padding = options.padding,
						circle("Shop"),
						circle("Garage"),
						circle("Pass"),
					},
				},
				UI.Region "Go" { zone = "bottomRight", rank = 1, UI.Button "Race" { label = "Race" } },
			}
			return root
		end, layer)
		local V2 = engine.types.Vector2
		local tall = if options.padding then 64 else 44
		local row = Nodes.as(root:FindFirstChild("Circles", true), "Frame")
		engine.environment.poke(row, "AbsolutePosition", V2.new(0, 700 - tall))
		sized(engine, row, 156, tall)
		sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 80, 44)
		for index, name in { "Shop", "Garage", "Pass" } do
			local caption =
				Nodes.maybe((root:FindFirstChild(name, true) :: TextButton):FindFirstChild("Caption"), "TextLabel")
			if caption then
				engine.environment.poke(caption, "AbsolutePosition", V2.new(56 * index - 54, 748 - tall))
				sized(engine, caption, 40, 14)
			end
		end
		sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
		return root, engine, function()
			runtime:dispose()
		end
	end

	describe("Composition", function()
		it("names the regions that would not fit a phone on a larger screen", {
			id = "native_composition::Composition::names the regions that would not fit a phone on a larger screen",
			run = function()
				local root, engine, stop = actionRow({ captions = false })
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
				expect(root:GetAttribute("FacetUnfit")):toBeNil()
				sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 330, 44)
				sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 200, 44)
				local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
				assert(details and details:IsA("StringValue"))
				local unfit = details.Value
				expect(root:GetAttribute("FacetUnfit")):toBe(true)
				expect(string.find(unfit, "358 by 812: Actions, Go", 1, true) ~= nil):toBe(true)
				expect((string.find(unfit, "812 by 358", 1, true))):toBeNil()
				sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 156, 44)
				sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 80, 44)
				expect(root:GetAttribute("FacetUnfit")):toBeNil()
				expect(details.Value):toBe("")
				local region = assert(root:FindFirstChild("Actions", true))
				region.Name = string.rep("LongRegionName", 8)
				sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 330, 44)
				expect(#details.Value > 50):toBe(true)
				expect(string.find(details.Value, region.Name, 1, true) ~= nil):toBe(true)
				expect(root:GetAttribute("FacetUnfit")):toBe(true)
				for _, value in root:GetAttributes() do
					if type(value) == "string" then
						expect(#value <= 50):toBe(true)
					end
				end
				stop()
			end,
		})

		it("names a region whose fullest form is wider than a phone", {
			id = "native_composition::Composition::names a region whose fullest form is wider than a phone",
			run = function()
				local root, engine, stop = actionRow({ captions = false, mayDrop = true })
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
				expect(root:GetAttribute("FacetUnfit")):toBeNil()
				sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 400, 44)
				local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
				assert(details and details:IsA("StringValue"))
				expect(root:GetAttribute("FacetUnfit")):toBe(true)
				expect(string.find(details.Value, "358 by 812: Actions", 1, true) ~= nil):toBe(true)
				expect(string.find(details.Value, " now: ", 1, true)):toBeNil()
				stop()
			end,
		})

		it("leaves a region out of layout and fit warnings while its author hides it", {
			id = "native_composition::Composition::leaves a region out of layout and fit warnings while its author hides it",
			run = function()
				local shown = Compose.cell(true)
				local root, engine, stop = actionRow({ captions = false, shown = shown })
				local region = assert(root:FindFirstChild("Actions", true))
				assert(region:IsA("Frame"))
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
				sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 400, 44)
				local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
				assert(details and details:IsA("StringValue"))
				expect(root:GetAttribute("FacetUnfit")):toBe(true)
				expect(string.find(details.Value, "Actions", 1, true) ~= nil):toBe(true)
				shown:set(false)
				expect(region.Visible):toBe(false)
				expect(root:GetAttribute("FacetUnfit")):toBeNil()
				expect(details.Value):toBe("")
				shown:set(true)
				expect(region.Visible):toBe(true)
				expect(root:GetAttribute("FacetUnfit")):toBe(true)
				stop()
			end,
		})

		it("hides a region that gives way even while its author shows it", {
			id = "native_composition::Composition::hides a region that gives way even while its author shows it",
			run = function()
				local form = Compose.cell(1)
				local root, engine, stop = actionRow({
					captions = false,
					mayDrop = true,
					reveal = false,
					form = form,
					shown = Compose.cell(true),
				})
				local region = assert(root:FindFirstChild("Actions", true))
				assert(region:IsA("Frame"))
				expect(region.Visible):toBe(true)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 240, 700)
				expect(form:peek()):toBe(0)
				expect(region.Visible):toBe(false)
				stop()
			end,
		})

		it("names the regions that do not fit the size it has now", {
			id = "native_composition::Composition::names the regions that do not fit the size it has now",
			run = function()
				local root, engine, stop = actionRow({ captions = false })
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
				expect(root:GetAttribute("FacetUnfit")):toBeNil()
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 100, 700)
				local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
				assert(details and details:IsA("StringValue"))
				expect(root:GetAttribute("FacetUnfit")):toBe(true)
				expect(string.find(details.Value, "100 by 700 now: ", 1, true) ~= nil):toBe(true)
				expect(string.find(details.Value, "Actions", 1, true) ~= nil):toBe(true)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
				expect(root:GetAttribute("FacetUnfit")):toBeNil()
				expect(details.Value):toBe("")
				stop()
			end,
		})

		it("says which region hides with no mark, how large it is and what it is short of", {
			id = "native_composition::Composition::says which region hides with no mark, how large it is and what it is short of",
			run = function()
				local function hiddenAt(options: RowOptions, width: number, tall: number?): string
					local root, engine, stop = actionRow(options)
					local zones = Nodes.as(root:FindFirstChild("Zones"), "Frame")
					sized(engine, zones, 240, 600)
					if tall then
						sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 156, tall)
					end
					sized(engine, zones, width, 600)
					local value = Nodes.as(root:FindFirstChild("FacetHiddenDetails"), "StringValue").Value
					expect(root:GetAttribute("FacetUnfit")):toBeNil()
					stop()
					return value
				end
				local silent: RowOptions = { captions = false, mayDrop = true, reveal = false, studio = true }
				expect(hiddenAt(silent, 240)):toBe("240 by 600 now: Actions (156 by 44: is 4 px too close to Go)")
				expect(hiddenAt(silent, 244)):toBe("")
				expect(hiddenAt(silent, 240, 2)):toBe("")
				expect(hiddenAt(silent, 240, 4)):toBe("240 by 600 now: Actions (156 by 4: is 4 px too close to Go)")
				expect(hiddenAt({ captions = false, mayDrop = true, studio = true }, 240)):toBe("")
				expect(hiddenAt({ captions = false, mayDrop = true, reveal = false }, 240)):toBe("")
			end,
		})

		it("finds an overlap on a small phone held sideways from a larger screen in Studio", {
			id = "native_composition::Composition::finds an overlap on a small phone held sideways from a larger screen in Studio",
			run = function()
				local function unfit(studio: boolean): string
					local root, engine, stop = actionRow({ captions = false, studio = studio })
					sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 1080)
					sized(engine, Nodes.as(root:FindFirstChild("Circles", true), "Frame"), 156, 300)
					local value = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue").Value
					stop()
					return value
				end
				expect(string.find(unfit(true), "448 by 298: Actions (Actions goes", 1, true) ~= nil):toBe(true)
				expect((string.find(unfit(false), "448 by 298", 1, true))):toBeNil()
			end,
		})

		it("warns for a real overlap and not when only the gap is short", {
			id = "native_composition::Composition::warns for a real overlap and not when only the gap is short",
			run = function()
				local env = compositionEnv()
				local warnings: { string } = {}
				env.warn = function(message: string)
					table.insert(warnings, message)
				end
				local ok, err = pcall(function()
					local root, engine, stop = actionRow({ captions = false, reveal = false })
					local zones = Nodes.as(root:FindFirstChild("Zones"), "Frame")
					local details = Nodes.as(root:FindFirstChild("FacetUnfitDetails"), "StringValue")
					sized(engine, zones, 240, 600)
					engine.heartbeat:Fire(2.5)
					expect(#warnings):toBe(0)
					expect(root:GetAttribute("FacetUnfit")):toBe(true)
					expect(root:GetAttribute("FacetUnfitGapOnly")):toBe(true)
					expect(details.Value):toBe("240 by 600 now: Actions, Go (Actions is 4 px too close to Go)")
					sized(engine, zones, 200, 600)
					engine.heartbeat:Fire(2.5)
					expect(#warnings):toBe(1)
					expect(string.find(warnings[1], "it overlaps Actions by 36 px", 1, true) ~= nil):toBe(true)
					expect(root:GetAttribute("FacetUnfitGapOnly")):toBeNil()
					stop()
				end)
				env.warn = nil
				if not ok then
					error(err, 0)
				end
			end,
		})

		it("keeps every zone inside the TV safe area when it is the screen root", {
			id = "native_composition::Composition::keeps every zone inside the TV safe area when it is the screen root",
			run = function()
				local root, engine, _, _, stop = mount({ environment = { viewingDistance = "ten-foot" } })
				local T = engine.types
				local inset = assert(root:FindFirstChildWhichIsA("UIPadding"))
				expect(math.abs(inset.PaddingLeft.Scale - 90 / 1920) < 1e-6):toBe(true)
				expect(math.abs(inset.PaddingRight.Scale - 90 / 1920) < 1e-6):toBe(true)
				expect(math.abs(inset.PaddingBottom.Scale - 60 / 1080) < 1e-6):toBe(true)
				expect(math.abs(inset.PaddingTop.Scale - 60 / 1080) < 1e-6):toBe(true)
				local holder = engine.new("Frame")
				holder.Parent = root.Parent
				root.Parent = holder
				expect(inset.PaddingLeft):toBe(T.UDim.new(0, inset.PaddingLeft.Offset))
				local bare = inset.PaddingLeft.Offset
				local layer = assert(root:FindFirstAncestorWhichIsA("ScreenGui"))
				local nodes: { Instance } = { layer, holder, root }
				for _, node in nodes do
					engine.environment.poke(node, "AbsolutePosition", T.Vector2.new(0, -58))
					sized(engine, node, 1920, 1080)
				end
				expect(inset.PaddingLeft.Scale):toBe(0)
				expect(inset.PaddingLeft.Offset):toBe(bare + 90)
				expect(inset.PaddingTop.Offset >= 60):toBe(true)
				stop()
				local near, _, _, _, stopNear = mount()
				expect(assert(near:FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Scale):toBe(0)
				stopNear()
			end,
		})
		it("rides the free strip of the top bar in a TopbarSafeInsets ScreenGui, or leads the top zone", {
			id = "native_composition::Composition::rides the free strip of the top bar in a TopbarSafeInsets ScreenGui, or leads the top zone",
			run = function()
				local ride = Compose.cell(true)
				local root, engine, forms, gui, stop = mount(nil, ride)
				local T = engine.types
				local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
				expect(assert(region.Parent).Name):toBe("Landed")
				expect(assert(assert(region.Parent).Parent).Name):toBe("Top")
				expect(Nodes.as(region.Parent, "Frame").LayoutOrder):toBe(0)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
				expect(assert(region.Parent).Name):toBe("Middle")
				local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
				expect(strip.Name):toBe("CompositionTopbar")
				expect(strip.ScreenInsets):toBe(T.Enum.ScreenInsets.TopbarSafeInsets)
				expect(root:GetAttribute("FacetGameplayGuard")):toBe(false)
				expect(strip:GetAttribute("FacetGameplayGuard")):toBe(false)
				expect(strip.Parent):toBe(assert(root:FindFirstAncestorWhichIsA("ScreenGui")).Parent)
				expect(Nodes.as(strip:FindFirstChild("Topbar"), "Frame").Size):toBe(T.UDim2.fromScale(1, 1))
				local row =
					assert(Nodes.as(strip:FindFirstChild("Topbar"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				expect(row.PaddingTop):toBe(T.UDim.new(0, 12))
				expect(row.PaddingBottom):toBe(T.UDim.new(0, 2))
				expect(row.PaddingLeft):toBe(T.UDim.new(0, 8))
				expect(row.PaddingRight):toBe(T.UDim.new(0, 8))
				sized(engine, strip, 680, 58)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 330)
				expect(forms.peek().Strip):toBe(1)
				sized(engine, strip, 0, 0)
				expect(assert(region.Parent).Name):toBe("Middle")
				expect(forms.peek().Strip):toBe(1)
				sized(engine, strip, 680, 58)
				local host = assert(root:FindFirstAncestorWhichIsA("ScreenGui"))
				local theme, other = engine.new("StyleSheet"), engine.new("StyleSheet")
				local link = engine.new("StyleLink")
				link.StyleSheet = theme
				link.Parent = host
				local copied = assert(strip:FindFirstChildWhichIsA("StyleLink"))
				expect(copied.StyleSheet):toBe(theme)
				link.StyleSheet = other
				expect(copied.StyleSheet):toBe(other)
				link.Parent = nil
				expect(copied.StyleSheet):toBe(other)
				link.StyleSheet = theme
				link.Parent = host
				expect(copied.StyleSheet):toBe(theme)
				ride:set(false)
				expect(assert(region.Parent).Name):toBe("Landed")
				expect(strip.Parent):toBe(nil)
				stop()
				expect(strip.Parent):toBe(nil)
			end,
		})

		it("scales the top bar strip with a Roblox top bar shorter than 58", {
			id = "native_composition::Composition::scales the top bar strip with a Roblox top bar shorter than 58",
			run = function()
				local root, engine, forms, gui, stop = mount(nil, true)
				local T = engine.types
				local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(143.5, 0, 389, 50.75))
				expect(assert(region.Parent).Name):toBe("Middle")
				local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
				local topbar = Nodes.as(strip:FindFirstChild("Topbar"), "Frame")
				expect(assert(topbar:FindFirstChildWhichIsA("UIScale")).Scale):toBe(0.875)
				expect(topbar.Size):toBe(T.UDim2.fromScale(1 / 0.875, 1 / 0.875))
				local row = assert(topbar:FindFirstChildWhichIsA("UIPadding"))
				expect(row.PaddingTop):toBe(T.UDim.new(0, 12))
				expect(row.PaddingBottom):toBe(T.UDim.new(0, 2))
				expect(row.PaddingLeft):toBe(T.UDim.new(0, 8))
				expect(row.PaddingRight):toBe(T.UDim.new(0, 8 / 0.875))
				sized(engine, strip, 245.5, 50.75)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
				expect(forms.peek().Strip):toBe(1)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
				expect(assert(topbar:FindFirstChildWhichIsA("UIScale")).Scale):toBe(1)
				expect(topbar.Size):toBe(T.UDim2.fromScale(1, 1))
				stop()
			end,
		})

		it("keeps ten-foot top bar regions at their own size in the larger console top bar", {
			id = "native_composition::Composition::keeps ten-foot top bar regions at their own size in the larger console top bar",
			run = function()
				local root, engine, forms, gui, stop = mount({ tenFootInterface = true }, true)
				local T = engine.types
				local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
				sized(engine, Nodes.as(root:FindFirstChild("Objective", true), "Frame"), 130, 66)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 1920, 87))
				local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
				local topbar = Nodes.as(strip:FindFirstChild("Topbar"), "Frame")
				expect(assert(topbar:FindFirstChildWhichIsA("UIScale")).Scale):toBe(1)
				expect(topbar.Size):toBe(T.UDim2.fromScale(1, 1))
				local row = assert(topbar:FindFirstChildWhichIsA("UIPadding"))
				expect(row.PaddingTop):toBe(T.UDim.new(0, 18))
				expect(row.PaddingBottom):toBe(T.UDim.new(0, 3))
				sized(engine, strip, 1920, 87)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1920, 993)
				expect(assert(region.Parent).Name):toBe("Middle")
				expect(forms.peek().Strip):toBe(1)
				stop()
			end,
		})

		local function console(studio: boolean?, height: number)
			local engine, runtime, UI, gui = make({ tenFootInterface = true, studio = studio })
			local T = engine.types
			local layer = engine.new("ScreenGui")
			layer.Parent = engine.new("Folder")
			engine.environment.poke(layer, "AbsolutePosition", T.Vector2.zero)
			engine.environment.poke(layer, "AbsoluteSize", T.Vector2.new(1920, 1022))
			local _, root = Nodes.mount(runtime, function()
				local Host = Facet.host(runtime)
				return UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					UI.Region "Gear" { zone = "topbar", rank = 1, leading = true, form(Host, "GearFull") },
					UI.Region "Score" { zone = "topLeft", rank = 2, form(Host, "ScoreFull") },
				}
			end, layer, "Frame")
			sized(engine, root, 1920, 1022)
			sized(engine, root:FindFirstChild("GearFull", true), 66, height)
			sized(engine, root:FindFirstChild("ScoreFull", true), 200, 66)
			engine.environment.poke(gui, "TopbarInset", T.Rect.new(24, 0, 1920, 87))
			local gear = Nodes.as(
				root:FindFirstChild("Gear", true) or assert(layer.Parent):FindFirstChild("Gear", true),
				"Frame"
			)
			local strip = assert(gear:FindFirstAncestorWhichIsA("ScreenGui"))
			sized(engine, strip, 1896, 87)
			sized(engine, root:FindFirstChild("Zones"), 1740, 933)
			return {
				engine = engine,
				runtime = runtime,
				T = T,
				gui = gui,
				root = root,
				strip = strip,
				gear = gear,
				layer = layer,
			}
		end

		it("counts the Roblox top bar as part of the console top margin", {
			id = "native_composition::Composition::counts the Roblox top bar as part of the console top margin",
			run = function()
				local w = console(nil, 66)
				local padding = assert(w.root:FindFirstChildWhichIsA("UIPadding"))
				expect(padding.PaddingTop):toBe(w.T.UDim.new(0, 29))
				w.engine.environment.poke(w.gui, "TopbarInset", w.T.Rect.new(24, 0, 1920, 58))
				expect(padding.PaddingTop):toBe(w.T.UDim.new(0, 2))
				expect(padding.PaddingBottom):toBe(w.T.UDim.new(60 / 1080, 0))
				w.runtime:dispose()
			end,
		})

		it("follows a live change of the viewing distance in its top margin", {
			id = "native_composition::Composition::follows a live change of the viewing distance in its top margin",
			run = function()
				local distance = Compose.cell("near" :: ("automatic" | "near" | "ten-foot")?)
				local root, engine, _, gui, stop = mount({ environment = { viewingDistance = distance } })
				local T = engine.types
				local layer = assert(root:FindFirstAncestorWhichIsA("ScreenGui"))
				engine.environment.poke(layer, "AbsolutePosition", T.Vector2.zero)
				sized(engine, layer, 1920, 1022)
				sized(engine, root, 1920, 1022)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(24, 0, 1920, 58))
				local padding = assert(root:FindFirstChildWhichIsA("UIPadding"))
				expect(padding.PaddingTop):toBe(T.UDim.new(0, 0))
				distance:set("ten-foot")
				expect(padding.PaddingTop):toBe(T.UDim.new(0, 2))
				distance:set("near")
				expect(padding.PaddingTop):toBe(T.UDim.new(0, 0))
				stop()
			end,
		})

		it("keeps the ends of the top bar strip inside the console side margins", {
			id = "native_composition::Composition::keeps the ends of the top bar strip inside the console side margins",
			run = function()
				local w = console(nil, 66)
				local row =
					assert(Nodes.as(w.strip:FindFirstChild("Topbar"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				expect(row.PaddingLeft):toBe(w.T.UDim.new(0, 66))
				expect(row.PaddingRight):toBe(w.T.UDim.new(0, 90))
				w.engine.environment.poke(w.gui, "TopbarInset", w.T.Rect.new(246, 0, 1920, 87))
				expect(row.PaddingLeft):toBe(w.T.UDim.new(0, 12))
				w.runtime:dispose()
			end,
		})

		it("keeps a control the theme rounded up in the scaled top bar", {
			id = "native_composition::Composition::keeps a control the theme rounded up in the scaled top bar",
			run = function()
				local lines = 1080 * 1.15
				local root, engine, _, gui, stop = mount({
					tenFootInterface = true,
					theme = Facet.themes.forResolution(Facet.themes.neutralPackage(), lines, lines),
				}, true)
				local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
				sized(engine, root:FindFirstChild("Objective", true), 76, 76)
				engine.environment.poke(gui, "TopbarInset", engine.types.Rect.new(0, 0, 1920, 87))
				sized(engine, region:FindFirstAncestorWhichIsA("ScreenGui"), 1920, 87)
				sized(engine, root:FindFirstChild("Zones"), 1920, 993)
				expect(assert(region.Parent).Name):toBe("Middle")
				sized(engine, region:FindFirstChild("Objective", true), 76, 77)
				expect(assert(region.Parent).Name):toBe("Landed")
				stop()
			end,
		})

		it("warns once in Studio when a region at an end of the top bar does not fit it", {
			id = "native_composition::Composition::warns once in Studio when a region at an end of the top bar does not fit it",
			run = function()
				local env = compositionEnv()
				local warnings: { string } = {}
				env.warn = function(message: string)
					table.insert(warnings, message)
				end
				local ok, err = pcall(function()
					for _, height in { 66, 80 } do
						local w = console(true, height)
						expect(assert(w.gear.Parent).Name):toBe(if height == 66 then "Leading" else "LandedLeading")
						w.engine.heartbeat:Fire(2.5)
						w.engine.heartbeat:Fire(2.5)
						w.runtime:dispose()
					end
					expect(#warnings):toBe(1)
					expect(
						string.find(
							warnings[1],
							"Region 'Gear' (66 by 80 at its last form) does not fit the free part of the Roblox top bar",
							1,
							true
						) ~= nil
					):toBe(true)
				end)
				env.warn = nil
				if not ok then
					error(err, 0)
				end
			end,
		})

		it("lands its top bar regions in the top zone when the strip cannot hold their smallest forms", {
			id = "native_composition::Composition::lands its top bar regions in the top zone when the strip cannot hold their smallest forms",
			run = function()
				local root, engine, forms, gui, stop = mount(nil, true)
				local T = engine.types
				local region = Nodes.as(root:FindFirstChild("Strip", true), "Frame")
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(250, 0, 350, 58))
				local strip = assert(region:FindFirstAncestorWhichIsA("ScreenGui"))
				expect(strip.Name):toBe("CompositionTopbar")
				sized(engine, strip, 100, 58)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 330)
				expect(assert(region.Parent).Name):toBe("Landed")
				expect(assert(assert(region.Parent).Parent).Name):toBe("Top")
				expect(strip.Parent):toBe(assert(root:FindFirstAncestorWhichIsA("ScreenGui")).Parent)
				expect(forms.peek().Strip):toBe(1)
				sized(engine, strip, 680, 58)
				expect(assert(region.Parent).Name):toBe("Middle")
				stop()
			end,
		})

		it("keeps a leading top bar region beside the engine buttons while a later region lands", {
			id = "native_composition::Composition::keeps a leading top bar region beside the engine buttons while a later region lands",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local gear: Declared =
					{ zone = "topbar" :: "topbar", rank = 1, mayDrop = false, sizes = { { x = 44, y = 44 } } }
				local info: Declared = {
					zone = "topbar" :: "topbar",
					rank = 1,
					mayDrop = false,
					sizes = { { x = 240, y = 33 }, { x = 187, y = 24 } },
				}
				local forms, landed = resolver.resolve(327, 628, 8, { gear, info }, { x = 195, y = 58 })
				expect(landed[1]):toBe(false)
				expect(landed[2]):toBe(true)
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				forms, landed = resolver.resolve(673, 290, 8, { gear, info }, { x = 541, y = 58 })
				expect(landed[2]):toBe(false)
				expect(forms[2]):toBe(1)

				local engine, runtime, UI, gui = make()
				local T = engine.types
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local lead: Frame
				local middle: Frame
				local trail: Frame
				runtime.mount(function()
					local Host = Facet.host(runtime)
					lead = UI.Region {
						Name = "Gear",
						zone = "topbar",
						rank = 1,
						leading = true,
						Host.Frame { Name = "GearFull" },
					}
					middle = UI.Region { Name = "Info", zone = "topbar", rank = 1, Host.Frame { Name = "InfoFull" } }
					trail = UI.Region {
						Name = "Menu",
						zone = "topbar",
						rank = 1,
						trailing = true,
						Host.Frame { Name = "MenuFull" },
					}
					return UI.Composition { gap = 8, padding = 0, lead, middle, trail }
				end, layer)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
				expect(parentOf(lead).Name):toBe("Leading")
				expect(parentOf(middle).Name):toBe("Middle")
				expect(parentOf(trail).Name):toBe("Trailing")
				expect(parentOf(parentOf(lead))):toBe(parentOf(parentOf(middle)))
				expect(parentOf(parentOf(trail))):toBe(parentOf(parentOf(middle)))
				expect(slotOf(trail).LayoutOrder > slotOf(middle).LayoutOrder):toBe(true)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
				expect(parentOf(middle).Name):toBe("Landed")
				expect(parentOf(parentOf(middle)).Name):toBe("Top")
				expect(parentOf(trail).Name):toBe("LandedTrailing")
				expect(parentOf(parentOf(trail)).Name):toBe("TopRight")
				expect(slotOf(trail).LayoutOrder):toBe(0)
				expect(parentOf(lead).Name):toBe("LandedLeading")
				expect(parentOf(parentOf(lead)).Name):toBe("TopLeft")
				runtime:dispose()
			end,
		})

		it("counts the gap beside an empty strip lane when it fits top bar regions", {
			id = "native_composition::Composition::counts the gap beside an empty strip lane when it fits top bar regions",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local wallet: Declared = {
					zone = "topbar" :: "topbar",
					rank = 2,
					mayDrop = false,
					leading = true,
					sizes = { { x = 44, y = 44 } },
				}
				local menu: Declared = {
					zone = "topbar" :: "topbar",
					rank = 1,
					mayDrop = false,
					trailing = true,
					sizes = { { x = 44, y = 44 } },
				}
				local _, landed = resolver.resolve(673, 290, 8, { wallet, menu }, { x = 100, y = 44 })
				expect(landed[1]):toBe(false)
				expect(landed[2]):toBe(false)
				_, landed = resolver.resolve(673, 290, 8, { wallet, menu }, { x = 100, y = 44, lanes = 3 })
				expect(landed[1]):toBe(true)
				expect(landed[2]):toBe(false)
				_, landed = resolver.resolve(673, 290, 8, { wallet, menu }, { x = 104, y = 44, lanes = 3 })
				expect(landed[1]):toBe(false)
				expect(landed[2]):toBe(false)
			end,
		})

		it("ends the top bar strip at the composition's own edge padding", {
			id = "native_composition::Composition::ends the top bar strip at the composition's own edge padding",
			run = function()
				local cases: { { padding: Facet.Padding, right: number } } = {
					{ padding = 16, right = 16 },
					{ padding = 0, right = 8 },
					{ padding = { top = 4, right = 24 }, right = 24 },
					{ padding = { left = 30 }, right = 8 },
				}
				for _, case in cases do
					local engine, runtime, UI, gui = make()
					local T = engine.types
					local layer = engine.new("ScreenGui")
					layer.Parent = engine.new("Folder")
					local menu: Frame
					runtime.mount(function()
						local Host = Facet.host(runtime)
						menu = UI.Region {
							Name = "Menu",
							zone = "topbar",
							rank = 1,
							trailing = true,
							Host.Frame { Name = "MenuFull" },
						}
						return UI.Composition { gap = 8, padding = case.padding, menu }
					end, layer)
					engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
					local strip = assert(menu:FindFirstAncestorWhichIsA("ScreenGui"))
					expect(strip.Name):toBe("CompositionTopbar")
					local topbar = assert(strip:FindFirstChild("Topbar"))
					local row = assert(topbar:FindFirstChildWhichIsA("UIPadding"))
					expect(row.PaddingLeft):toBe(T.UDim.new(0, 8))
					expect(row.PaddingRight):toBe(T.UDim.new(0, case.right))
					sized(engine, Nodes.as(menu:FindFirstChild("MenuFull", true), "Frame"), 40, 40)
					sized(engine, Nodes.as(layer:FindFirstChild("Zones", true), "Frame"), 844, 330)
					sized(engine, strip, 56 + case.right, 58)
					expect(parentOf(menu).Name):toBe("Trailing")
					sized(engine, strip, 55 + case.right, 58)
					expect(parentOf(menu).Name):toBe("LandedTrailing")
					runtime:dispose()
				end
			end,
		})

		it("hides a landing frame until a top bar region lands in it", {
			id = "native_composition::Composition::hides a landing frame until a top bar region lands in it",
			run = function()
				local engine, runtime, UI, gui = make()
				local T = engine.types
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local menu: Frame
				runtime.mount(function()
					local Host = Facet.host(runtime)
					menu = UI.Region {
						Name = "Menu",
						zone = "topbar",
						rank = 1,
						trailing = true,
						Host.Frame { Name = "MenuFull" },
					}
					return UI.Composition { gap = 8, padding = 0, menu }
				end, layer)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
				local strip = assert(menu:FindFirstAncestorWhichIsA("ScreenGui"))
				sized(engine, Nodes.as(menu:FindFirstChild("MenuFull", true), "Frame"), 40, 40)
				sized(engine, Nodes.as(layer:FindFirstChild("Zones", true), "Frame"), 844, 330)
				sized(engine, strip, 64, 58)
				local landing = assert(layer:FindFirstChild("LandedTrailing", true))
				assert(landing:IsA("GuiObject"))
				expect(parentOf(menu).Name):toBe("Trailing")
				expect(landing.Visible):toBe(false)
				sized(engine, strip, 63, 58)
				expect(parentOf(menu).Name):toBe("LandedTrailing")
				expect(landing.Visible):toBe(true)
				runtime:dispose()
			end,
		})

		it("lands a top bar region whole before it collapses to its mark", {
			id = "native_composition::Composition::lands a top bar region whole before it collapses to its mark",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local status: Declared = {
					zone = "topbar" :: "topbar",
					rank = 1,
					mayDrop = false,
					leading = true,
					sizes = { { x = 157, y = 36 }, { x = 85, y = 36 } },
				}
				local menu: Declared = {
					zone = "topbar" :: "topbar",
					rank = 2,
					mayDrop = true,
					trailing = true,
					collapses = true,
					sizes = { { x = 96, y = 44 }, { x = 28, y = 20 } },
				}
				local wall: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { { x = 380, y = 690 } } }
				local forms, landed = resolver.resolve(800, 700, 8, { status, menu }, { x = 400, y = 44, lanes = 3 })
				expect(forms[2]):toBe(1)
				expect(landed[2]):toBe(false)
				forms, landed = resolver.resolve(400, 700, 8, { status, menu }, { x = 229, y = 44, lanes = 3 })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				expect(landed[2]):toBe(true)
				forms, landed = resolver.resolve(400, 700, 8, { status, menu, wall }, { x = 229, y = 44, lanes = 3 })
				expect(forms[2]):toBe(2)
				expect(landed[2]):toBe(false)
				forms = resolver.resolve(400, 700, 8, { status, menu, wall }, { x = 170, y = 44, lanes = 3 })
				expect(forms[2]):toBe(0)
			end,
		})

		it("opens an overlay from a top bar region in the composition's ScreenGui", {
			id = "native_composition::Composition::opens an overlay from a top bar region in the composition's ScreenGui",
			run = function()
				local engine, runtime, UI, gui = make()
				local T = engine.types
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local open = Compose.cell(false)
				runtime.mount(function()
					local Host = Facet.host(runtime)
					return UI.Composition {
						gap = 8,
						padding = 0,
						UI.Region {
							Name = "Gear",
							zone = "topbar",
							rank = 1,
							leading = true,
							UI.Popover "Options" {
								isPresented = open,
								trigger = UI.Button "Gear" { label = "Options" },
								content = function()
									return Host.Frame { Name = "OptionsPanel" }
								end,
							},
						},
					}
				end, layer)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
				open:set(true)
				local panel = Nodes.as(layer:FindFirstChild("OptionsPanel", true), "Frame")
				expect(panel ~= nil):toBe(true)
				expect(panel:FindFirstAncestorWhichIsA("ScreenGui")):toBe(layer)
				runtime:dispose()
			end,
		})

		it("hides its top bar strip while the composition or one of its ancestors is hidden", {
			id = "native_composition::Composition::hides its top bar strip while the composition or one of its ancestors is hidden",
			run = function()
				local engine, runtime, UI, gui = make()
				local T = engine.types
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local page = engine.new("Frame")
				page.Parent = layer
				local root: Frame
				local wallet: Frame
				runtime.mount(function()
					local Host = Facet.host(runtime)
					wallet = UI.Region {
						Name = "Wallet",
						zone = "topbar",
						rank = 1,
						Host.Frame { Name = "WalletFull" },
					}
					root = UI.Composition { gap = 8, padding = 0, wallet }
					return root
				end, page)
				engine.environment.poke(gui, "TopbarInset", T.Rect.new(164, 0, 844, 58))
				local strip = assert(wallet:FindFirstAncestorWhichIsA("ScreenGui"))
				expect(strip.Name):toBe("CompositionTopbar")
				expect(strip.Enabled):toBe(true)
				page.Visible = false
				expect(strip.Enabled):toBe(false)
				page.Visible = true
				expect(strip.Enabled):toBe(true)
				root.Visible = false
				expect(strip.Enabled):toBe(false)
				root.Visible = true
				expect(strip.Enabled):toBe(true)
				layer.Enabled = false
				expect(strip.Enabled):toBe(false)
				layer.Enabled = true
				expect(strip.Enabled):toBe(true)
				local closed = engine.new("Frame")
				closed.Visible = false
				closed.Parent = layer
				page.Parent = closed
				expect(strip.Enabled):toBe(false)
				expect(wallet:FindFirstAncestorWhichIsA("ScreenGui")):toBe(strip)
				page.Parent = layer
				expect(strip.Enabled):toBe(true)
				closed.Visible = true
				closed.Visible = false
				expect(strip.Enabled):toBe(true)
				runtime:dispose()
			end,
		})

		it("slides a side zone clear of its corner zone and lifts only the zones over a touch area", {
			id = "native_composition::Composition::slides a side zone clear of its corner zone and lifts only the zones over a touch area",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local coins: Declared =
					{ zone = "topRight" :: "topRight", rank = 2, mayDrop = false, sizes = { wide(72, 40) } }
				local menu: Declared =
					{ zone = "right" :: "right", rank = 1, mayDrop = false, sizes = { wide(98, 96) } }
				local forms, _, shift, overflow = resolver.resolve(733, 400, 8, { coins, menu })
				expect(#overflow):toBe(0)
				expect(shift.lift[14] or 0):toBe(0)
				forms, _, shift, overflow = resolver.resolve(733, 175, 8, { coins, menu })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				expect(#overflow):toBe(0)
				expect((175 - 96) / 2 + shift.lift[14]):toBe(48)
				forms, _, shift, overflow = resolver.resolve(733, 140, 8, { coins, menu })
				expect(#overflow):toBe(2)
				local chat: Declared =
					{ zone = "bottomLeft" :: "bottomLeft", rank = 1, mayDrop = false, sizes = { wide(160, 40) } }
				local prompt: Declared =
					{ zone = "bottomRight" :: "bottomRight", rank = 1, mayDrop = false, sizes = { wide(120, 48) } }
				local stick = { left = 0, right = 300, reach = 111 }
				local jump = { left = 609, right = 681, reach = 132 }
				forms, _, shift, overflow = resolver.resolve(
					733,
					307,
					8,
					{ coins, menu, chat },
					nil,
					nil,
					nil,
					{ stick, jump }
				)
				expect(#overflow):toBe(0)
				expect(shift.lift[7]):toBe(-111)
				local menuTop = (307 - 96) / 2 + shift.lift[14]
				expect(menuTop >= 48):toBe(true)
				expect(menuTop + 96 <= 307 - 132):toBe(true)
				forms, _, shift, overflow = resolver.resolve(733, 307, 8, { chat, prompt }, nil, nil, nil, { stick })
				expect(#overflow):toBe(0)
				expect(shift.lift[7]):toBe(-111)
				expect(shift.lift[15]):toBe(0)
				forms, _, shift = resolver.resolve(733, 307, 8, { chat, prompt }, nil, nil, nil, { stick, jump })
				expect(shift.lift[15]):toBe(-132)
			end,
		})

		it("keeps the reviewed touch-floor cases: center band, center-lane neighbors, top rows and empty corners", {
			id = "native_composition::Composition::keeps the reviewed touch-floor cases: center band, center-lane neighbors, top rows and empty corners",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function zone(name: resolver.Zone, x: number, y: number): Declared
					return { zone = name, rank = 1, mayDrop = false, sizes = { { x = x, y = y } } }
				end
				local function controls(width: number): { resolver.Area }
					return {
						{ left = 0, right = width * 0.4, reach = 111 },
						{ left = width - 132, right = width - 60, reach = 132 },
					}
				end
				local _, _, shift, overflow =
					resolver.resolve(790, 340, 8, { zone("center", 200, 120) }, nil, nil, nil, controls(790))
				expect(#overflow):toBe(0)
				expect((340 - 120) / 2 + shift.lift[10] + 120 <= 340 - 132):toBe(true)
				_, _, _, overflow = resolver.resolve(
					790,
					340,
					8,
					{ zone("left", 98, 60), zone("bottom", 600, 40) },
					nil,
					nil,
					nil,
					controls(790)
				)
				expect(#overflow):toBe(0)
				_, _, _, overflow = resolver.resolve(
					790,
					340,
					8,
					{ zone("right", 98, 60), zone("bottom", 700, 40) },
					nil,
					nil,
					nil,
					controls(790)
				)
				expect(#overflow):toBe(0)
				_, _, _, overflow =
					resolver.resolve(921, 292, 8, { zone("topRight", 332, 162) }, nil, nil, nil, controls(921))
				expect(#overflow):toBe(1)
				_, _, _, overflow =
					resolver.resolve(921, 292, 8, { zone("topRight", 332, 150) }, nil, nil, nil, controls(921))
				expect(#overflow):toBe(0)
				_, _, shift = resolver.resolve(790, 340, 8, { zone("topLeft", 98, 40) }, nil, nil, nil, controls(790))
				expect(shift.lift[7]):toBe(-111)
				expect(shift.lift[15]):toBe(0)
				local top: Declared = { zone = "top", rank = 3, mayDrop = false, sizes = { { x = 250, y = 220 } } }
				local side: Declared = { zone = "left", rank = 2, mayDrop = false, sizes = { { x = 394, y = 168 } } }
				local lower: Declared = {
					zone = "bottom",
					rank = 2,
					mayDrop = false,
					sizes = { { x = 333, y = 245 }, { x = 199, y = 171 } },
				}
				local forms = resolver.resolve(350, 541, 8, { top, side, lower })
				expect(forms[3] > 0):toBe(true)
				_, _, _, overflow = resolver.resolve(
					500,
					300,
					8,
					{ zone("topLeft", 150, 100), zone("topRight", 150, 100), zone("top", 300, 120) },
					nil,
					nil,
					nil,
					{ { left = 0, right = 250, reach = 150 }, { left = 400, right = 500, reach = 150 } }
				)
				expect(#overflow > 0):toBe(true)
				local corner = { { left = 700, right = 790, reach = 90 } }
				_, _, shift = resolver.resolve(790, 340, 8, { zone("topLeft", 98, 40) }, nil, nil, nil, corner)
				expect(shift.lift[15]):toBe(-90)
			end,
		})

		it("stacks a center-lane zone under its corners when no region can give way", {
			id = "native_composition::Composition::stacks a center-lane zone under its corners when no region can give way",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local item: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { wide(92, 149) } }
				local map: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { wide(96, 96) } }
				local panel: Declared = { zone = "top", rank = 1, mayDrop = false, sizes = { wide(200, 150) } }
				local forms, _, shift = resolver.resolve(327, 628, 8, { item, map, panel })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				expect(forms[3]):toBe(1)
				expect(shift.top):toBe(157)
				expect(shift.bottom):toBe(0)
				local list: Declared = { zone = "left" :: "left", rank = 4, mayDrop = true, sizes = { wide(60, 94) } }
				forms, _, shift = resolver.resolve(327, 628, 8, { item, map, panel, list })
				expect(forms[4]):toBe(0)
				expect(shift.top):toBe(157)
				local narrow: Declared = { zone = "top" :: "top", rank = 1, mayDrop = false, sizes = { wide(100, 40) } }
				forms, _, shift = resolver.resolve(327, 628, 8, { item, map, narrow })
				expect(shift.top):toBe(0)
				local tip: Declared = { zone = "top" :: "top", rank = 2, mayDrop = true, sizes = { wide(200, 60) } }
				forms, _, shift = resolver.resolve(327, 628, 8, { item, map, tip })
				expect(forms[3]):toBe(0)
				expect(shift.top):toBe(0)
				local banner: Declared = { zone = "top" :: "top", rank = 1, mayDrop = false, sizes = { wide(400, 60) } }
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
				local top = root:FindFirstChild("Top", true) :: Frame
				expect(top.Position):toBe(engine.types.UDim2.new(0.5, 0, 0, 157))
				sized(engine, Nodes.as(root:FindFirstChild("PanelFull", true), "Frame"), 100, 40)
				expect(top.Position):toBe(engine.types.UDim2.new(0.5, 0, 0, 0))
				runtime:dispose()
			end,
		})

		it("moves a center-lane zone beside its row's one occupied corner before it stacks the zone", {
			id = "native_composition::Composition::moves a center-lane zone beside its row's one occupied corner before it stacks the zone",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local wallet: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { wide(103, 102) } }
				local goals: Declared = {
					zone = "top" :: "top",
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
				local map: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { wide(44, 44) } }
				forms, _, shift = resolver.resolve(373, 688, 8, { wallet, goals, map })
				expect(forms[2]):toBe(1)
				expect(shift.top):toBe(110)
				expect(shift.leanTop):toBe(0)
				local mirrored: Declared =
					{ zone = "bottomRight" :: "bottomRight", rank = 1, mayDrop = false, sizes = { wide(70, 70) } }
				local notice: Declared =
					{ zone = "bottom" :: "bottom", rank = 3, mayDrop = false, sizes = { wide(260, 40) } }
				forms, _, shift = resolver.resolve(373, 688, 8, { mirrored, notice })
				expect(forms[2]):toBe(1)
				expect(shift.bottom):toBe(0)
				expect(shift.leanBottom):toBe(-39)
				local roomy: Declared = { zone = "top" :: "top", rank = 2, mayDrop = false, sizes = { wide(140, 27) } }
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
				local top = root:FindFirstChild("Top", true) :: Frame
				expect(top.Position):toBe(engine.types.UDim2.new(0.5, 55.5, 0, 0))
				sized(engine, Nodes.as(root:FindFirstChild("GoalsLine", true), "Frame"), 120, 27)
				sized(engine, Nodes.as(root:FindFirstChild("GoalsWide", true), "Frame"), 140, 27)
				expect(top.Position):toBe(engine.types.UDim2.new(0.5, 0, 0, 0))
				runtime:dispose()
			end,
		})

		it("discloses a stepped-down region's richest content in context, anchored at the region", {
			id = "native_composition::Composition::discloses a stepped-down region's richest content in context, anchored at the region",
			run = function()
				local overlay = require("./lib/overlay_world")
				local form = Compose.cell(1)
				local w = assert(overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region "Rounds" {
							zone = "topLeft" :: "topLeft",
							rank = 1,
							Host.Frame { Name = "RoundsFull" },
						},
						UI.Region "Tasks" {
							zone = "left" :: "left",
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
					{ RoundsFull = { 120, 44 }, TasksFull = { 240, 130 }, TasksChip = { 90, 30 } } :: { [string]: { number } }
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
			end,
		})

		it("pops a region's new form through the theme StyleSheet scale transition", {
			id = "native_composition::Composition::pops a region's new form through the theme StyleSheet scale transition",
			run = function()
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
								zone = "left" :: "left",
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
				expect(assert(transitionOf(base, "Scale")).Time):toBeFloat32(
					assert(package.metrics.motion.durations).regionPop
				)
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
			end,
		})

		it("leaves a Show hidden disc in place of a dropped region that can reveal, unless reveal is off", {
			id = "native_composition::Composition::leaves a Show hidden disc in place of a dropped region that can reveal, unless reveal is off",
			run = function()
				local overlay = require("./lib/overlay_world")
				for _, reveal in { true, false } do
					local form = Compose.cell(1)
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return UI.Composition "Hud" {
							gap = 8,
							padding = 0,
							topbar = false,
							UI.Region "Rounds" {
								zone = "topLeft" :: "topLeft",
								rank = 1,
								Host.Frame { Name = "RoundsFull" },
							},
							UI.Region "Feed" {
								zone = "left" :: "left",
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
						expect(
							Nodes.as(Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Expand"), "TextButton").Visible
						):toBe(true)
						Nodes.fire(
							Nodes.as(Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Expand"), "TextButton").Activated
						)
						expect(w.find("FeedRich") ~= nil):toBe(true)
						w.size(zones, 800, 400)
						expect((w.find("FeedRich"))):toBeNil()
					end
					w.stop()
				end
			end,
		})

		it("brings a dropped region back when its content shrinks while the region is hidden", {
			id = "native_composition::Composition::brings a dropped region back when its content shrinks while the region is hidden",
			run = function()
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
			end,
		})

		it("reveals a dropped region's own content in place when it has no expand, and puts the same node back", {
			id = "native_composition::Composition::reveals a dropped region's own content in place when it has no expand, and puts the same node back",
			run = function()
				local overlay = require("./lib/overlay_world")
				local form = Compose.cell(1)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region "Rounds" {
							zone = "topLeft" :: "topLeft",
							rank = 1,
							Host.Frame { Name = "RoundsFull" },
						},
						UI.Region "Feed" {
							zone = "left" :: "left",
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
			end,
		})

		it("gathers a zone's dropped regions behind one hit-floor badge beside the zone, outside its flow", {
			id = "native_composition::Composition::gathers a zone's dropped regions behind one hit-floor badge beside the zone, outside its flow",
			run = function()
				local overlay = require("./lib/overlay_world")
				for _, reveal in { true, false } do
					local feedForm, stayForm = Compose.cell(1), Compose.cell(1)
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return UI.Composition "Hud" {
							gap = 8,
							padding = 0,
							topbar = false,
							UI.Region "Stay" {
								zone = "left" :: "left",
								rank = 1,
								form = stayForm,
								Host.Frame { Name = "StayFull" },
							},
							UI.Region "Feed" {
								zone = "left" :: "left",
								rank = 2,
								mayDrop = true,
								reveal = if reveal then nil else false,
								form = feedForm,
								Host.Frame { Name = "FeedFull" },
							},
						}
					end)
					local feed = Nodes.as(w.find("FeedFull"), "Frame")
					local home = feed.Parent
					w.size(Nodes.as(w.find("StayFull"), "Frame"), 100, 60)
					w.size(feed, 120, 60)
					local badge = w.find("Reveal")
					if badge then
						w.size(badge, 28, 60)
					end
					local zones = Nodes.as(w.find("Zones"), "Frame")
					w.size(zones, 800, 400)
					local target = Nodes.maybe(w.find("ZoneRevealLeft"), "TextButton")
					expect(target ~= nil):toBe(reveal)
					w.size(zones, 800, 100)
					expect((feedForm:peek())):toBe(0)
					if target then
						local left = Nodes.as(w.find("Left"), "Frame")
						w.size(left, 100, 60)
						expect(target.Visible):toBe(true)
						expect(target.Parent):toBe(zones)
						expect(target.Size.X.Offset >= 44 and target.Size.Y.Offset >= 44):toBe(true)
						expect(target.Position.X.Offset >= 100):toBe(true)
						expect(target.AnchorPoint.X):toBe(0)
						Nodes.fire(target.Activated)
						expect((feed:IsDescendantOf(Nodes.as(w.find("HiddenFeed"), "Frame")))):toBe(true)
						w.size(zones, 800, 400)
						expect((feedForm:peek())):toBe(1)
						expect(feed.Parent):toBe(home)
						expect(target.Visible):toBe(false)
					end
					w.stop()
				end
			end,
		})

		it("keeps a filled child of a hugging Region form at its natural size", {
			id = "native_composition::Composition::keeps a filled child of a hugging Region form at its natural size",
			run = function()
				local overlay = require("./lib/overlay_world")
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						topbar = false,
						UI.Region "Tools" {
							zone = "topRight" :: "topRight",
							rank = 1,
							UI.HStack "Hugging" {
								UI.Button "Open" { label = "Upgrades", UI.fill() },
								UI.Button "Weighted" { label = "Customize", UI.fill(2) },
							},
						},
						UI.Region "Bar" {
							zone = "bottom" :: "bottom",
							rank = 1,
							UI.HStack "Bounded" {
								width = 320,
								UI.Button "Wide" { label = "Settings", UI.fill() },
							},
						},
						UI.Region "Capped" {
							zone = "left" :: "left",
							rank = 1,
							UI.HStack "Limited" {
								maxWidth = 240,
								UI.Button "Held" { label = "Garage", UI.fill() },
							},
						},
					}
				end)
				local function flex(name: string): UIFlexItem
					return assert(Nodes.as(w.find(name), "TextButton"):FindFirstChildWhichIsA("UIFlexItem"))
				end
				expect(flex("Open").FlexMode.Name):toBe("Grow")
				expect(flex("Weighted").FlexMode.Name):toBe("Custom")
				expect(flex("Weighted").GrowRatio):toBe(2)
				expect(flex("Weighted").ShrinkRatio):toBe(0)
				expect(flex("Wide").FlexMode.Name):toBe("Fill")
				expect(flex("Held").FlexMode.Name):toBe("Fill")
				w.stop()
			end,
		})

		it("collapses a colliding region that has no smaller form into the zone's overflow control", {
			id = "native_composition::Composition::collapses a colliding region that has no smaller form into the zone's overflow control",
			run = function()
				local overlay = require("./lib/overlay_world")
				for _, reveal in { true, false } do
					local walletForm, questForm = Compose.cell(1), Compose.cell(1)
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return UI.Composition "Hud" {
							gap = 8,
							padding = 0,
							topbar = false,
							UI.Region "Wallet" {
								zone = "topLeft" :: "topLeft",
								rank = 1,
								form = walletForm,
								Host.Frame { Name = "WalletFull" },
							},
							UI.Region "Quests" {
								zone = "bottomLeft" :: "bottomLeft",
								rank = 2,
								reveal = if reveal then nil else false,
								form = questForm,
								Host.Frame { Name = "QuestsFull" },
							},
						}
					end)
					local quests = Nodes.as(w.find("QuestsFull"), "Frame")
					local home = quests.Parent
					w.size(Nodes.as(w.find("WalletFull"), "Frame"), 200, 260)
					w.size(quests, 200, 260)
					local zones = Nodes.as(w.find("Zones"), "Frame")
					w.size(zones, 800, 600)
					expect((walletForm:peek())):toBe(1)
					expect((questForm:peek())):toBe(1)
					w.size(zones, 800, 400)
					expect((walletForm:peek())):toBe(if reveal then 1 else 0)
					expect((questForm:peek())):toBe(if reveal then 0 else 1)
					expect(Nodes.as(w.find("Hud"), "Frame"):GetAttribute("FacetUnfit")):toBe(true)
					local details =
						assert(string.match(Nodes.as(w.find("FacetUnfitDetails"), "StringValue").Value, "^[^;(]*"))
					expect((string.find(details, if reveal then "Quests" else "Wallet", 1, true)) ~= nil):toBe(true)
					expect((string.find(details, if reveal then "Wallet" else "Quests", 1, true))):toBe(nil)
					local target = Nodes.maybe(w.find("ZoneRevealBottomLeft"), "TextButton")
					expect(target ~= nil):toBe(reveal)
					if target then
						expect(target.Visible):toBe(true)
						Nodes.fire(target.Activated)
						expect((quests:IsDescendantOf(Nodes.as(w.find("HiddenQuests"), "Frame")))):toBe(true)
						w.size(zones, 800, 600)
						expect((questForm:peek())):toBe(1)
						expect(quests.Parent):toBe(home)
						expect(target.Visible):toBe(false)
					end
					w.stop()
				end
			end,
		})

		it("keeps a region that is only too large in view and hides only the region that frees a covered zone", {
			id = "native_composition::Composition::keeps a region that is only too large in view and hides only the region that frees a covered zone",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local panel: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { { x = 369, y = 186 } } }
				local tools: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 2, mayDrop = false, sizes = { { x = 150, y = 164 } } }
				local forms, _, _, overflow, _, colliding = resolver.resolve(353, 671, 8, { panel, tools })
				expect(forms[1]):toBe(1)
				expect(#overflow > 0):toBe(true)
				expect(#colliding):toBe(0)
				local empty: Declared =
					{ zone = "bottomLeft" :: "bottomLeft", rank = 9, mayDrop = false, sizes = { { x = 0, y = 0 } } }
				local low: Declared =
					{ zone = "bottomLeft" :: "bottomLeft", rank = 3, mayDrop = false, sizes = { { x = 200, y = 400 } } }
				local _, _, _, _, _, hits = resolver.resolve(353, 671, 8, { panel, tools, empty, low })
				expect(hits):toEqual({ 1, 2, 4 })
				local overlay = require("./lib/overlay_world")
				local wideForm, smallForm, otherForm = Compose.cell(1), Compose.cell(1), Compose.cell(1)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region "Wide" {
							zone = "topLeft" :: "topLeft",
							rank = 1,
							form = wideForm,
							Host.Frame { Name = "WideFull" },
						},
						UI.Region "Small" {
							zone = "topLeft" :: "topLeft",
							rank = 9,
							form = smallForm,
							Host.Frame { Name = "SmallFull" },
						},
						UI.Region "Other" {
							zone = "bottomLeft" :: "bottomLeft",
							rank = 2,
							form = otherForm,
							Host.Frame { Name = "OtherFull" },
						},
					}
				end)
				w.size(Nodes.as(w.find("WideFull"), "Frame"), 300, 320)
				w.size(Nodes.as(w.find("SmallFull"), "Frame"), 100, 60)
				w.size(Nodes.as(w.find("OtherFull"), "Frame"), 300, 320)
				w.size(Nodes.as(w.find("Zones"), "Frame"), 800, 600)
				expect((wideForm:peek())):toBe(1)
				expect((smallForm:peek())):toBe(1)
				expect((otherForm:peek())):toBe(0)
				w.stop()
			end,
		})

		it("moves the overflow control of a side zone clear of a wide centre zone", {
			id = "native_composition::Composition::moves the overflow control of a side zone clear of a wide centre zone",
			run = function()
				local overlay = require("./lib/overlay_world")
				local seatForm = Compose.cell(1)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region "Board" {
							zone = "center" :: "center",
							rank = 1,
							Host.Frame { Name = "BoardFull" },
						},
						UI.Region "Seat" {
							zone = "left" :: "left",
							rank = 3,
							mayDrop = true,
							label = "Maya",
							form = seatForm,
							Host.Frame { Name = "SeatFull" },
						},
					}
				end)
				local board = Nodes.as(w.find("BoardFull"), "Frame")
				w.size(board, 300, 160)
				w.size(Nodes.as(w.find("SeatFull"), "Frame"), 114, 60)
				w.size(Nodes.as(w.find("Reveal"), "TextLabel"), 44, 44)
				w.size(Nodes.as(w.find("Zones"), "Frame"), 353, 600)
				w.size(Nodes.as(w.find("Center"), "Frame"), 300, 160)
				expect((seatForm:peek())):toBe(0)
				local target = Nodes.as(w.find("ZoneRevealLeft"), "TextButton")
				expect(target.Visible):toBe(true)
				expect(target.AnchorPoint.Y):toBe(1)
				expect(target.Position.Y.Offset):toBe((600 - 160) / 2 - 8)
				w.size(board, 300, 580)
				w.size(Nodes.as(w.find("Center"), "Frame"), 300, 580)
				expect((seatForm:peek())):toBe(0)
				expect(target.AnchorPoint.Y):toBe(0.5)
				w.size(board, 300, 160)
				w.size(Nodes.as(w.find("Center"), "Frame"), 300, 160)
				expect(target.AnchorPoint.Y):toBe(1)
				w.size(Nodes.as(w.find("Center"), "Frame"), 20, 160)
				expect(target.AnchorPoint.Y):toBe(0.5)
				w.stop()
			end,
		})

		it("shows a region's label on its marks and names it in the zone's popover", {
			id = "native_composition::Composition::shows a region's label on its marks and names it in the zone's popover",
			run = function()
				local overlay = require("./lib/overlay_world")
				for _, named in { true, false } do
					local feedForm = Compose.cell(1)
					local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
						return UI.Composition "Hud" {
							gap = 8,
							padding = 0,
							topbar = false,
							UI.Region "Stay" {
								zone = "left" :: "left",
								rank = 1,
								Host.Frame { Name = "StayFull" },
							},
							UI.Region "Feed" {
								zone = "left" :: "left",
								rank = 2,
								mayDrop = true,
								label = if named then "Feed" else nil,
								form = feedForm,
								Host.Frame { Name = "FeedFull" },
							},
						}
					end)
					local unnamed = if named then nil else "Feed"
					w.size(Nodes.as(w.find("StayFull"), "Frame"), 100, 60)
					w.size(Nodes.as(w.find("FeedFull"), "Frame"), 120, 60)
					local badge = Nodes.as(w.find("Reveal"), "GuiObject")
					w.size(badge, 28, 60)
					expect(badge:GetAttribute("FacetReveal")):toBe(unnamed)
					local lettered = badge:IsA("TextLabel") or badge:FindFirstChildWhichIsA("TextLabel", true) ~= nil
					expect(lettered):toBe(named)
					local zones = Nodes.as(w.find("Zones"), "Frame")
					w.size(zones, 800, 400)
					w.size(zones, 800, 100)
					expect((feedForm:peek())):toBe(0)
					local target = Nodes.as(w.find("ZoneRevealLeft"), "TextButton")
					expect(target:GetAttribute("FacetReveal")):toBe(unnamed)
					expect(Nodes.as(target:FindFirstChild("Badge"), "Frame").Visible):toBe(not named)
					local mark = Nodes.maybe(target:FindFirstChild("MarkFeed"), "Frame")
					expect(mark ~= nil):toBe(named)
					if mark then
						expect(mark.Visible):toBe(true)
						w.size(mark, 72, 20)
						expect(target.Size.X.Offset):toBe(72)
					end
					Nodes.fire(target.Activated)
					expect(Nodes.as(w.find("HiddenFeed"), "Frame"):FindFirstChild("Label") ~= nil):toBe(named)
					w.size(zones, 800, 400)
					expect((feedForm:peek())):toBe(1)
					w.stop()
				end
			end,
		})

		it("keeps the zone's hidden popover open while another region in the zone steps a visible form", {
			id = "native_composition::Composition::keeps the zone's hidden popover open while another region in the zone steps a visible form",
			run = function()
				local overlay = require("./lib/overlay_world")
				local feedForm, otherForm = Compose.cell(1), Compose.cell(1)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region "Other" {
							zone = "left" :: "left",
							rank = 1,
							mayDrop = true,
							form = otherForm,
							Host.Frame { Name = "OtherFull" },
							Host.Frame { Name = "OtherChip" },
						},
						UI.Region "Feed" {
							zone = "left" :: "left",
							rank = 2,
							mayDrop = true,
							form = feedForm,
							Host.Frame { Name = "FeedFull" },
						},
					}
				end)
				w.size(Nodes.as(w.find("OtherFull"), "Frame"), 100, 60)
				w.size(Nodes.as(w.find("OtherChip"), "Frame"), 40, 40)
				w.size(Nodes.as(w.find("FeedFull"), "Frame"), 120, 60)
				for _, badge in
					{
						Nodes.as(w.find("Other"), "Frame"):FindFirstChild("Reveal", true),
						Nodes.as(w.find("Feed"), "Frame"):FindFirstChild("Reveal", true),
					}
				do
					w.size(badge, 28, 28)
				end
				local zones = Nodes.as(w.find("Zones"), "Frame")
				w.size(zones, 800, 400)
				w.size(zones, 800, 90)
				expect(`{otherForm:peek()} {feedForm:peek()}`):toBe("1 0")
				w.size(Nodes.as(w.find("Left"), "Frame"), 100, 60)
				Nodes.fire(Nodes.as(w.find("ZoneRevealLeft"), "TextButton").Activated)
				expect((Nodes.as(w.find("FeedFull"), "Frame"):IsDescendantOf(Nodes.as(w.find("HiddenFeed"), "Frame")))):toBe(
					true
				)
				w.size(zones, 800, 50)
				expect(`{otherForm:peek()} {feedForm:peek()}`):toBe("2 0")
				expect((Nodes.as(w.find("FeedFull"), "Frame"):IsDescendantOf(Nodes.as(w.find("HiddenFeed"), "Frame")))):toBe(
					true
				)
				w.stop()
			end,
		})

		it("keeps borrowed region content in its popover until the exit finishes", {
			id = "native_composition::Composition::keeps borrowed region content in its popover until the exit finishes",
			run = function()
				local overlay = require("./lib/overlay_world")
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return UI.Composition "Hud" {
						gap = 8,
						padding = 0,
						topbar = false,
						UI.Region "Tasks" {
							zone = "left" :: "left",
							rank = 1,
							Host.Frame { Name = "TasksFull" },
							Host.Frame { Name = "TasksChip" },
						},
					}
				end, { motionLevel = "normal" }, { runService = true })
				local full = Nodes.as(w.find("TasksFull"), "Frame")
				local home = full.Parent
				w.size(full, 240, 130)
				w.size(Nodes.as(w.find("TasksChip"), "Frame"), 90, 30)
				w.size(Nodes.as(w.find("Zones"), "Frame"), 200, 100)
				Nodes.fire(Nodes.as(w.find("Expand"), "TextButton").Activated)
				w.advance(1, 60)
				local modal = Nodes.as(w.find("ExpandModal"), "Frame")
				expect((full:IsDescendantOf(modal))):toBe(true)
				Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated)
				expect((full:IsDescendantOf(modal))):toBe(true)
				w.advance(1 / 60)
				expect((full:IsDescendantOf(modal))):toBe(true)
				w.advance(1, 60)
				expect(full.Parent):toBe(home)
				expect((w.find("ExpandModal"))):toBeNil()
				w.stop()
			end,
		})

		it("lets a corner zone use the row width that an empty center and the other corner leave", {
			id = "native_composition::Composition::lets a corner zone use the row width that an empty center and the other corner leave",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local wallet: Declared = {
					zone = "topLeft" :: "topLeft",
					rank = 2,
					mayDrop = false,
					sizes = { { x = 200, y = 90 }, { x = 110, y = 40 } },
				}
				local dock: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { { x = 120, y = 60 } } }
				expect(resolver.resolve(390, 800, 8, { wallet, dock })[1]):toBe(1)
				local banner: Declared =
					{ zone = "top" :: "top", rank = 3, mayDrop = true, sizes = { { x = 60, y = 30 } } }
				expect(resolver.resolve(390, 800, 8, { wallet, dock, banner })[1]):toBe(2)
				local side: Declared =
					{ zone = "left" :: "left", rank = 2, mayDrop = true, sizes = { { x = 200, y = 60 } } }
				expect(resolver.resolve(390, 800, 8, { side })[1]):toBe(0)
			end,
		})
		it("lets a center-lane zone use the width that the side zones of its row leave free", {
			id = "native_composition::Composition::lets a center-lane zone use the width that the side zones of its row leave free",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local radio: Declared = { zone = "top" :: "top", rank = 2, mayDrop = true, sizes = { wide(330, 60) } }
				local corner: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { wide(180, 120) } }
				expect(resolver.resolve(749, 381, 8, { radio, corner })[1]):toBe(1)
				local crowded: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { wide(240, 60) } }
				expect(resolver.resolve(749, 381, 8, { radio, corner, crowded })[1]):toBe(0)
				local below: Declared =
					{ zone = "bottomLeft" :: "bottomLeft", rank = 1, mayDrop = false, sizes = { wide(240, 60) } }
				expect(resolver.resolve(749, 381, 8, { radio, corner, below })[1]):toBe(1)
				local side: Declared = { zone = "left" :: "left", rank = 2, mayDrop = true, sizes = { wide(330, 60) } }
				expect(resolver.resolve(749, 381, 8, { side })[1]):toBe(0)
			end,
		})

		it("keeps a center region clear of a wider side zone that cannot give way", {
			id = "native_composition::Composition::keeps a center region clear of a wider side zone that cannot give way",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local dock: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { { x = 270, y = 44 } } }
				local pill: Declared = {
					zone = "top" :: "top",
					rank = 3,
					mayDrop = true,
					sizes = { { x = 120, y = 40 }, { x = 80, y = 30 } },
				}
				local forms = resolver.resolve(385, 700, 8, { dock, pill })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(0)
				local fixed: Declared =
					{ zone = "top" :: "top", rank = 3, mayDrop = false, sizes = { { x = 80, y = 30 } } }
				local kept, _, shift = resolver.resolve(385, 700, 8, { dock, fixed })
				expect(kept[2]):toBe(1)
				expect(shift.leanTop < 0):toBe(true)
				local right = (385 - 80) / 2 + shift.leanTop + 80
				expect(right <= 385 - 270):toBe(true)
			end,
		})

		it("puts the right top corner under the left one when the two cannot share the row", {
			id = "native_composition::Composition::puts the right top corner under the left one when the two cannot share the row",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local weapon: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { { x = 250, y = 32 } } }
				local menus: Declared =
					{ zone = "topRight" :: "topRight", rank = 3, mayDrop = false, sizes = { { x = 207, y = 150 } } }
				local forms, _, shift, overflow = resolver.resolve(353, 700, 8, { weapon, menus })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				expect(shift.lift[13]):toBe(40)
				expect(#overflow):toBe(0)
				local wide, _, loose = resolver.resolve(700, 400, 8, { weapon, menus })
				expect(wide[2]):toBe(1)
				expect(loose.lift[13] or 0):toBe(0)
				local short: Declared = {
					zone = "topRight" :: "topRight",
					rank = 3,
					mayDrop = false,
					sizes = { { x = 207, y = 150 }, { x = 90, y = 44 } },
				}
				local stepped, _, level = resolver.resolve(353, 700, 8, { weapon, short })
				expect(stepped[2]):toBe(2)
				expect(level.lift[13] or 0):toBe(0)
				local status: Declared =
					{ zone = "top" :: "top", rank = 2, mayDrop = false, sizes = { { x = 160, y = 40 } } }
				local column: Declared = {
					zone = "topRight" :: "topRight",
					rank = 3,
					mayDrop = false,
					sizes = { { x = 330, y = 44 }, { x = 121, y = 150 } },
				}
				local open = resolver.resolve(749, 323, 8, { weapon, status, column })
				expect(open[3]):toBe(2)
				local ring = { { left = 551, right = 749, reach = 197 } }
				local kept, _, moved, missed =
					resolver.resolve(749, 323, 8, { weapon, status, column }, nil, nil, nil, ring)
				expect(kept[1]):toBe(1)
				expect(kept[2]):toBe(1)
				expect(kept[3]):toBe(1)
				expect(moved.top):toBe(52)
				expect(moved.leanTop):toBe((160 - 749) / 2)
				expect(#missed):toBe(0)
				local panel: Declared = {
					zone = "topLeft" :: "topLeft",
					rank = 1,
					mayDrop = false,
					sizes = { { x = 221, y = 44 }, { x = 114, y = 84 } },
				}
				local stack: Declared = {
					zone = "topRight" :: "topRight",
					rank = 2,
					mayDrop = false,
					sizes = { { x = 313, y = 52 }, { x = 133, y = 148 } },
				}
				local narrow, _, under, unfit = resolver.resolve(358, 812, 8, { panel, status, stack })
				expect(narrow[1]):toBe(2)
				expect(narrow[3]):toBe(2)
				expect(under.top):toBe(156)
				expect(#unfit):toBe(0)
				local pillar: Declared =
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = false, sizes = { { x = 200, y = 300 } } }
				local jump = { { left = 664, right = 736, reach = 132 } }
				local _, _, level = resolver.resolve(796, 342, 8, { pillar, status }, nil, nil, nil, jump)
				expect(level.top):toBe(0)
				local slab: Declared = {
					zone = "bottomRight" :: "bottomRight",
					rank = 1,
					mayDrop = false,
					sizes = { { x = 560, y = 200 } },
				}
				local low: Declared =
					{ zone = "bottom" :: "bottom", rank = 1, mayDrop = false, sizes = { { x = 250, y = 60 } } }
				local phone = { { left = 0, right = 325, reach = 111 }, { left = 680, right = 752, reach = 132 } }
				local _, _, held, flagged = resolver.resolve(812, 358, 8, { slab, low }, nil, nil, nil, phone)
				expect(held.bottom):toBe(0)
				expect(#flagged > 0):toBe(true)
				local bar: Declared =
					{ zone = "top" :: "top", rank = 2, mayDrop = false, sizes = { { x = 300, y = 40 } } }
				local _, _, centered = resolver.resolve(749, 323, 8, { weapon, bar, column }, nil, nil, nil, ring)
				expect(centered.top):toBe(52)
				expect(centered.leanTop):toBe(0)
			end,
		})

		it("backs a bare topbar readout, outlines bare text in other zones and honors plate = false", {
			id = "native_composition::Composition::backs a bare topbar readout, outlines bare text in other zones and honors plate = false",
			run = function()
				local engine, runtime, UI = make()
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local status: Frame
				local menu: Frame
				local stance: Frame
				local raw: Frame
				local lone: Frame
				runtime.mount(function()
					lone = UI.Region {
						Name = "Lone",
						zone = "topbar",
						rank = 5,
						UI.Text { text = "120" },
					}
					status = UI.Region {
						Name = "Status",
						zone = "topbar",
						rank = 1,
						UI.HStack "Full" { UI.Text { text = "100" } },
					}
					menu = UI.Region {
						Name = "Menu",
						zone = "topbar",
						rank = 2,
						trailing = true,
						UI.HStack "Row" { UI.Button { label = "Bag", onActivate = function() end } },
					}
					stance = UI.Region {
						Name = "Stance",
						zone = "left",
						rank = 3,
						UI.VStack "Column" { UI.Text { text = "STANDING" } },
					}
					raw = UI.Region {
						Name = "Raw",
						zone = "topbar",
						rank = 4,
						plate = false,
						UI.HStack "Plain" { UI.Text { text = "4:59" } },
					}
					return UI.Composition { gap = 8, padding = 0, status, menu, stance, raw, lone }
				end, layer)
				local readout = Nodes.as(status:FindFirstChild("Readout", true), "Frame")
				expect(readout ~= nil):toBeTrueWith("the bare readout has no plate stack")
				expect(assert(readout):HasTag("facet-panel")):toBeTrueWith("the plate stack has no panel surface")
				expect(menu:FindFirstChild("Readout", true)):toBe(nil)
				expect(lone:FindFirstChild("Readout", true) ~= nil):toBeTrueWith(
					"a Region of one bare Text has no plate"
				)
				expect(raw:FindFirstChild("Readout", true)):toBe(nil)
				local label = assert(stance:FindFirstChildWhichIsA("TextLabel", true))
				expect(label:HasTag("facet-over-world")):toBeTrueWith("bare text has no over-world tag")
				local plain = assert(raw:FindFirstChildWhichIsA("TextLabel", true))
				expect(plain:HasTag("facet-over-world")):toBe(false)
			end,
		})

		it("recovers from option mistakes in a live build and rejects them in a strict build", {
			id = "native_composition::Composition::recovers from option mistakes in a live build and rejects them in a strict build",
			run = function()
				local notes: { unknown } = {}
				local engine, runtime, UI = make({
					strictBuild = false,
					onError = function(failure: unknown)
						table.insert(notes, failure)
					end,
				})
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local text: TextLabel
				local stack: Frame
				local region: Frame
				local shown = Facet.Compose.cell(true)
				runtime.mount(function()
					text = Nodes.as(UI.Text { text = "Pot", maxHeight = 120 }, "TextLabel")
					stack = UI.VStack "Seat" {
						surface = (function()
							return "panel"
						end) :: never,
						UI.Text { text = "Dex" },
					}
					region = UI.Region {
						Name = "Car",
						zone = "topLeft",
						rank = 1,
						Facet.Compose.show(shown, function()
							return UI.HStack "Full" { surface = "panel", UI.Text { text = "Comet" } }
						end),
					}
					return UI.Composition { region, UI.Region { Name = "Pot", zone = "top", rank = 2, text } }
				end, layer)
				expect(text.ClassName):toBe("TextLabel")
				expect(text:GetAttribute("FacetError")):toBe(nil)
				expect(stack:GetAttribute("FacetError")):toBe(nil)
				expect(stack:HasTag("facet-panel")):toBe(true)
				expect(region:GetAttribute("FacetError")):toBe(nil)
				expect(region:FindFirstChild("Full", true) ~= nil):toBe(true)
				expect(#notes):toBe(3)
				local _, strictRuntime, strict = make()
				local strictLayer = engine.new("ScreenGui")
				strictLayer.Parent = engine.new("Folder")
				expect(function()
					strictRuntime.mount(function()
						return strict.Text { text = "Pot", maxHeight = 120 }
					end, strictLayer)
				end):toThrow("unknown option 'maxHeight'")
			end,
		})

		it("keeps a hugging row form on one line and lets a row form with a width wrap", {
			id = "native_composition::Composition::keeps a hugging row form on one line and lets a row form with a width wrap",
			run = function()
				local engine, runtime, UI = make()
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local wide: Frame
				local narrow: Frame
				runtime.mount(function()
					wide = UI.HStack "Wide" { wrap = true, UI.Text { text = "Hoe" }, UI.Text { text = "Can" } }
					narrow = UI.HStack "Narrow" {
						width = 120,
						wrap = true,
						UI.Text { text = "Hoe" },
						UI.Text { text = "Can" },
					}
					return UI.Composition {
						UI.Region { Name = "Hotbar", zone = "bottom", rank = 1, wide, narrow },
					}
				end, layer)
				expect(assert(wide:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(false)
				expect(assert(narrow:FindFirstChildWhichIsA("UIListLayout")).Wraps):toBe(true)
			end,
		})

		it("reaches past the touch padding of the Screen that holds it", {
			id = "native_composition::Composition::reaches past the touch padding of the Screen that holds it",
			run = function()
				local engine, runtime, UI = make()
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local hud: Frame
				local screen: Frame
				runtime.mount(function()
					hud = UI.Composition "HUD" {
						UI.Region {
							Name = "Status",
							zone = "topLeft",
							rank = 1,
							UI.HStack "Full" { UI.Text { text = "100" } },
						},
					}
					screen = UI.Screen "Root" { hud }
					return screen
				end, layer)
				expect(screen:GetAttribute("FacetTouchClearance")):toBe(0)
				expect(hud.Size.Y.Scale):toBe(1)
				expect(hud.Size.Y.Offset):toBe(0)
				screen:SetAttribute("FacetTouchClearance", 120)
				expect(hud.Size.Y.Offset):toBe(120)
				screen:SetAttribute("FacetTouchClearance", 0)
				expect(hud.Size.Y.Offset):toBe(0)
			end,
		})

		it("steps a lower-rank side region down before a center region that its row squeezes", {
			id = "native_composition::Composition::steps a lower-rank side region down before a center region that its row squeezes",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local bar: Declared =
					{ zone = "top" :: "top", rank = 1, mayDrop = false, sizes = { wide(200, 90), wide(170, 80) } }
				local radio: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 3, mayDrop = true, sizes = { wide(120, 50), wide(60, 50) } }
				local forms = resolver.resolve(390, 800, 8, { bar, radio })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(2)
				local score: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { wide(120, 50) } }
				local tip: Declared =
					{ zone = "top" :: "top", rank = 2, mayDrop = true, sizes = { wide(200, 90), wide(120, 60) } }
				forms = resolver.resolve(390, 800, 8, { tip, score })
				expect(forms[1]):toBe(2)
				expect(forms[2]):toBe(1)
				local banner: Declared = { zone = "top" :: "top", rank = 1, mayDrop = false, sizes = { wide(500, 90) } }
				forms = resolver.resolve(390, 800, 8, { banner, radio })
				expect(forms[2]):toBe(1)
			end,
		})

		it("lets a center-lane zone use the full width when both side zones of its row are empty", {
			id = "native_composition::Composition::lets a center-lane zone use the full width when both side zones of its row are empty",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local bar: Declared =
					{ zone = "bottom" :: "bottom", rank = 3, mayDrop = false, sizes = { wide(361, 46) } }
				local forms, _, shift, overflow = resolver.resolve(369, 687, 8, { bar })
				expect(forms[1]):toBe(1)
				expect(#overflow):toBe(0)
				expect(shift.bottom):toBe(0)
				local corner: Declared =
					{ zone = "bottomRight" :: "bottomRight", rank = 1, mayDrop = false, sizes = { wide(60, 60) } }
				forms, _, shift, overflow = resolver.resolve(369, 687, 8, { bar, corner })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				expect(shift.bottom):toBe(68)
				expect(#overflow):toBe(0)
				local chip: Declared =
					{ zone = "bottomLeft" :: "bottomLeft", rank = 4, mayDrop = true, sizes = { wide(60, 60) } }
				forms, _, shift, overflow = resolver.resolve(369, 687, 8, { bar, chip })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(0)
				expect(shift.bottom):toBe(0)
				expect(#overflow):toBe(0)

				local declared: { Declared } = {
					bar,
					{
						zone = "bottom" :: "bottom",
						rank = 2,
						mayDrop = false,
						sizes = { wide(1256, 73), wide(375, 50), wide(244, 73) },
					},
					{
						zone = "center" :: "center",
						rank = 1,
						mayDrop = false,
						sizes = { wide(560, 140), wide(300, 140) },
					},
					{ zone = "topLeft" :: "topLeft", rank = 2, mayDrop = false, sizes = { wide(52, 52) } },
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { wide(100, 39) } },
					{
						zone = "topRight" :: "topRight",
						rank = 2,
						mayDrop = true,
						sizes = { wide(96, 96), wide(60, 60) },
					},
					{ zone = "topbar" :: "topbar", rank = 1, mayDrop = false, sizes = { wide(0, 0) } },
				}
				forms, _, shift, overflow = resolver.resolve(369, 687, 8, declared, { x = 221, y = 44 })
				expect(#overflow):toBe(0)
				expect(shift.bottom):toBe(0)
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(3)
				expect(forms[3] > 0):toBe(true)
			end,
		})

		it("lays the top and bottom zones out side by side and wraps a region only when the row is full", {
			id = "native_composition::Composition::lays the top and bottom zones out side by side and wraps a region only when the row is full",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local function wide(x: number, y: number)
					return { x = x, y = y }
				end
				local planet: Declared =
					{ zone = "top" :: "top", rank = 1, mayDrop = false, sizes = { wide(230, 60), wide(110, 30) } }
				local order: Declared =
					{ zone = "top" :: "top", rank = 3, mayDrop = true, sizes = { wide(240, 60), wide(120, 30) } }
				local wallet: Declared =
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { wide(150, 90) } }
				local menu: Declared =
					{ zone = "topRight" :: "topRight", rank = 2, mayDrop = false, sizes = { wide(44, 44) } }
				local forms, _, _, overflow, rows = resolver.resolve(1280, 720, 8, { planet, order, wallet, menu })
				expect(rows.top):toBe(478)
				expect(rows.bottom):toBe(0)
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				expect(#overflow):toBe(0)
				local _, _, _, _, narrow = resolver.resolve(400, 900, 8, { planet, order })
				expect(narrow.top):toBe(240)
				local view: Declared =
					{ zone = "center" :: "center", rank = 2, mayDrop = false, sizes = { wide(300, 200) } }
				forms = resolver.resolve(1280, 400, 8, { planet, order, wallet, menu, view })
				expect(forms[1]):toBe(1)
				expect(forms[2]):toBe(1)
				local hint: Declared =
					{ zone = "bottom" :: "bottom", rank = 4, mayDrop = true, sizes = { wide(300, 24) } }
				local notice: Declared =
					{ zone = "bottom" :: "bottom", rank = 5, mayDrop = true, sizes = { wide(200, 40) } }
				local _, _, _, _, bottom = resolver.resolve(1280, 720, 8, { hint, notice })
				expect(bottom.bottom):toBe(508)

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
						UI.Region { Name = "Planet", zone = "top", rank = 1, Host.Frame { Name = "PlanetFull" } },
						UI.Region { Name = "Duel", zone = "top", rank = 2, Host.Frame { Name = "DuelFull" } },
						UI.Region { Name = "Order", zone = "top", rank = 3, Host.Frame { Name = "OrderFull" } },
						UI.Region { Name = "Wallet", zone = "topLeft", rank = 1, Host.Frame { Name = "WalletFull" } },
					}
					return root
				end, layer)
				sized(engine, Nodes.as(root:FindFirstChild("PlanetFull", true), "Frame"), 230, 60)
				sized(engine, Nodes.as(root:FindFirstChild("OrderFull", true), "Frame"), 240, 60)
				sized(engine, Nodes.as(root:FindFirstChild("WalletFull", true), "Frame"), 150, 90)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 1280, 720)
				local top = root:FindFirstChild("Top", true) :: Frame
				local list = top:FindFirstChildWhichIsA("UIListLayout") :: UIListLayout
				local T = engine.types
				expect(list.FillDirection):toBe(T.Enum.FillDirection.Horizontal)
				expect(list.Wraps):toBe(true)
				expect(top.Size):toBe(T.UDim2.fromOffset(478, 60))
				expect(top.AutomaticSize):toBe(T.Enum.AutomaticSize.Y)
				local duel = top:FindFirstChild("Duel") :: Frame
				expect(duel.Visible):toBe(false)
				expect((top:FindFirstChild("Planet") :: Frame).Visible):toBe(true)
				sized(engine, Nodes.as(root:FindFirstChild("DuelFull", true), "Frame"), 100, 40)
				expect(duel.Visible):toBe(true)
				sized(engine, Nodes.as(root:FindFirstChild("DuelFull", true), "Frame"), 0, 0)
				expect(duel.Visible):toBe(false)
				local left = root:FindFirstChild("TopLeft", true) :: Frame
				local column = left:FindFirstChildWhichIsA("UIListLayout") :: UIListLayout
				expect(column.FillDirection):toBe(T.Enum.FillDirection.Vertical)
				expect(column.Wraps):toBe(false)
				sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 600, 900)
				expect(top.Size):toBe(T.UDim2.fromOffset(240, 0))
				runtime:dispose()
			end,
		})

		it("gives the regions of a top row the height of the tallest one unless rows is fit", {
			id = "native_composition::Composition::gives the regions of a top row the height of the tallest one unless rows is fit",
			run = function()
				local engine, runtime, UI = make()
				local layer = engine.new("ScreenGui")
				layer.Parent = engine.new("Folder")
				local rows = Compose.cell("match" :: "match" | "fit")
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
					local floor = node:FindFirstChild("Lift") :: UISizeConstraint?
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
			end,
		})

		it("matches only the regions of a row whose heights are similar", {
			id = "native_composition::Composition::matches only the regions of a row whose heights are similar",
			run = function()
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
					local floor = node:FindFirstChild("Lift") :: UISizeConstraint?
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
			end,
		})

		it("lists the zones that hold a visible region outside the top bar strip", {
			id = "native_composition::Composition::lists the zones that hold a visible region outside the top bar strip",
			run = function()
				local resolver = require("../src/ui/composition_resolve")
				type Declared = resolver.Declared
				local declared: { Declared } = {
					{ zone = "topLeft" :: "topLeft", rank = 1, mayDrop = false, sizes = { { x = 120, y = 44 } } },
					{ zone = "topRight" :: "topRight", rank = 1, mayDrop = true, sizes = { { x = 96, y = 96 } } },
					{ zone = "bottom" :: "bottom", rank = 1, mayDrop = false, sizes = { { x = 0, y = 0 } } },
					{ zone = "topbar" :: "topbar", rank = 1, mayDrop = false, sizes = { { x = 44, y = 44 } } },
				}
				local zones = resolver.occupied(declared, { 1, 0, 1, 1 }, { false, false, false, false }, true)
				expect(zones.topLeft):toBe(true)
				expect(zones.topRight):toBeNil()
				expect(zones.bottom):toBeNil()
				expect(zones.top):toBeNil()
				zones = resolver.occupied(declared, { 1, 0, 1, 1 }, { false, false, false, true }, true)
				expect(zones.top):toBe(true)
			end,
		})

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

		it("warns once when two Compositions on one screen place regions in the same zone", {
			id = "native_composition::Composition::warns once when two Compositions on one screen place regions in the same zone",
			run = function()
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
			end,
		})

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
						return UI.Region(({ zone = "top", rank = 1, candidate }) :: LayoutProps.RegionProps)
					end, engine.new("ScreenGui"))
				end)
				runtime:dispose()
				expect(ok):toBe(false)
				expect(string.find(tostring(message), "Facet Region forms must be GuiObjects", 1, true) ~= nil):toBe(
					true
				)
			end
		end)

		it("refuses an unknown anchor, a rank that is not a whole number, and a child that is not a Region", {
			id = "native_composition::Composition::refuses an unknown anchor, a rank that is not a whole number, and a child that is not a Region",
			run = function()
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
						return UI.Region { zone = "middle" :: never, rank = 1, Host.Frame {} }
					end),
					"zone",
					1,
					true
				) ~= nil):toBe(true)
				expect(string.find(
					refusal(function(UI, Host)
						return UI.Region { zone = "top" :: "top", rank = 1.5, Host.Frame {} }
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
						return UI.Region { zone = "top" :: "top", rank = 1 }
					end),
					"form",
					1,
					true
				) ~= nil):toBe(true)
				expect((refusal(function(UI: Facet.Controls)
					return UI.Composition { UI.fill() }
				end))):toBe("")
			end,
		})

		it("lifts the bottom zones by the caption overhang so the row shares one baseline", function(_own, t)
			local root, engine, stop = actionRow({ captions = true })
			local T = engine.types
			local left = root:FindFirstChild("BottomLeft", true) :: Frame
			local right = root:FindFirstChild("BottomRight", true) :: Frame
			expect(left.Position):toBe(T.UDim2.new(0, 0, 1, -18))
			expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
			local function centre(zone: Frame): number
				return 700 * zone.Position.Y.Scale + zone.Position.Y.Offset - 44 * zone.AnchorPoint.Y + 22
			end
			expect(centre(left)):toBe(centre(right))
			expect(centre(left)):toBe(660)
			sized(
				engine,
				Nodes.as((root:FindFirstChild("Garage", true) :: TextButton):FindFirstChild("Caption"), "TextLabel"),
				52,
				20
			)
			expect(left.Position):toBe(T.UDim2.new(0, 0, 1, -24))
			expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -24))
			stop()
			root, engine, stop = actionRow({ captions = false })
			T = engine.types
			expect((root:FindFirstChild("BottomLeft", true) :: Frame).Position):toBe(T.UDim2.new(0, 0, 1, 0))
			expect((root:FindFirstChild("BottomRight", true) :: Frame).Position):toBe(T.UDim2.new(1, 0, 1, 0))
			stop()
		end)

		it("drops the caption overhang of a bottom region that its author hides", function(_own, t)
			local shown = Compose.cell(true)
			local root, engine, stop = actionRow({ captions = true, shown = shown })
			local T = engine.types
			local left = root:FindFirstChild("BottomLeft", true) :: Frame
			local right = root:FindFirstChild("BottomRight", true) :: Frame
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
			local right = root:FindFirstChild("BottomRight", true) :: Frame
			expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
			sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 240, 700)
			expect(form:peek()):toBe(0)
			expect(right.Position.Y.Offset):toBe(0)
			sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
			expect(form:peek()):toBe(1)
			expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
			stop()
		end)

		it("drops the overhang of a caption that leaves the row or hides with its Button", function(_own, t)
			local root, engine, stop = actionRow({ captions = true })
			local T = engine.types
			local right = root:FindFirstChild("BottomRight", true) :: Frame
			local caption = (root:FindFirstChild("Pass", true) :: TextButton):FindFirstChild("Caption") :: TextLabel
			caption.Parent = nil
			expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
			local shop = root:FindFirstChild("Shop", true) :: TextButton
			shop.Visible = false
			expect(right.Position):toBe(T.UDim2.new(1, 0, 1, -18))
			local garage = root:FindFirstChild("Garage", true) :: TextButton
			garage.Visible = false
			expect(garage.Visible):toBe(false)
			expect(right.Position.Y.Offset):toBe(0)
			stop()
		end)

		it("adds no room under a row whose own bottom padding already holds the captions", function(_own, t)
			local root, engine, stop = actionRow({ captions = true, padding = { bottom = "l" } })
			local T = engine.types
			expect((root:FindFirstChild("BottomLeft", true) :: Frame).Position):toBe(T.UDim2.new(0, 0, 1, 0))
			expect((root:FindFirstChild("BottomRight", true) :: Frame).Position):toBe(T.UDim2.new(1, 0, 1, 0))
			local caption = (root:FindFirstChild("Shop", true) :: TextButton):FindFirstChild("Caption") :: TextLabel
			expect(caption.AbsolutePosition.Y + caption.AbsoluteSize.Y <= 700):toBe(true)
			stop()
		end)

		it("puts the action zone at the bottom centre when portrait and the bottom right otherwise", function(_own, t)
			local engine, runtime, UI = make()
			local layer = engine.new("ScreenGui")
			layer.Parent = engine.new("Folder")
			local root: Frame
			runtime.mount(function()
				root = UI.Composition "Hud" {
					gap = 8,
					padding = 0,
					topbar = false,
					UI.Region "Status" { zone = "topLeft", rank = 2, UI.Text { text = "Level 4" } },
					UI.Region "Go" { zone = "action", rank = 1, UI.Button "Race" { label = "Race" } },
				}
				return root
			end, layer)
			sized(engine, Nodes.as(root:FindFirstChild("Race", true), "TextButton"), 160, 56)
			local go = root:FindFirstChild("Go", true) :: Frame
			sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
			expect((go.Parent :: Instance).Name):toBe("Bottom")
			expect(go:GetAttribute("FacetForm")):toBe(1)
			sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 844, 390)
			expect((go.Parent :: Instance).Name):toBe("BottomRight")
			expect(go:GetAttribute("FacetForm")):toBe(1)
			sized(engine, Nodes.as(root:FindFirstChild("Zones"), "Frame"), 390, 700)
			expect((go.Parent :: Instance).Name):toBe("Bottom")
			runtime:dispose()
		end)

		it("counts the caption overhang when it fits the bottom row under the zone above", function(_own, t)
			local resolver = require("../src/ui/composition_resolve")
			type Declared = resolver.Declared
			local status: Declared = { zone = "topLeft", rank = 1, mayDrop = false, sizes = { { x = 100, y = 44 } } }
			local actions: Declared = {
				zone = "bottomLeft",
				rank = 2,
				mayDrop = false,
				sizes = { { x = 156, y = 44 }, { x = 44, y = 44 } },
				hangs = { 18, 0 },
			}
			local race: Declared = { zone = "bottomRight", rank = 1, mayDrop = false, sizes = { { x = 80, y = 44 } } }
			local forms, _, shift = resolver.resolve(390, 120, 8, { status, actions, race })
			expect(forms[2]):toBe(1)
			expect(shift.hang):toBe(18)
			forms, _, shift = resolver.resolve(390, 110, 8, { status, actions, race })
			expect(forms[2]):toBe(2)
			expect(shift.hang):toBe(0)
			actions.hangs = nil
			forms, _, shift = resolver.resolve(390, 110, 8, { status, actions, race })
			expect(forms[2]):toBe(1)
			expect(shift.hang):toBe(0)
			forms, _, shift = resolver.resolve(390, 110, 8, { status, race })
			expect(shift.hang):toBe(0)
			expect(shift.bottom):toBe(0)
		end)

		local function hud(lesson: boolean)
			local roots: { Roblox.Instance } = {}
			local viewport = { X = 749, Y = 331 }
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
			engine.environment.poke(Roblox.assertInstance(input), "PreferredInput", T.Enum.PreferredInput.Touch)
			local runtime = Facet.Roblox.createRuntime(engine)
			local app = Facet.app({
				runtime = runtime,
				types = T,
				parent = player,
				motionLevel = "none",
				services = { UserInputService = input, GuiService = gui },
			})
			local UI = app.UI
			local counts = { pit = 0, next = 0, retired = "" }
			app.mount(function()
				local anchor = UI.Button "Garage" { label = "Open garage", Size = T.UDim2.fromOffset(220, 44) }
				local callout = UI.Callout "Lesson" {
					anchor = anchor,
					title = "Prepare your kart",
					steps = { index = 1, count = 3 },
					closeButton = true,
					content = function()
						return UI.Button "Skip" { label = "Skip help" }
					end,
					actions = {
						{ id = "back", label = "Back", enabled = false, onActivate = function() end },
						{
							id = "next",
							label = "Next",
							role = "default",
							onActivate = function()
								counts.next += 1
							end,
						},
					},
					onRetire = function(reason)
						counts.retired = reason
					end,
				}
				local commands = UI.HStack {
					width = 240,
					gap = "s",
					UI.Button "Pit" {
						label = "Pit",
						onActivate = function()
							counts.pit += 1
						end,
					},
					UI.Button "Map" { label = "Map" },
				}
				if not lesson then
					local Host = Facet.host(runtime)
					return Host.Frame {
						Name = "Plain",
						BackgroundTransparency = 1,
						Size = T.UDim2.fromScale(1, 1),
						Host.Frame {
							Name = "Lead",
							BackgroundTransparency = 1,
							Position = T.UDim2.fromOffset(264, 16),
							Size = T.UDim2.fromOffset(220, 44),
							anchor,
							callout,
						},
						Host.Frame {
							Name = "Side",
							BackgroundTransparency = 1,
							Position = T.UDim2.fromOffset(493, 160),
							Size = T.UDim2.fromOffset(240, 44),
							commands,
						},
					}
				end
				return UI.Composition "RaceHUD" {
					padding = "m",
					UI.Region "Identity" {
						zone = "topLeft",
						rank = 2,
						reveal = false,
						UI.Text { text = "Ion", Size = T.UDim2.fromOffset(52, 30) },
					},
					UI.Region "Wallet" {
						zone = "topRight",
						rank = 3,
						label = "Wallet",
						UI.Text { text = "1,250", Size = T.UDim2.fromOffset(83, 50) },
					},
					UI.Region "Tutorial" {
						zone = "top",
						rank = 4,
						mayDrop = true,
						label = "First race help",
						UI.VStack { width = 220, anchor, callout },
					},
					UI.Region "Commands" { zone = "action", rank = 1, label = "Pit controls", commands },
				}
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
				for _ = 1, 12 do
					assert(bridge.layout).step()
					engine.environment.step(1 / 60)
					engine.heartbeat:Fire(1 / 60)
				end
			end
			local function find(name: string): GuiObject?
				local found = player:FindFirstChild(name, true)
				return if found and found:IsA("GuiObject") then found else nil
			end
			local function tap(x: number, y: number)
				backend.pointer({ x = x, y = y, button = "left", down = true })
				backend.pointer({ x = x, y = y, button = "left", down = false })
				settle()
			end
			return {
				viewport = viewport,
				player = player,
				counts = counts,
				settle = settle,
				find = find,
				tap = tap,
				stop = function()
					runtime:dispose()
					bridge.close()
				end,
			}
		end

		local function covered(player: PlayerGui, viewport: { X: number, Y: number }): number
			local found = 0
			local snapshot = Facet.review.collect({ root = player })
			snapshot.width, snapshot.height = viewport.X, viewport.Y
			for _, finding in require("../src/ui/review_rules").analyze(snapshot).findings do
				if finding.rule == "covered-control" then
					found += 1
				end
			end
			return found
		end

		it("keeps a Callout in a region clear of the other regions, and its controls and theirs take a tap", function()
			local w = hud(true)
			w.settle()
			local panel, commands, pit =
				assert(w.find("CalloutPanel")), assert(w.find("Commands")), assert(w.find("Pit"))
			local anchor = assert(w.find("Garage"))
			expect(commands.AbsolutePosition.X):toBe(493)
			expect(panel.AbsolutePosition.X + panel.AbsoluteSize.X):toBe(commands.AbsolutePosition.X - 8)
			expect(panel.AbsolutePosition.Y > anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y):toBe(true)
			expect(panel.AbsolutePosition.Y + panel.AbsoluteSize.Y > commands.AbsolutePosition.Y):toBe(true)
			expect(panel.AbsolutePosition.X < anchor.AbsolutePosition.X + anchor.AbsoluteSize.X / 2):toBe(true)
			expect(covered(w.player, w.viewport)):toBe(0)
			for _, name in { "Skip", "back", "next", "Close" } do
				local inside = assert(w.find(name))
				expect(inside.AbsolutePosition.X >= panel.AbsolutePosition.X):toBe(true)
				expect(
					inside.AbsolutePosition.X + inside.AbsoluteSize.X <= panel.AbsolutePosition.X + panel.AbsoluteSize.X
				):toBe(true)
			end
			w.tap(pit.AbsolutePosition.X + 3, pit.AbsolutePosition.Y + pit.AbsoluteSize.Y / 2)
			expect(w.counts.pit):toBe(1)
			local next = assert(w.find("next"))
			w.tap(next.AbsolutePosition.X + next.AbsoluteSize.X / 2, next.AbsolutePosition.Y + next.AbsoluteSize.Y / 2)
			expect(w.counts.next):toBe(1)
			expect(w.counts.retired):toBe("action")
			expect(w.find("CalloutPanel")):toBe(nil)
			w.tap(pit.AbsolutePosition.X + 3, pit.AbsolutePosition.Y + pit.AbsoluteSize.Y / 2)
			expect(w.counts.pit):toBe(2)
			w.stop()
		end)

		it("suspends a Callout whose region is compact and shows it again from the mark of the region", function()
			local w = hud(true)
			w.viewport.X, w.viewport.Y = 390, 700
			w.settle()
			local tutorial = assert(w.find("Tutorial"))
			expect(tutorial:GetAttribute("FacetForm")):toBe(2)
			expect(w.find("CalloutPanel")):toBe(nil)
			local mark = assert(tutorial:FindFirstChild("Expand", true))
			assert(mark:IsA("GuiButton"))
			w.tap(mark.AbsolutePosition.X + mark.AbsoluteSize.X / 2, mark.AbsolutePosition.Y + mark.AbsoluteSize.Y / 2)
			local panel, anchor = assert(w.find("CalloutPanel")), assert(w.find("Garage"))
			expect(anchor:FindFirstAncestor("ExpandModal") ~= nil):toBe(true)
			expect(panel.AbsolutePosition.X >= 8):toBe(true)
			expect(panel.AbsolutePosition.X + panel.AbsoluteSize.X <= 382):toBe(true)
			expect(panel.AbsolutePosition.Y >= anchor.AbsolutePosition.Y + anchor.AbsoluteSize.Y):toBe(true)
			expect(covered(w.player, w.viewport)):toBe(0)
			local close = assert(w.find("Close"))
			w.tap(
				close.AbsolutePosition.X + close.AbsoluteSize.X / 2,
				close.AbsolutePosition.Y + close.AbsoluteSize.Y / 2
			)
			expect(w.counts.retired):toBe("dismissed")
			expect(w.find("CalloutPanel")):toBe(nil)
			w.viewport.X, w.viewport.Y = 749, 331
			w.settle()
			expect(tutorial:GetAttribute("FacetForm")):toBe(1)
			w.stop()
		end)

		it("reports a control that a Callout outside a Composition covers in part", function()
			local w = hud(false)
			w.settle()
			local panel, pit = assert(w.find("CalloutPanel")), assert(w.find("Pit"))
			expect(pit.AbsolutePosition.X < panel.AbsolutePosition.X + panel.AbsoluteSize.X):toBe(true)
			expect(covered(w.player, w.viewport)):toBe(1)
			w.stop()
		end)
	end)
end
