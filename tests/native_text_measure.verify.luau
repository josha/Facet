--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local context = require("../src/ui/context")
local measure = require("../src/ui/text_measure")
local engineLib = require("./lib/native_engine")
local Shared = require("../src/ui/types")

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
		-- the height floor holds the label (AutomaticSize None) while the engine wraps it differently
		words:set("Slicks")
		t:expect(node.Size):toEqual(D2.fromOffset(math.min(6 * node.TextSize + 1, 320), 0))
		node.AutomaticSize = E.AutomaticSize.None
		words:set("Normalmotor")
		t:expect(node.Size):toEqual(D2.fromOffset(math.min(11 * node.TextSize + 1, 320), 0))
		t:expect(node.AutomaticSize):toBe(E.AutomaticSize.None)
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
			local stretch = Facet.Compose.cell<<"start" | "stretch">>("start")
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
			local Host = require("../src").host(runtime)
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
		local ctx = context(Facet.Compose, runtime, {
			types = engine.types,
			services = { TextService = Nodes.service(service, "TextService") },
		})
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
		local floor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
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
			local ctx = context(Facet.Compose, runtime, {
				types = engine.types,
				services = { TextService = Nodes.service(service, "TextService") },
			})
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
				floor = Nodes.as(assert(node:FindFirstChild("TextBoundsFloor")), "UISizeConstraint")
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
			t:expect((Nodes.as(assert(assert(label):FindFirstChild("TextBoundsFloor")), "UISizeConstraint")).MinSize.X)
				:toBe(56)
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end
	)

	require("./native_text_measure_metrics")(harness)

	require("./native_text_measure_service")(harness)
end
