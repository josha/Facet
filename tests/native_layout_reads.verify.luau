--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Lute = require("@verify/src/lute")
local Facet = require("../src")
local engines = require("./lib/native_engine")
local Navigation = require("../src/ui/navigation_types")

type Record = { id: number, label: string }
type World = {
	engine: engines.Engine,
	UI: Facet.Controls,
	Host: Facet.Host,
	Compose: Facet.ComposeModule,
	mount: (build: () -> Instance) -> Instance,
	step: (frames: number) -> (),
	stop: () -> (),
}

return function(harness: Verify.Harness)
	local test = Bdd.create(harness)
	local describe, it, expect = test.describe, test.it, test.expect

	local function live(layout: VerifyRoblox.UiLayoutOptions?): World
		local engine, bridge = engines.new({ guardLayoutReads = layout == nil, layout = layout })
		local globals = (table.clone(engine.types) :: unknown) :: { [string]: unknown }
		local services: { [string]: unknown } = {}
		local function service(name: string): unknown
			if name == "CollectionService" then
				return nil
			end
			if not services[name] then
				services[name] = engine.new(name)
			end
			return services[name]
		end
		globals.game = {
			GetService = function(_self: unknown, name: string): unknown
				return service(name)
			end,
		}
		local loaded = Lute.loader.new({ globals = globals }).require("src") :: Facet.Facet
		local gui = VerifyRoblox.assertInstance(service("GuiService"))
		engine.environment.fakeOn(gui, "GetInsetArea", function()
			return engine.types.Rect.new(0, 0, 1280, 720)
		end)
		local input = VerifyRoblox.assertInstance(service("UserInputService"))
		for _, method in { "GetNavigationGamepads", "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState" } do
			engine.environment.fakeOn(input, method, function()
				return {}
			end)
		end
		local frames = { Heartbeat = engine.heartbeat, PreRender = engine.heartbeat }
		local runtime = loaded.Roblox.createRuntime(engine)
		local UI = loaded.controls(runtime, {
			types = engine.types,
			services = {
				GuiService = (gui :: unknown) :: GuiService,
				UserInputService = (input :: unknown) :: UserInputService,
				RunService = (frames :: unknown) :: RunService,
			},
		})
		local stops: { () -> () } = {}
		return {
			engine = engine,
			UI = UI,
			Host = loaded.host(runtime),
			Compose = loaded.Compose,
			mount = function(build: () -> Instance): Instance
				local stop, mounted = Nodes.mount(runtime, build, engine.new("Folder"), "GuiBase2d")
				table.insert(stops, stop)
				local root = (mounted :: unknown) :: Instance
				for _, node in root:GetDescendants() do
					if node:IsA("ScrollingFrame") then
						local scroller = VerifyRoblox.assertInstance(node)
						engine.environment.fakeOn(scroller, "GetScrollVelocity", function()
							return engine.types.Vector2.zero
						end)
						engine.environment.fakeOn(scroller, "ResetScrollVelocity", function() end)
					end
				end
				return root
			end,
			step = function(count: number)
				for _ = 1, count do
					local geometry = bridge.layout
					if geometry then
						geometry.step()
					end
					engine.heartbeat:Fire(1 / 60)
				end
			end,
			stop = function()
				for _, stop in stops do
					stop()
				end
				runtime:dispose()
				bridge.close()
			end,
		}
	end

	local function resize(world: World, root: Instance, pass: number)
		local V2 = world.engine.types.Vector2
		local poke = world.engine.environment.poke
		local nodes = root:GetDescendants()
		table.insert(nodes, 1, root)
		for index, node in nodes do
			local target = VerifyRoblox.assertInstance(node)
			local across, down = 160 + 9 * pass + index % 7, 24 + 3 * pass + index % 5
			if node:IsA("GuiBase2d") then
				poke(target, "AbsoluteSize", V2.new(across, down))
				poke(target, "AbsolutePosition", V2.new(index + pass, 2 * index + pass))
			end
			if node:IsA("ScrollingFrame") then
				poke(target, "AbsoluteWindowSize", V2.new(across, 4 * down))
				poke(target, "AbsoluteCanvasSize", V2.new(across, 12 * down))
			end
			if node:IsA("UIGridStyleLayout") then
				poke(target, "AbsoluteContentSize", V2.new(across, 6 * down))
			end
			if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
				poke(target, "TextBounds", V2.new(across // 2, down // 2))
			end
		end
	end

	local function shake(world: World, root: Instance)
		for pass = 1, 12 do
			resize(world, root, pass)
			if pass % 3 == 0 then
				world.step(1)
			end
		end
		world.step(8)
	end

	for _, flash in { false, true } do
		harness:case(`end-aligned hug content in a fixed slot stays still (Flash = {flash})`, {
			id = `native_layout_reads::ZStack::end-aligned hug in a fixed slot, Flash = {flash}`,
			run = function(t)
				local roots: { VerifyRoblox.Instance } = {}
				local world = live({
					roots = function()
						return roots
					end,
					viewport = function()
						return { X = 400, Y = 100 }
					end,
				})
				t:defer(world.stop)
				local UI, Host = world.UI, world.Host
				local visible = world.Compose.cell(true)
				local size = world.engine.types.UDim2.fromOffset
				local dotSize = world.Compose.cell(size(25, 12))
				local zoom = world.Compose.cell(1)
				local screen = world.mount(function()
					local mark = UI.ZStack "Mark" {
						width = "hug",
						height = "hug",
						alignH = "end",
						Visible = visible,
						UI.Badge "Badge" { label = "A", Size = size(42, 20) },
						Host.Frame "Dot" {
							Size = dotSize,
							Host.UIScale { Scale = 0.5 },
						},
						Host.UIScale { Scale = zoom },
					}
					return Host.ScreenGui {
						UI.HStack {
							width = "fill",
							height = 48,
							distribute = "end",
							UI.ZStack "Slot" {
								width = 160,
								height = 48,
								alignH = "end",
								mark,
								if flash then UI.Flash { target = mark, progress = 0 } else nil,
							},
						},
					}
				end)
				table.insert(roots, VerifyRoblox.assertInstance(screen))
				local mark = assert(screen:FindFirstChild("Mark", true))
				local badge = assert(mark:FindFirstChild("Badge"))
				local dot = assert(mark:FindFirstChild("Dot"))
				assert(mark:IsA("Frame") and badge:IsA("TextLabel") and dot:IsA("Frame"))
				for _, scale in { 1, 3 } do
					zoom:set(scale)
					for _, width in { 25, 97 } do
						dotSize:set(size(width, 12))
						world.step(1)
						local markX, badgeX, dotX =
							mark.AbsolutePosition.X, badge.AbsolutePosition.X, dot.AbsolutePosition.X
						t:expect(markX + mark.AbsoluteSize.X):toBe(400)
						t:expect(badge.AbsoluteSize.X):toBe(42 * scale)
						t:expect(dot.AbsoluteSize.X):toBe(width * scale / 2)
						t:expect(math.abs(badgeX + badge.AbsoluteSize.X - 400) <= scale / 2):toBe(true)
						t:expect(math.abs(dotX + dot.AbsoluteSize.X - 400) <= scale / 2):toBe(true)
						for _, shown in { true, false, true } do
							visible:set(shown)
							for _ = 1, 6 do
								world.step(1)
								t:expect(mark.AbsolutePosition.X):toBe(markX)
								t:expect(badge.AbsolutePosition.X):toBe(badgeX)
								t:expect(dot.AbsolutePosition.X):toBe(dotX)
							end
						end
					end
				end
			end,
		})
	end

	describe("layout change signals", function()
		it("a truncated caption that reports TextFits false while its bounds fit reflows once, not every frame", {
			id = "native_layout_reads::a truncated caption that reports TextFits false while its bounds fit reflows once, not every frame",
			run = function()
				local world = live()
				local V2 = world.engine.types.Vector2
				local E = world.engine.types.Enum
				local label: TextLabel
				world.mount(function()
					label = world.UI.Text "Title" {
						text = "Alpha",
						AutomaticSize = E.AutomaticSize.XY,
						TextTruncate = E.TextTruncate.AtEnd,
					} :: TextLabel
					return label
				end)
				local target = VerifyRoblox.assertInstance(label)
				local toggles = 0
				local poke = world.engine.environment.poke
				poke(target, "TextFits", false)
				poke(target, "TextBounds", V2.new(32, 18))
				poke(target, "AbsoluteSize", V2.new(34, 18))
				label:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
					toggles += 1
					if label.AutomaticSize == E.AutomaticSize.None then
						poke(target, "AbsoluteSize", V2.new(0, 0))
					else
						poke(target, "AbsoluteSize", V2.new(34, 18))
					end
				end)
				world.step(60)
				expect(toggles <= 8):toBe(true)
				world.stop()
			end,
		})

		it("the guard records a layout read inside a layout change handler", {
			id = "native_layout_reads::layout change signals::the guard records a layout read inside a layout change handler",
			run = function()
				local engine = engines.new({ guardLayoutReads = true })
				local frame = engine.new("Frame")
				local seen: Vector2? = nil
				local connection = frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					seen = frame.AbsoluteSize
				end)
				engine.environment.poke(
					VerifyRoblox.assertInstance(frame),
					"AbsoluteSize",
					engine.types.Vector2.new(40, 20)
				)
				connection:Disconnect()
				expect(seen):toEqual(engine.types.Vector2.new(40, 20))
				expect(#engine.layoutReadsInChange()):toBe(1)
				local _ = frame.AbsoluteSize
				expect(#engine.layoutReadsInChange()):toBe(1)
			end,
		})
		it("a filled one-line text fits its room after the layout settles", {
			id = "native_layout_reads::layout change signals::a filled one-line text fits its room after the layout settles",
			run = function()
				local world = live()
				local UI = world.UI
				local V2 = world.engine.types.Vector2
				local poke = world.engine.environment.poke
				local root = world.mount(function(): Instance
					return UI.VStack { width = 80, UI.Text "Caption" { text = "Ready to race", textSize = 15 } }
				end)
				local label = VerifyRoblox.assertInstance(assert(root:FindFirstChild("Caption")))
				local function settle(size: Vector2, bounds: Vector2, fits: boolean, text: string?)
					if text then
						poke(label, "Text", text)
					end
					poke(label, "AbsoluteSize", size)
					poke(label, "TextBounds", bounds)
					poke(label, "TextFits", fits)
					world.step(1)
				end
				local function width(): number
					return math.round(((label :: unknown) :: TextLabel).Size.X.Scale * 100)
				end
				local function scale(): number
					local fit = Nodes.as(((label :: unknown) :: Instance):FindFirstChild("TextFit"), "UIScale")
					return if fit ~= nil and fit:IsA("UIScale") then fit.Scale else 1
				end
				settle(V2.new(80, 15), V2.new(100, 15), false)
				local shrunk, wide = scale(), width()
				settle(V2.new(80, 12), V2.new(80, 12), true)
				local held = scale()
				settle(V2.new(80, 12), V2.new(48, 9), true, "Ready")
				expect({
					shrunk = math.round(shrunk * 100),
					wide = wide,
					held = math.round(held * 100),
					grown = scale(),
					restored = width(),
				}):toEqual({ shrunk = 80, wide = 125, held = 80, grown = 1, restored = 100 })
				expect(world.engine.layoutReadsInChange()):toEqual({})
				world.stop()
			end,
		})
		it("a measured collection resized quickly reads layout only after the change", {
			id = "native_layout_reads::layout change signals::a measured collection resized quickly reads layout only after the change",
			run = function()
				local world = live()
				local UI = world.UI
				local records: { Record } = {}
				for index = 1, 30 do
					records[index] = { id = index, label = `Row {index}` }
				end
				local list = world.mount(function(): Instance
					return UI.VirtualList {
						from = records,
						key = "id",
						itemSize = 24,
						measure = true,
						render = function(current: Facet.ReadOnlyValue<Record>): GuiObject
							return UI.Text {
								text = function(use: Facet.Use): string
									return use(current).label
								end,
							}
						end,
					}
				end)
				shake(world, list)
				expect(world.engine.layoutReadsInChange()):toEqual({})
				world.stop()
			end,
		})
		it("tab, button and navigation chrome read layout only after the change", {
			id = "native_layout_reads::layout change signals::tab, button and navigation chrome read layout only after the change",
			run = function()
				local world = live()
				local UI, Host, Compose = world.UI, world.Host, world.Compose
				local screen = world.mount(function(): Instance
					return Host.ScreenGui {
						UI.TabView {
							selection = Compose.cell("one"),
							tabs = {
								{
									id = "one",
									label = "One",
									glyph = function()
										return Host.Frame {}
									end,
									badge = "9",
									content = UI.Text { text = "Body" },
								},
								{ id = "two", label = "Two", content = UI.Text { text = "Other" } },
							},
						},
						UI.Button { label = "Continue to checkout", compactLabel = "Continue" },
						UI.NavigationStack {
							path = Compose.cell({} :: { Navigation.NavigationEntry<unknown> }),
							root = {
								title = "Recipe book",
								content = function(): GuiBase2d
									return Host.Frame {}
								end,
							},
							destinations = {},
						},
					}
				end)
				shake(world, screen)
				expect(world.engine.layoutReadsInChange()):toEqual({})
				world.stop()
			end,
		})
	end)
end
