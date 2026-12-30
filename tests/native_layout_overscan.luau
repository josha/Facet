--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type GlassBands = { width: number, height: number, top: number, left: number, bottom: number, right: number }
	local engineLib = require("./lib/native_engine")
	local cells = require("./lib/cells")
	local Compose = require("./native_layout_fixtures").Compose
	local make = require("./native_layout_fixtures").make
	local build = require("./native_layout_fixtures").build
	local child = require("./native_layout_fixtures").child
	local refusal = require("./native_layout_fixtures").refusal
	local mentions = require("./native_layout_fixtures").mentions
	local scenario = Cases.bdd(it, "native_layout::Screen::")
	local PORTRAIT = require("./native_layout_glass_fixtures").PORTRAIT
	local glassWorld = require("./native_layout_glass_fixtures").glassWorld

	it("unmounts a screen while overscan remains active", function()
		local engine, runtime, UI, fixture = make({ environment = { viewingDistance = "ten-foot" } }, {})
		local tracking = fixture.track()
		local layer = engine.new("ScreenGui")
		engine.environment.poke(layer, "AbsoluteSize", engine.types.Vector2.new(1920, 1080))
		local stop = runtime.mount(function()
			return UI.Screen { padding = 0 }
		end, layer)
		local before = #tracking.created
		stop()
		expect(#tracking.created):toBe(before)
		tracking.stop()
		runtime:dispose()
	end)

	scenario("fills its parent, pads the content by the m step and stacks vertically", function()
		local root, engine, stop = build(nil, function(UI)
			return UI.Screen "Home" { gap = "s", UI.Text { text = "A" } }
		end)
		local E = engine.types.Enum
		expect(root.Name):toBe("Home")
		expect(root.Size):toBe(engine.types.UDim2.fromScale(1, 1))
		expect(root.AutomaticSize):toBe(E.AutomaticSize.None)
		expect((root:HasTag("facet-layout"))):toBe(true)
		expect(Nodes.as(child(root, "UIPadding"), "UIPadding").PaddingTop):toBe(engine.types.UDim.new(0, 16))
		expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").FillDirection):toBe(E.FillDirection.Vertical)
		expect(Nodes.as(child(root, "UIListLayout"), "UIListLayout").Padding):toBe(engine.types.UDim.new(0, 8))
		stop()
		local bare = build(nil, function(UI)
			return UI.Screen { padding = 0 }
		end)
		expect(Nodes.as(child(bare, "UIPadding"), "UIPadding").PaddingLeft):toBe(engine.types.UDim.new(0, 0))
	end)

	scenario("draws a ground behind its content and keeps it out of the stack", function()
		local art: ImageLabel
		local root, engine, stop = build(nil, function(UI)
			art = Nodes.as(UI.Image "Backdrop" { image = "rbxassetid://1", scaleMode = "crop" }, "ImageLabel")
			return UI.Screen "Home" { ground = art, UI.Text "Title" { text = "A" } }
		end)
		local bed = Nodes.as(root:FindFirstChild("Ground", true), "Frame")
		expect(bed ~= nil):toBe(true)
		expect((bed:HasTag("facet-ground"))):toBe(true)
		expect(bed.ClipsDescendants):toBe(true)
		expect(bed.ZIndex):toBe(0)
		expect(art.Parent):toBe(bed)
		expect(art.Position):toBe(engine.types.UDim2.new())
		expect(art:FindFirstChild("GroundFill") ~= nil):toBe(true)
		expect(root:FindFirstChild("Title", true) ~= nil):toBe(true)
		stop()
		local refused = refusal(function(UI)
			return Nodes.invoke(UI.Screen, { ground = "rbxassetid://1" })
		end)
		expect((mentions(refused, "ground must be one GuiObject"))):toBe(true)
	end)

	scenario("keeps its content below the engine top bar, the background still fills", function()
		for _, ignoresInset in { true, false } do
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			local T = engine.types
			local insetTop = if ignoresInset then 58 else 36
			engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
				return T.Vector2.new(0, insetTop), T.Vector2.zero
			end)
			engine.environment.poke(gui, "TopbarInset", T.Rect.new(104, 0, 1000, 58))
			local UI = Facet.controls(runtime, { types = T, guiService = gui, services = { GuiService = gui } })
			local layer = engine.new("ScreenGui")
			layer.IgnoreGuiInset = ignoresInset
			local root: Frame
			runtime.mount(function()
				root = UI.Screen { UI.Text { text = "A" } }
				return root
			end, layer)
			engine.environment.poke(root, "AbsolutePosition", T.Vector2.new(0, if ignoresInset then -58 else 0))
			local padding = Nodes.as(child(root, "UIPadding"), "UIPadding")
			expect(padding.PaddingTop):toBe(T.UDim.new(0, 16 + 58 - insetTop - root.AbsolutePosition.Y))
			expect(padding.PaddingLeft):toBe(T.UDim.new(0, 16))
			expect(root.Size):toBe(T.UDim2.fromScale(1, 1))
			engine.environment.poke(gui, "TopbarInset", T.Rect.new(0, 0, 0, 0))
			expect(padding.PaddingTop):toBe(T.UDim.new(0, 16))
			engine.environment.poke(gui, "TopbarInset", T.Rect.new(104, 0, 1000, 58))
			engine.environment.poke(root, "AbsolutePosition", T.Vector2.new(0, 200))
			expect(padding.PaddingTop):toBe(T.UDim.new(0, 16))
			runtime:dispose()
		end
	end)

	scenario("refreshes top-bar clearance when the native inset changes without a property event", function()
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		local T = engine.types
		local inset = 30
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
			return T.Vector2.new(0, inset), T.Vector2.zero
		end)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(104, 0, 1000, 58))
		local UI = Facet.controls(runtime, {
			types = T,
			guiService = gui,
			services = {
				GuiService = gui,
				RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
			},
		})
		local root: Frame
		runtime.mount(function()
			root = UI.Screen { UI.Text { text = "Clock" } }
			return root
		end, engine.new("ScreenGui"))
		local padding = Nodes.as(child(root, "UIPadding"), "UIPadding")
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 44))
		inset = 58
		engine.heartbeat:Fire(1 / 60)
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 16))
		inset = 30
		engine.heartbeat:Fire(1 / 60)
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 44))
		runtime:dispose()
	end)

	scenario("chrome band rides the free top-bar band, and edge also drops the overscan", function()
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		local T = engine.types
		engine.environment.fakeOn(VerifyRoblox.assertInstance(gui), "GetGuiInset", function()
			return T.Vector2.new(0, 58), T.Vector2.zero
		end)
		engine.environment.fakeOn(VerifyRoblox.assertInstance(input), "GetLastInputType", function()
			return T.Enum.UserInputType.Keyboard
		end)
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(104, 0, 1000, 58))
		engine.environment.poke(gui, "ViewportDisplaySize", T.Enum.DisplaySize.Large)
		local UI = Facet.controls(runtime, {
			types = T,
			guiService = gui,
			userInputService = input,
			services = { GuiService = gui, UserInputService = input },
		})
		local layer = engine.new("ScreenGui")
		layer.IgnoreGuiInset = true
		local roots = {}
		for _, chrome in { "device", "band", "edge" } do
			runtime.mount(function()
				roots[chrome] = UI.Screen { chrome = chrome }
				return roots[chrome]
			end, layer)
			engine.environment.poke(roots[chrome], "AbsolutePosition", T.Vector2.new(0, -58))
		end
		local function top(chrome: "band" | "device" | "edge")
			return Nodes.as(child(roots[chrome], "UIPadding"), "UIPadding").PaddingTop
		end
		expect((top("device"))):toBe(T.UDim.new(60 / 1080, 24 + 58))
		expect((top("band"))):toBe(T.UDim.new(60 / 1080, 24))
		expect((top("edge"))):toBe(T.UDim.new(0, 24))
		engine.environment.poke(layer, "AbsolutePosition", T.Vector2.new(0, -58))
		local nodes: { Instance } = { layer, roots.device, roots.band }
		for _, node in nodes do
			engine.environment.poke(node, "AbsoluteSize", T.Vector2.new(1920, 1080))
		end
		expect((top("device"))):toBe(T.UDim.new(0, 24 + 60))
		expect((top("band"))):toBe(T.UDim.new(0, 24 + 60))
		engine.environment.poke(gui, "TopbarInset", T.Rect.new(104, 0, 1000, 87))
		expect((top("device"))):toBe(T.UDim.new(0, 24 + 87))
		expect((top("band"))):toBe(T.UDim.new(0, 24 + 60))
		expect(Nodes.as(child(roots.edge, "UIPadding"), "UIPadding").PaddingLeft):toBe(T.UDim.new(0, 24))
		expect((pcall(function()
			runtime.mount(function()
				return Nodes.invoke(UI.Screen, { chrome = "glass" })
			end, layer)
		end))):toBe(false)
		runtime:dispose()
	end)

	scenario("clears only the remaining overscan at each edge, including nested screens", function()
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local T = engine.types
		local margins = cells.overscan(nil)
		local distance = Compose.cell<<("automatic" | "near" | "ten-foot")?>>("ten-foot")
		local UI = Facet.controls(runtime, {
			types = T,
			environment = { viewingDistance = distance, overscanInsets = margins },
		})
		local layer = engine.new("ScreenGui")
		engine.environment.poke(layer, "AbsoluteSize", T.Vector2.new(1920, 1080))
		local nested: Instance? = nil
		local stop, root = Nodes.mount(runtime, function()
			local inner = UI.Screen { padding = 0 }
			nested = inner
			return UI.Screen { padding = 0, inner }
		end, layer, "Frame")
		engine.environment.poke(root, "AbsoluteSize", layer.AbsoluteSize)
		engine.environment.poke(VerifyRoblox.assertInstance(nested), "AbsoluteSize", T.Vector2.new(1700, 900))
		engine.environment.poke(VerifyRoblox.assertInstance(nested), "AbsolutePosition", T.Vector2.new(100, 100))
		local outer, inner =
			Nodes.as(child(root, "UIPadding"), "UIPadding"), Nodes.as(child(assert(nested), "UIPadding"), "UIPadding")
		expect(outer.PaddingTop):toBe(T.UDim.new(0, 60))
		expect(outer.PaddingLeft):toBe(T.UDim.new(0, 90))
		expect(inner.PaddingTop):toBe(T.UDim.new(0, 0))
		expect(inner.PaddingLeft):toBe(T.UDim.new(0, 0))
		engine.environment.poke(VerifyRoblox.assertInstance(nested), "AbsolutePosition", T.Vector2.new(30, 20))
		expect(inner.PaddingTop):toBe(T.UDim.new(0, 40))
		expect(inner.PaddingLeft):toBe(T.UDim.new(0, 60))
		margins:set({ top = 30, left = 40, bottom = 30, right = 40 })
		expect(inner.PaddingTop):toBe(T.UDim.new(0, 10))
		expect(inner.PaddingLeft):toBe(T.UDim.new(0, 10))
		margins:set(nil)
		distance:set("near")
		expect(outer.PaddingTop):toBe(T.UDim.new(0, 0))
		expect(inner.PaddingLeft):toBe(T.UDim.new(0, 0))
		stop()
		runtime:dispose()
	end)

	scenario("paints a surface Screen to the glass at its safe edges and keeps the content safe", function()
		local world = glassWorld(PORTRAIT, function(UI): Frame
			return UI.Screen "Shop" { surface = "surface", UI.Text { text = "Shop" } }
		end)
		local T, corner = world.T, 8
		world.poke(world.root, "AbsoluteSize", world.safe)
		local glass = Nodes.as(world.root:FindFirstChild("Glass"), "Instance")
		local backdrop = Nodes.as(world.root:FindFirstChild("Backdrop", true), "Frame")
		expect(glass:IsA("Folder")):toBe(true)
		expect((backdrop:IsDescendantOf(glass))):toBe(true)
		expect((backdrop:HasTag("facet-surface"))):toBe(true)
		expect(backdrop.ZIndex):toBe(0)
		expect(backdrop.Position):toBe(T.UDim2.fromOffset(-corner, -106 - corner))
		expect(backdrop.Size):toBe(T.UDim2.new(1, 2 * corner, 1, 106 + 34 + 2 * corner))
		local padding = Nodes.as(world.root:FindFirstChildWhichIsA("UIPadding"), "UIPadding")
		expect(padding.PaddingTop):toBe(T.UDim.new(0, 16))
		expect(padding.PaddingBottom):toBe(T.UDim.new(0, 16))
		expect(padding.PaddingLeft):toBe(T.UDim.new(0, 16))
		expect(world.layer.ClipToDeviceSafeArea):toBe(false)
		world.stop()
		expect(world.layer.ClipToDeviceSafeArea):toBe(true)
	end)

	scenario("ends the surface plate at the screen bounds away from the safe edges", function()
		local world = glassWorld(PORTRAIT, function(UI): Frame
			return UI.VStack {
				UI.Screen "Plain" { padding = 0 },
				UI.Screen "Painted" { surface = "surface" },
			}
		end)
		local T, corner = world.T, 8
		local V2 = T.Vector2
		local plain = Nodes.as(world.root:FindFirstChild("Plain"), "Frame")
		local painted = Nodes.as(world.root:FindFirstChild("Painted"), "Frame")
		world.poke(painted, "AbsolutePosition", V2.new(100, 50))
		world.poke(painted, "AbsoluteSize", V2.new(200, 300))
		local backdrop = Nodes.as(painted:FindFirstChild("Backdrop", true), "Frame")
		expect((plain:FindFirstChild("Glass"))):toBeNil()
		expect((plain:FindFirstChild("Backdrop", true))):toBeNil()
		expect(backdrop.Position):toBe(T.UDim2.fromOffset(0, 0))
		expect(backdrop.Size):toBe(T.UDim2.fromScale(1, 1))
		expect(world.layer.ClipToDeviceSafeArea):toBe(true)
		world.poke(painted, "AbsolutePosition", V2.new(0, 50))
		expect(backdrop.Position):toBe(T.UDim2.fromOffset(-corner, 0))
		expect(backdrop.Size):toBe(T.UDim2.new(1, corner, 1, 0))
		expect(world.layer.ClipToDeviceSafeArea):toBe(true)
		world.poke(painted, "AbsolutePosition", V2.new(0, 0))
		expect(backdrop.Position):toBe(T.UDim2.fromOffset(-corner, -106 - corner))
		expect(world.layer.ClipToDeviceSafeArea):toBe(false)
		world.stop()
		expect(world.layer.ClipToDeviceSafeArea):toBe(true)
		local wrong = refusal(function(UI)
			return Nodes.invoke(UI.Screen, { surface = "card" })
		end)
		expect(mentions(wrong, "surface must be surface, panel or pane")):toBe(true)
	end)

	scenario("follows a landscape cutout on either side with the surface plate", function()
		for _, side in { { left = 47, right = 0 }, { left = 0, right = 47 } } do
			local landscape: GlassBands = {
				width = 844,
				height = 390,
				top = 58,
				left = side.left,
				bottom = 21,
				right = side.right,
			}
			local world = glassWorld(landscape, function(UI): Frame
				return UI.Screen { surface = "surface", UI.Text { text = "Garage" } }
			end)
			local T, corner = world.T, 8
			world.poke(world.root, "AbsoluteSize", world.safe)
			local backdrop = Nodes.as(world.root:FindFirstChild("Backdrop", true), "Frame")
			local wide = side.left + side.right + 2 * corner
			expect(backdrop.Position):toBe(T.UDim2.fromOffset(-side.left - corner, -58 - corner))
			expect(backdrop.Size):toBe(T.UDim2.new(1, wide, 1, 58 + 21 + 2 * corner))
			local padding = Nodes.as(world.root:FindFirstChildWhichIsA("UIPadding"), "UIPadding")
			expect(padding.PaddingLeft):toBe(T.UDim.new(0, 16))
			expect(padding.PaddingRight):toBe(T.UDim.new(0, 16))
			expect(padding.PaddingTop):toBe(T.UDim.new(0, 16))
			world.stop()
		end
	end)

	scenario("shares the device clipping lease between a surface Screen and a modal", function()
		local open = Compose.cell(false)
		local world = glassWorld(PORTRAIT, function(UI): Frame
			local confirmation: Facet.AlertSpec<unknown> = {
				isPresented = open,
				title = "Buy?",
				actions = { { id = "ok", label = "OK" } },
			}
			return UI.Screen {
				surface = "surface",
				UI.Alert "Confirm"(confirmation),
			}
		end)
		local V2 = world.T.Vector2
		world.poke(world.root, "AbsoluteSize", world.safe)
		expect(world.layer.ClipToDeviceSafeArea):toBe(false)
		open:set(true)
		expect(world.layer.ClipToDeviceSafeArea):toBe(false)
		open:set(false)
		expect(world.layer.ClipToDeviceSafeArea):toBe(false)
		world.poke(world.root, "AbsolutePosition", V2.new(0, 40))
		world.poke(world.root, "AbsoluteSize", V2.new(390, 600))
		expect(world.layer.ClipToDeviceSafeArea):toBe(true)
		open:set(true)
		expect(world.layer.ClipToDeviceSafeArea):toBe(false)
		open:set(false)
		expect(world.layer.ClipToDeviceSafeArea):toBe(true)
		world.stop()
	end)
end
