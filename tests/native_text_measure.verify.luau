--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local context = require("../src/ui/context")
local measure = require("../src/ui/text_measure")
local sizeFloor = require("../src/ui/size_floor")
local engineLib = require("./lib/native_engine")
local Shared = require("../src/ui/types")
local ComposeTypes = require("../src/vendor/compose/src/core")
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

return function(harness: Verify.Harness)
	harness:case("fixed and width-filled text use one change listener without measurement resources", function(t)
		local engine, bridge = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service: TextService = engine.new("TextService")
		local calls = 0
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			calls += 1
			return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
		end)
		local UI = Facet.controls(runtime, { types = engine.types, services = { TextService = service } })
		local text = Facet.Compose.cell("Ready")
		local labels: { GuiObject } = {}
		local requests = 0
		local observer = bridge.observe(function(event: VerifyRoblox.EnvironmentEvent)
			if event.operation == "create" and event.object.ClassName == "GetTextBoundsParams" then
				requests += 1
			end
		end)
		t:defer(function()
			observer:Disconnect()
		end)
		local stop = runtime.mount(function()
			local Host = runtime.constructors
			labels = {
				UI.Text { text = text, AutomaticSize = engine.types.Enum.AutomaticSize.None },
				UI.Text { text = text },
			}
			return Host.Frame { Size = engine.types.UDim2.fromOffset(320, 100), table.unpack(labels) }
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end)
		for _, words in { "Ready", "A longer localized caption", "9" } do
			text:set(words)
			for _, label in labels do
				assert(label:IsA("TextLabel"))
				t:expect(label.Text):toBe(words)
				t:expect(bridge.environment.connectionsOfInstance(VerifyRoblox.assertInstance(label))):toBe(1)
				t:expect(label:FindFirstChild("TextBoundsFloor")):toBeNil()
			end
		end
		for _, label in labels do
			assert(label:IsA("TextLabel"))
			label.TextSize = 24
			t:expect(bridge.environment.connectionsOfInstance(VerifyRoblox.assertInstance(label))):toBe(1)
			t:expect(label:FindFirstChild("TextBoundsFloor")):toBeNil()
		end
		t:expect(calls):toBe(0)
		t:expect(requests):toBe(0)
	end)
	harness:case("text requests reuse idle metric shapes and isolate concurrent measurements", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local ctx = context(Facet.Compose, runtime, { types = engine.types })
		local target = engine.new("ScreenGui")
		local before = engine.census().live
		local stop = runtime.mount(function()
			local Host = runtime.constructors
			local prepare = measure.prepare(ctx)
			local face = engine.types.Font.new("rbxasset://fonts/families/SourceSansPro.json")
			local first, finishFirst = prepare("First", false, face, 16, 0)
			local second, finishSecond = prepare("Second", false, face, 16, 80)
			t:expect(first == second):toBe(false)
			t:expect(first.Text):toBe("First")
			t:expect(second.Text):toBe("Second")
			finishFirst()
			local reused, finishReused = prepare("Third", false, face, 16, 120)
			t:expect(reused == first):toBe(true)
			t:expect(reused.Text):toBe("Third")
			t:expect(reused.Width):toBe(120)
			t:expect(second.Text):toBe("Second")
			t:expect(second.Width):toBe(80)
			finishReused()
			finishSecond()
			return Host.Frame {}
		end, target)
		stop()
		t:expect(engine.census().live):toBe(before)
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("wrapped text in a parent that hugs takes the width of its line up to a measure", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service: TextService = engine.new("TextService")
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
		end)
		local UI = Facet.controls(runtime, { types = engine.types, services = { TextService = service } })
		local E, D2 = engine.types.Enum, engine.types.UDim2
		local words = Facet.Compose.cell("Ready")
		local loose: GuiObject? = nil
		local held: GuiObject? = nil
		local stop = runtime.mount(function()
			local Host = runtime.constructors
			local first = UI.Text { text = words, wrap = true }
			local second = UI.Text { text = words, wrap = true }
			loose, held = first, second
			return Host.Frame {
				Size = D2.fromOffset(600, 400),
				Host.Frame { AutomaticSize = E.AutomaticSize.XY, first },
				Host.Frame { Size = D2.fromOffset(200, 0), AutomaticSize = E.AutomaticSize.Y, second },
			}
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end)
		local node, other = assert(loose), assert(held)
		assert(node:IsA("TextLabel"))
		t:expect(node.Size):toEqual(D2.fromOffset(math.min(5 * node.TextSize + 1, 320), 0))
		t:expect(node.AutomaticSize):toBe(E.AutomaticSize.Y)
		t:expect(other.Size):toEqual(D2.fromScale(1, 0))
		t:expect(other.AutomaticSize):toBe(E.AutomaticSize.Y)
		words:set("A caption that is far too long to stay on one line of a small plate")
		t:expect(node.Size):toEqual(D2.fromOffset(320, 0))
		t:expect(node.AutomaticSize):toBe(E.AutomaticSize.Y)
		t:expect(other.Size):toEqual(D2.fromScale(1, 0))
	end)
	harness:case(
		"a row that fills inside a parent that hugs gives its filling part the width of its content",
		function(t)
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local service: TextService = engine.new("TextService")
			engine.environment.fake(
				"TextService.GetTextBoundsAsync",
				function(_self: unknown, params: GetTextBoundsParams)
					return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
				end
			)
			local UI = Facet.controls(runtime, { types = engine.types, services = { TextService = service } })
			local E, D2, V2 = engine.types.Enum, engine.types.UDim2, engine.types.Vector2
			local words = Facet.Compose.cell("Pulse")
			local stretch = Facet.Compose.cell("start" :: "start" | "stretch")
			local root: GuiObject? = nil
			local stop = runtime.mount(function()
				local Host = runtime.constructors
				local list = UI.VStack "List" {
					width = "fill",
					align = stretch,
					UI.Button "Record" {
						onActivate = function() end,
						UI.HStack "Line" {
							width = "fill",
							gap = 0,
							Host.Frame "Thumb" { Size = D2.fromOffset(90, 40) },
							UI.VStack "Facts" { UI.fill(), UI.Text "Name" { text = words, wrap = true } },
						},
					},
				}
				root = list
				return Host.Frame "Bound" { Size = D2.fromOffset(480, 400), list }
			end, engine.new("ScreenGui"))
			t:defer(function()
				stop()
				runtime:dispose()
				t:expect(engine.census().connections):toBe(0)
			end)
			local bound = assert(root)
			local function part(name: string): GuiObject
				local found = Nodes.as(bound:FindFirstChild(name, true), "GuiObject")
				assert(found and found:IsA("GuiObject"))
				return found
			end
			local function floor(): number
				local lift = Nodes.as(part("Facts"):FindFirstChild("Lift"), "UISizeConstraint")
				return if lift and lift:IsA("UISizeConstraint") then lift.MinSize.X else 0
			end
			local function room(width: number)
				engine.environment.poke(VerifyRoblox.assertInstance(bound), "AbsoluteSize", V2.new(width, 400))
			end
			local name = part("Name")
			assert(name:IsA("TextLabel"))
			local pad = part("Record"):FindFirstChildWhichIsA("UIPadding")
			local sides = if pad then pad.PaddingLeft.Offset + pad.PaddingRight.Offset else 0
			local line = assert(part("Line"):FindFirstChildWhichIsA("UIListLayout"))
			engine.environment.poke(VerifyRoblox.assertInstance(part("Thumb")), "AbsoluteSize", V2.new(90, 40))
			room(480)
			t:expect(floor()):toBe(5 * name.TextSize + 1)
			words:set("A caption that is far too long to stay on one line of a small plate")
			t:expect(floor()):toBe(320)
			room(300)
			t:expect(floor()):toBe(300 - sides - 90)
			t:expect(line ~= nil and line.Wraps):toBe(false)
			stretch:set("stretch")
			engine.environment.poke(VerifyRoblox.assertInstance(part("Line")), "AbsoluteSize", V2.new(300 - sides, 40))
			t:expect(floor()):toBe(0)
			t:expect(part("Facts").AutomaticSize):toBe(E.AutomaticSize.Y)
		end
	)
	harness:case("deferred text floors keep their owner across nested callback threads", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service: TextService = engine.new("TextService")
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
		end)
		local ctx = context(Facet.Compose, runtime, { types = engine.types, services = { TextService = service } })
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			local Host = (runtime.constructors :: unknown) :: RobloxHost
			local node = Host.TextLabel {
				Text = "Owned 100",
				TextSize = 16,
				TextWrapped = true,
				AutomaticSize = engine.types.Enum.AutomaticSize.XY,
			}
			label = node
			ctx.textLayout(node, nil, nil, true)
			return node
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end)
		local node = assert(label)
		node.TextWrapped = false
		t:expect(node:FindFirstChild("TextBoundsFloor")):toBeNil()
		local outer = coroutine.create(function()
			Facet.Compose.withRootOwner(function()
				local inner = coroutine.create(function()
					Facet.Compose.withRootOwner(function()
						local callback = coroutine.create(function()
							node.Text = "Owned 102"
						end)
						assert(coroutine.resume(callback))
					end, runtime.reactor)
				end)
				assert(coroutine.resume(inner))
			end, runtime.reactor)
		end)
		assert(coroutine.resume(outer))
		local floor = assert(node:FindFirstChild("TextBoundsFloor"))
		assert(floor:IsA("UISizeConstraint"))
		t:expect(floor.MinSize.X):toBe(144)
		t:expect(engine.environment.errors):toEqual({})
	end)
	harness:case("badges defer static measurement and retain yielding equal-length widths and padding", function(t)
		local engine = engineLib.new()
		local environment: { [string]: unknown } = assert(getmetatable(getfenv(0))).__index
		local originalTask = environment.task
		environment.task = engine.environment.task
		t:defer(function()
			environment.task = originalTask
		end)
		local function finish()
			engine.environment.step(0)
			engine.environment.step(0)
		end
		local runtime = Facet.Roblox.createRuntime(engine)
		local service: TextService = engine.new("TextService")
		local calls = 0
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			calls += 1
			engine.environment.task.wait()
			local _, narrow = string.gsub(params.Text, "1", "")
			return engine.types.Vector2.new((#params.Text - narrow / 2) * params.Size, params.Size)
		end)
		local config: Shared.Config = { types = engine.types, services = { TextService = service } }
		local UI = Facet.controls(runtime, config)
		local caption = Facet.Compose.cell("9999")
		local label: GuiObject? = nil
		local stop = runtime.mount(function()
			label = UI.Badge { label = caption, TextSize = 16 }
			return label
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
		end)
		local node = assert(label)
		t:expect(node:FindFirstChild("TextBoundsFloor")):toBeNil()
		t:expect(calls):toBe(0)
		caption:set("1111")
		t:expect(measure.pending(node)):toBe(true)
		finish()
		t:expect(engine.environment.errors):toEqual({})
		local floor = assert(node:FindFirstChild("TextBoundsFloor"))
		assert(floor:IsA("UISizeConstraint"))
		t:expect(floor.MinSize.X):toBe(64)
		t:expect(floor.MaxSize.X):toBe(64)
		t:expect(measure.pending(node)):toBe(false)
		local padding = assert(node:FindFirstChildWhichIsA("UIPadding"))
		padding.PaddingLeft = engine.types.UDim.new(0, 12)
		t:expect(floor.MinSize.X):toBe(76)
		caption:set("8888")
		caption:set("1")
		finish()
		t:expect(floor.MinSize.X):toBe(20)
		caption:set("99999")
		t:expect(measure.pending(node)):toBe(true)
		stop()
		runtime:dispose()
		t:expect(measure.pending(node)):toBe(false)
		t:expect(engine.environment.scheduler.pending()):toBe(0)
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("stable badge floors include changing native padding without clipping", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local label: TextLabel? = nil
		local inset: UIPadding? = nil
		local stop = runtime.mount(function()
			local Host = Facet.host(runtime)
			local node = Host.TextLabel {
				Text = "88888",
				TextSize = 16,
				Size = engine.types.UDim2.fromOffset(0, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.XY,
			}
			label = node
			ctx.textLayout(node, true, true)
			inset = Host.UIPadding {
				PaddingLeft = engine.types.UDim.new(0, 8),
				PaddingRight = engine.types.UDim.new(0, 8),
				PaddingTop = engine.types.UDim.new(0, 3),
				PaddingBottom = engine.types.UDim.new(0, 3),
			}
			assert(inset).Parent = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		local floor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(96, 22))
		node.Text = "12345"
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(96, 22))
		assert(inset).PaddingLeft = engine.types.UDim.new(0, 12)
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(100, 22))
		assert(inset).Parent = nil
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(80, 16))
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case(
		"mounted readout floors hold their widest value until the length changes and reset with font metrics",
		function(t)
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local service = {
				GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
					local _, narrow = string.gsub(params.Text, "1", "")
					return engine.types.Vector2.new((#params.Text - narrow / 2) * params.Size, params.Size)
				end,
			}
			local ctx = context(
				Facet.Compose,
				runtime,
				{
					types = engine.types,
					services = { TextService = (service :: unknown) :: TextService },
				} :: Shared.Config
			)
			local label: TextLabel? = nil
			local function mount()
				return runtime.mount(function()
					label = ctx.text(
						{ Text = "1000", TextSize = 16, AutomaticSize = engine.types.Enum.AutomaticSize.XY },
						true
					)
					return label
				end, engine.new("ScreenGui"))
			end
			local stop = mount()
			local node = assert(label)
			t:expect(node:FindFirstChild("TextBoundsFloor")):toBeNil()
			local floor: UISizeConstraint
			for _, sample in
				{ { text = "1111", width = 56 }, { text = "9999", width = 64 }, { text = "1011", width = 64 } }
			do
				node.Text = sample.text
				floor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
				t:expect(floor.MinSize.X):toBe(sample.width)
				t:expect(floor.MaxSize.X):toBe(sample.width)
			end
			node.Text = "9"
			t:expect(floor.MinSize.X):toBe(16)
			node.Text = "10000"
			t:expect(floor.MinSize.X):toBe(72)
			node.Text = "11111"
			t:expect(floor.MinSize.X):toBe(72)
			node.Text = "1"
			t:expect(floor.MinSize.X):toBe(8)
			node.TextSize = 12
			t:expect(floor.MinSize.X):toBe(6)
			node.TextWrapped = true
			node.Text = "xx"
			t:expect(floor.MinSize.X):toBe(0)
			node.TextWrapped = false
			t:expect(floor.MinSize.X):toBe(24)
			stop()
			stop = mount()
			t:expect(assert(label):FindFirstChild("TextBoundsFloor")):toBeNil()
			assert(label).Text = "1001"
			t:expect((assert(assert(label):FindFirstChild("TextBoundsFloor")) :: UISizeConstraint).MinSize.X):toBe(56)
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end
	)
	harness:case("native metric floors do not schedule a reflow for each live readout", function(t)
		local engine = engineLib.new({
			getStyled = function(node: Instance, property: string): unknown
				return if property == "TextSize" then 24 else Nodes.double(node)[property]
			end,
		})
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = {
					TextService = (service :: unknown) :: TextService,
					RunService = ({ Heartbeat = engine.heartbeat } :: unknown) :: RunService,
				},
			} :: Shared.Config
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			label = ctx.text { Text = "Coins 100", TextSize = 16, AutomaticSize = engine.types.Enum.AutomaticSize.XY }
			return label
		end, engine.new("ScreenGui"))
		engine.heartbeat:Fire(1 / 60)
		local node = assert(label)
		local initialFloor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
		t:expect(initialFloor.MinSize.X):toBe(216)
		t:expect(initialFloor.MaxSize.X):toBe(216)
		local writes = 0
		local connection = engine.onWrite(function(target: Instance, property: string, _value: unknown)
			if target == node and property == "AutomaticSize" then
				writes += 1
			end
		end)
		node.Text = "Coins 101"
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(216, 24))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(9000, 999))
		engine.heartbeat:Fire(1 / 60)
		t:expect(writes):toBe(0)
		t:expect((assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint).MinSize.X):toBe(216)
		local Host = Facet.host(runtime)
		local stopOverride = runtime.mount(function()
			return Host.UISizeConstraint { Name = "Authored" }
		end, node)
		writes = 0
		node.Text = "Coins 102"
		engine.heartbeat:Fire(1 / 60)
		t:expect(writes):toBe(2)
		stopOverride()
		connection:Disconnect()
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("text updates retain the measured floor until replacement metrics arrive", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(80, if params.Width > 0 then 32 else 16)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local labels: { TextLabel } = {}
		local stop = runtime.mount(function()
			local Host = Facet.host(runtime)
			for _, wrapped in { false, true } do
				local label = ctx.text {
					Text = "Coins 100",
					TextWrapped = wrapped,
					TextSize = 16,
					Size = engine.types.UDim2.fromOffset(if wrapped then 120 else 0, 0),
					AutomaticSize = if wrapped
						then engine.types.Enum.AutomaticSize.Y
						else engine.types.Enum.AutomaticSize.XY,
				}
				engine.environment.poke(
					VerifyRoblox.assertInstance(label),
					"AbsoluteSize",
					engine.types.Vector2.new(120, 32)
				)
				table.insert(labels, label)
			end
			return Host.Frame { table.unpack(labels) }
		end, engine.new("ScreenGui"))
		for _, label in labels do
			label.Text = "Coins 102"
		end
		local writes = 0
		local connection = engine.onWrite(function(node: Instance, property: string, _value: unknown)
			if node.Name == "TextBoundsFloor" and (property == "MinSize" or property == "MaxSize") then
				writes += 1
			end
		end)
		for _, label in labels do
			label.Text = "Coins 101"
		end
		t:expect(writes == 0):toBeTrueWith(`equal-length replacements made {writes} floor writes`)
		connection:Disconnect()
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("wrapped glyph floors use native width and preserve fractional heights", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local height = 47.2
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(80, if params.Width > 0 then height else 16)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local observeSize = ctx.observe.AbsoluteSize
		local stale = Facet.Compose.cell(engine.types.Vector2.zero)
		ctx.observe.AbsoluteSize = function(node: GuiBase2d)
			return if node.Name == "WrappedCaption" then stale else observeSize(node)
		end
		local mounted: TextLabel? = nil
		local stop = runtime.mount(function()
			local node = ctx.text {
				Name = "WrappedCaption",
				Text = "Wrapped caption",
				TextSize = 16,
				TextWrapped = true,
				Size = engine.types.UDim2.fromOffset(120, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
			}
			mounted = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(mounted)
		engine.environment.poke(
			VerifyRoblox.assertInstance(node),
			"AbsoluteSize",
			engine.types.Vector2.new(120, height)
		)
		local floor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
		t:expect(floor.MinSize.Y):toBe(engine.types.Vector2.new(0, height).Y)
		height = 19.2
		node.Text = "Short"
		t:expect(floor.MinSize.Y):toBe(engine.types.Vector2.new(0, height).Y)
		t:expect(stale:peek()):toBe(engine.types.Vector2.zero)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("wrapped text and width share a frame before publishing a height floor", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local words = Facet.Compose.cell("Small")
		local size = Facet.Compose.cell(engine.types.Vector2.new(80, 18))
		local observe = runtime.observe
		runtime.observe = function(node, property, options): Facet.ReadOnlyValue<unknown>
			if (node :: Instance).Name == "Wallet" then
				if property == "Text" then
					return words
				elseif property == "AbsoluteSize" then
					return size
				end
			end
			return observe(node, property, options)
		end
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				local width = if params.Text == "Small" then 80 else 96
				return engine.types.Vector2.new(width, if params.Width > 0 and params.Width < width then 40 else 18)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			local node = ctx.text {
				Name = "Wallet",
				Text = "Small",
				TextWrapped = true,
				AutomaticSize = engine.types.Enum.AutomaticSize.XY,
			}
			label = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		local floor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
		local tall = 0
		engine.onWrite(function(target, property, value)
			if target == floor and property == "MinSize" and typeof(value) == "Vector2" and value.Y == 40 then
				tall += 1
			end
		end)
		node.Text = "Larger"
		t:expect(floor.MinSize.Y):toBe(18)
		runtime:batch(function()
			words:set("Larger")
			size:set(engine.types.Vector2.new(96, 18))
		end)
		t:expect(tall):toBe(0)
		t:expect(floor.MinSize.Y):toBe(18)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("text readiness retains every outstanding measurement", function(t)
		local engine = engineLib.new()
		local label = engine.new("TextLabel")
		local first, second = measure.hold(label), measure.hold(label)
		t:expect(measure.pending(label)):toBe(true)
		first()
		first()
		t:expect(measure.pending(label)):toBe(true)
		second()
		t:expect(measure.pending(label)):toBe(false)
	end)
	harness:case("glyph constraints use font metrics while rendered bounds lag, with no unit probe", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			local node = ctx.text { Text = "Saved", TextSize = 16, AutomaticSize = engine.types.Enum.AutomaticSize.XY }
			label = node
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		t:expect(node:FindFirstChild("TextBoundsFloor")):toBeNil()
		node.Text = "Saved!"
		node.Text = "Saved"
		local floor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
		t:expect(node:FindFirstChild("TextBoundsUnit")):toBeNil()
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(80, 16))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(9000, 999))
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(80, 16))
		t:expect(floor.MaxSize):toEqual(engine.types.Vector2.new(80, 16))
		node.TextSize = 24
		t:expect(floor.MinSize):toEqual(engine.types.Vector2.new(120, 24))
		node.LineHeight = 1.5
		t:expect(floor.MaxSize.Y):toBe(math.huge)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)
	harness:case("wrapped line spacing rounds its native height floor up", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				return engine.types.Vector2.new(219, if params.Width > 0 then 360 else 36)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local label: TextLabel? = nil
		local stop = runtime.mount(function()
			label = ctx.text {
				Text = "Wrapped body copy",
				TextSize = 36,
				LineHeight = 1.45,
				TextWrapped = true,
				Size = engine.types.UDim2.new(1, 0, 0, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
			}
			return label
		end, engine.new("ScreenGui"))
		local node = assert(label)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(228, 20))
		local floor = assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint
		t:expect(floor.MinSize.Y):toBe(506)
		stop()
		runtime:dispose()
		t:expect(engine.census().connections):toBe(0)
	end)

	harness:case("wrapped text height is pending until its native measurement completes", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local calls, blocked = 0, 0
		local label: TextLabel? = nil
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				if params.Width == 0 then
					return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
				end
				calls += 1
				if label and measure.pending(label) then
					blocked += 1
				end
				t:expect(params.Width > 0):toBe(true)
				return engine.types.Vector2.new(90, 144)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local stop = runtime.mount(function()
			label = ctx.text {
				Text = "Wrapped body copy",
				TextWrapped = true,
				Size = engine.types.UDim2.new(1, 0, 0, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
			}
			return label
		end, engine.new("ScreenGui"))
		local node = assert(label)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextFits", false)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 20))
		t:expect(calls > 0):toBe(true)
		t:expect(blocked):toBe(calls)
		t:expect(measure.pending(node)):toBe(false)
		t:expect(node.TextFits):toBe(false)
		t:expect((assert(node:FindFirstChild("TextBoundsFloor")) :: UISizeConstraint).MinSize.Y):toBe(144)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 144))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextFits", true)
		t:expect(measure.pending(node)):toBe(false)
		stop()
		runtime:dispose()
	end)

	harness:case("completed wrapped measurements stay complete through native fit and geometry changes", function(t)
		local engine = engineLib.new()
		local node = engine.new("TextLabel")
		node.Text = "Saved"
		node.TextWrapped = true
		node.AutomaticSize = engine.types.Enum.AutomaticSize.Y
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextFits", false)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(90, 14))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 14))
		t:expect(measure.pending(node)):toBe(false)
		local floor = engine.new("UISizeConstraint")
		floor.Name = "TextBoundsFloor"
		floor.MinSize = engine.types.Vector2.new(0, 14)
		floor.Parent = node
		t:expect(measure.pending(node)):toBe(false)
		local release = measure.hold(node)
		t:expect(measure.pending(node)):toBe(true)
		release()
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(100, 13))
		t:expect(measure.pending(node)):toBe(false)
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(80, 14))
		t:expect(measure.pending(node)):toBe(false)
		local unit = engine.new("Frame")
		unit.Name = "TextBoundsUnit"
		engine.environment.poke(VerifyRoblox.assertInstance(unit), "AbsoluteSize", engine.types.Vector2.new(200, 2))
		unit.Parent = node
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(180, 28))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(200, 28))
		t:expect(measure.pending(node)):toBe(false)
		floor.MinSize = engine.types.Vector2.new(0, 28)
		t:expect(measure.pending(node)):toBe(false)
		t:expect(node.TextFits):toBe(false)
	end)
	harness:case("natural text metrics use native font inputs and ignore rendered geometry", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local calls, blocked = 0, 0
		local label: TextLabel? = nil
		local service = {
			GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
				calls += 1
				if label and measure.pending(label) then
					blocked += 1
				end
				t:expect(params.Width):toBe(0)
				return engine.types.Vector2.new(#params.Text * params.Size, params.Size)
			end,
		}
		local ctx = context(
			Facet.Compose,
			runtime,
			{
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			} :: Shared.Config
		)
		local result: ComposeTypes.ReadOnlyValue<Vector2>? = nil
		local stop = runtime.mount(function()
			local Host = Facet.host(runtime)
			local node = Host.TextLabel { Text = "Saved", TextSize = 16 }
			label = node
			result = measure.natural(ctx, node)
			t:expect(measure.natural(ctx, node)):toBe(result)
			return node
		end, engine.new("ScreenGui"))
		local node = assert(label)
		local metrics = assert(result)
		t:expect(metrics:peek().X):toBe(80)
		t:expect(blocked):toBe(calls)
		t:expect(measure.pending(node)):toBe(false)
		local before = calls
		engine.environment.poke(VerifyRoblox.assertInstance(node), "TextBounds", engine.types.Vector2.new(9000, 999))
		engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", engine.types.Vector2.new(200, 50))
		t:expect(calls):toBe(before)
		t:expect(metrics:peek().X):toBe(80)
		node.Text = "Updated"
		t:expect(metrics:peek().X):toBe(112)
		stop()
		runtime:dispose()
		t:expect(measure.pending(node)):toBe(false)
	end)
	for _, sample in
		{
			{ name = "a static emoji", words = "📷", bound = false },
			{ name = "a bound word", words = "Pit stop", bound = true },
		}
	do
		harness:case(`{sample.name} measured before its glyphs load is measured again when it does not fit`, function(t)
			local engine = engineLib.new({
				getStyled = function(node: Instance, property: string): unknown
					return if property == "TextSize" then 24 else Nodes.double(node)[property]
				end,
			})
			local environment: { [string]: unknown } = assert(getmetatable(getfenv(0))).__index
			local originalTask = environment.task
			environment.task = engine.environment.task
			t:defer(function()
				environment.task = originalTask
			end)
			local runtime = Facet.Roblox.createRuntime(engine)
			local service: TextService = engine.new("TextService")
			local width, calls = 10, 0
			engine.environment.fake(
				"TextService.GetTextBoundsAsync",
				function(_self: unknown, params: GetTextBoundsParams)
					calls += 1
					engine.environment.task.wait()
					return engine.types.Vector2.new(width, params.Size)
				end
			)
			local UI = Facet.controls(runtime, { types = engine.types, services = { TextService = service } })
			local words = Facet.Compose.cell(sample.words)
			local function mount(): (TextLabel, () -> ())
				local label: GuiObject? = nil
				local stop = runtime.mount(function()
					label = UI.Text { text = if sample.bound then words else sample.words, textRole = "label" }
					return label
				end, engine.new("ScreenGui"))
				engine.environment.step(0)
				engine.environment.step(0)
				local node = assert(label)
				assert(node:IsA("TextLabel"))
				return node, stop
			end
			local function floorOf(node: TextLabel): number
				local floor = assert(node:FindFirstChild("TextBoundsFloor"))
				assert(floor:IsA("UISizeConstraint"))
				t:expect(floor.MaxSize.X):toBe(floor.MinSize.X)
				return floor.MinSize.X
			end
			local function render(node: TextLabel, box: number, glyphs: number)
				local target = VerifyRoblox.assertInstance(node)
				engine.environment.poke(target, "TextFits", glyphs <= box)
				engine.environment.poke(target, "AbsoluteSize", engine.types.Vector2.new(box, 24))
				engine.environment.poke(target, "TextBounds", engine.types.Vector2.new(glyphs, 24))
				engine.environment.step(0)
				engine.environment.step(0)
			end
			local node, stop = mount()
			t:expect(floorOf(node)):toBe(10)
			width = 21
			render(node, 10, 21)
			t:expect(floorOf(node)):toBe(21)
			local settled = calls
			render(node, 21, 21)
			render(node, 15, 21)
			render(node, 12, 21)
			t:expect(calls):toBe(settled)
			local later, stopLater = mount()
			t:expect(floorOf(later)):toBe(21)
			t:expect(calls):toBe(settled)
			stopLater()
			stop()
			runtime:dispose()
			t:expect(engine.environment.scheduler.pending()):toBe(0)
			t:expect(engine.census().connections):toBe(0)
		end)
	end
	local function wrappedLabel(t: Verify.Context, lines: () -> number)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service: TextService = engine.new("TextService")
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			return engine.types.Vector2.new(params.Width, lines() * params.Size)
		end)
		local ctx = context(Facet.Compose, runtime, { types = engine.types, services = { TextService = service } })
		local D2, E = engine.types.UDim2, engine.types.Enum
		local text = Facet.Compose.cell("A caption that wraps")
		local function mount(floor: string?, inset: number?): TextButton
			local label: TextButton = engine.new("TextButton")
			local stop = runtime.mount(function()
				runtime.decorate(label, {
					Text = text,
					TextWrapped = true,
					TextSize = 20,
					Size = D2.fromScale(1, 0),
					AutomaticSize = E.AutomaticSize.Y,
				})
				if floor then
					local limit = engine.new("UISizeConstraint")
					limit.Name = floor
					limit.Parent = label
				end
				if inset then
					local padding = engine.new("UIPadding")
					padding.PaddingTop = engine.types.UDim.new(0, inset)
					padding.PaddingBottom = engine.types.UDim.new(0, inset)
					padding.Parent = label
				end
				engine.environment.poke(
					VerifyRoblox.assertInstance(label),
					"AbsoluteSize",
					engine.types.Vector2.new(200, 20)
				)
				ctx.textLayout(label)
				return label
			end, engine.new("ScreenGui"))
			t:defer(function()
				stop()
				runtime:dispose()
				t:expect(engine.census().connections):toBe(0)
			end)
			return label
		end
		return engine, text, mount
	end
	harness:case("wrapped text lends its measured height to the target floor of a button", function(t)
		local _, text, mount = wrappedLabel(t, function()
			return 3
		end)
		local label = mount("TargetFloor")
		local floor = assert(sizeFloor.peek(label))
		t:expect(floor.y:peek()):toBe(60)
		t:expect(label:FindFirstChild("TextBoundsFloor")):toBeNil()
		text:set("")
		t:expect(floor.y:peek()):toBe(0)
	end)
	harness:case("wrapped text leaves its padding to the engine until it holds its own height", function(t)
		local engine, _, mount = wrappedLabel(t, function()
			return 3
		end)
		local label = mount(nil, 6)
		local function height(): number
			return Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize.Y
		end
		t:expect(height()):toBe(60)
		engine.environment.poke(VerifyRoblox.assertInstance(label), "TextBounds", engine.types.Vector2.new(150, 80))
		t:expect(label.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.None)
		t:expect(height()):toBe(72)
	end)
	harness:case("wrapped text takes its measured floor back when another size limit goes away", function(t)
		local engine, _, mount = wrappedLabel(t, function()
			return 3
		end)
		local label = mount()
		local function height(): number
			return Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize.Y
		end
		t:expect(height()):toBe(60)
		local limit = engine.new("UISizeConstraint")
		limit.Parent = label
		t:expect(label:FindFirstChild("TextBoundsFloor")):toBeNil()
		limit.Parent = nil
		t:expect(height()):toBe(60)
		limit:Destroy()
	end)
	harness:case("wrapped text holds its measured height while the engine wraps it differently", function(t)
		local engine, text, mount = wrappedLabel(t, function()
			return 3
		end)
		local label = mount()
		local E = engine.types.Enum
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
		engine.environment.poke(VerifyRoblox.assertInstance(label), "TextBounds", engine.types.Vector2.new(200, 60))
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
		engine.environment.poke(VerifyRoblox.assertInstance(label), "TextBounds", engine.types.Vector2.new(150, 80))
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.None)
		t:expect(Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize.Y):toBe(60)
		text:set("")
		t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
	end)
end
