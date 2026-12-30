--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local sizeFloor = require("../src/ui/size_floor")
local engineLib = require("./lib/native_engine")

return function(harness: Verify.Harness)
	local wrappedLabel = require("./native_text_measure_fixtures").wrappedLabel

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

	harness:case("wrapped text that stops wrapping in a reactive update lets go of its measured height", function(t)
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local service: TextService = engine.new("TextService")
		engine.environment.fake("TextService.GetTextBoundsAsync", function(_self: unknown, params: GetTextBoundsParams)
			return engine.types.Vector2.new(params.Width, 3 * params.Size)
		end)
		local UI = Facet.controls(runtime, { types = engine.types, services = { TextService = service } })
		local E, V2 = engine.types.Enum, engine.types.Vector2
		local wrap, wanted = Facet.Compose.cell(true), Facet.Compose.cell(true)
		local mounted: GuiObject? = nil
		local stop = runtime.mount(function()
			Facet.Compose.watch(function(use)
				wrap:set(use(wanted))
			end)
			mounted = UI.Text {
				text = "A caption that wraps",
				wrap = wrap,
				TextSize = 20,
				Size = engine.types.UDim2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.Y,
			}
			return mounted
		end, engine.new("ScreenGui"))
		t:defer(function()
			stop()
			runtime:dispose()
			t:expect(engine.census().connections):toBe(0)
		end)
		local label = assert(mounted)
		assert(label:IsA("TextLabel"))
		local target = VerifyRoblox.assertInstance(label)
		engine.environment.poke(target, "AbsoluteSize", V2.new(200, 20))
		for _, held in { false, true } do
			engine.environment.poke(target, "TextBounds", if held then V2.new(150, 80) else V2.new(200, 60))
			t:expect(label.AutomaticSize):toBe(if held then E.AutomaticSize.None else E.AutomaticSize.Y)
			wanted:set(false)
			t:expect(label.TextWrapped):toBe(false)
			t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
			t:expect(label:FindFirstChild("TextBoundsFloor")):toBeNil()
			engine.environment.poke(target, "TextBounds", V2.new(180, 20))
			t:expect(label.AutomaticSize):toBe(E.AutomaticSize.Y)
			wanted:set(true)
			t:expect(label.TextWrapped):toBe(true)
			t:expect(Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint").MinSize.Y):toBe(60)
		end
	end)
end
