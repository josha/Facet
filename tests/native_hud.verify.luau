--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local hud = require("../examples/gallery/scenarios/hud")

	local function capture<T>(build: () -> T)
		local value: T? = nil
		return function(): T
			local built = build()
			value = built
			return built
		end, function(): T
			return assert(value)
		end
	end

	local function mount(width: number?, height: number?)
		local engine = engineLib.new()
		engine.onWrite(function(instance, property, value)
			if property == "Text" then
				assert(type(value) == "string", instance.ClassName .. ".Text requires a string")
			end
		end)
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local viewport = Facet.Compose.cell({ width = width or 1079, height = height or 809 })
		local target = engine.new("ScreenGui")
		local ctx: ExampleContext = {
			Facet = Facet,
			Compose = Facet.Compose,
			runtime = runtime,
			Host = Facet.host(runtime),
			UI = Facet.controls(runtime, { types = engine.types, viewport = viewport }),
			types = engine.types,
			viewport = viewport,
			buildStamp = nil,
		}
		local build, built = capture(function()
			return hud.build(ctx)
		end)
		local stop, root = Nodes.mount(runtime, function()
			return build().screen()
		end, target, "Frame")
		return built(),
			root,
			function()
				stop()
				runtime:dispose()
				expect(#target:GetChildren()):toBe(0)
			end,
			viewport,
			engine
	end

	local function find(root: Instance, name: string): Instance?
		return root:FindFirstChild(name, true)
	end

	local measured = require("./lib/hud_measure")
	local measure, LANDSCAPE, PORTRAIT, TINY = measured.measure, measured.LANDSCAPE, measured.PORTRAIT, measured.TINY

	local function sink(root)
		return find(
			root,
			if Nodes.as(find(root, "Actions"), "Frame"):GetAttribute("FacetForm") == 1
				then "ActionMenu"
				else "ActionsCompact"
		)
	end

	local function hasText(root: Instance, text: string): boolean
		for _, node in root:GetDescendants() do
			if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and node.Text == text then
				return true
			end
		end
		return false
	end

	describe("native HUD", function()
		it("keeps native notification text valid while hidden shown and dismissed", {
			id = "native_hud::native HUD::keeps native notification text valid while hidden shown and dismissed",
			run = function()
				local built, root, stop = mount()
				local notice = Nodes.as(find(root, "Notice"), "Frame")
				local button = assert(notice:FindFirstChildWhichIsA("TextButton"))
				expect(notice.Visible):toBe(false)
				expect(button.Text):toBe("")
				built.steps.notify()
				expect(notice.Visible):toBe(true)
				expect(button.Text):toBe("Supplies delivered")
				Nodes.fire(button.Activated)
				expect(notice.Visible):toBe(false)
				expect(button.Text):toBe("")
				stop()
			end,
		})
		it("keeps complete task rewards, weapon ammunition, scores and telemetry", {
			id = "native_hud::native HUD::keeps complete task rewards, weapon ammunition, scores and telemetry",
			run = function()
				local built, root, stop, _, engine = mount()
				measure(root, engine, LANDSCAPE)
				for _, id in
					{ "Tasks", "Clock", "Rail", "Health", "Actions", "Feed", "Readout", "Weapon", "Rounds", "Strip" }
				do
					expect(`{id} {built.report().forms[id]}`):toBe(`{id} full`)
				end
				for _, text in
					{
						"Win a round",
						"Land 25 hits",
						"Open a crate",
						"+50",
						"+120",
						"+300",
						"24/90",
						"7/21",
						"--",
						"12",
						"9",
						"60 FPS · 42 ms",
						"Ranger rifle",
						"Ravi eliminated Mo",
					}
				do
					expect((hasText(root, text))):toBe(true)
				end
				for index, fraction in { 0.2, 0.4, 0.6 } do
					expect(Nodes.as(find(assert(find(root, "Task" .. index)), "Fill1"), "Frame").Size.X.Scale):toBeCloseTo(
						fraction,
						1e-4
					)
				end
				Nodes.fire(Nodes.as(find(root, "Weapon2"), "TextButton").Activated)
				expect((built.model.selectedWeapon:peek())):toBe(2)
				Nodes.fire(Nodes.as(find(root, "Shop"), "TextButton").Activated)
				expect(built.report().notice):toBe("Shop opened")
				stop()
			end,
		})
		it("updates segmented health and full, compact and tiny numeric timer formats", {
			id = "native_hud::native HUD::updates segmented health and full, compact and tiny numeric timer formats",
			run = function()
				local built, root, stop, _, engine = mount()
				expect(Nodes.as(find(root, "TimerText"), "TextLabel").Text):toBe("2:14")
				built.steps.takeDamage()
				expect(Nodes.as(find(root, "HealthNum"), "TextLabel").Text):toBe("59")
				expect(Nodes.as(find(assert(find(root, "HealthBar")), "Fill4"), "Frame").Size.X.Scale):toBe(0)
				expect(find(assert(find(root, "HealthBar")), "Trail") ~= nil):toBe(true)
				built.steps.tickRound()
				expect(Nodes.as(find(root, "TimerText"), "TextLabel").Text):toBe("2:04")
				expect(Nodes.as(find(root, "ClockCompactText"), "TextLabel").Text):toBe("2:04")
				expect(Nodes.as(find(root, "ClockShortText"), "TextLabel").Text):toBe("2m")
				measure(root, engine, { 150, 400 })
				expect(built.report().forms.Clock):toBe("short")
				expect(Nodes.as(Nodes.as(find(root, "ClockShort"), "Frame").Parent, "Frame").Visible):toBe(true)
				expect(Nodes.as(Nodes.as(find(root, "ClockFull"), "Frame").Parent, "Frame").Visible):toBe(false)
				built.steps.heal()
				expect(Nodes.as(find(root, "HealthCompactText"), "TextLabel").Text):toBe("100")
				stop()
			end,
		})
		it("reserves the settled Ranger rifle glyph rectangle on both sweep viewports", {
			id = "native_hud::native HUD::reserves the settled Ranger rifle glyph rectangle on both sweep viewports",
			run = function()
				for _, size in { { 1079, 809 }, { 390, 844 } } do
					local _, root, stop, _, engine = mount(size[1], size[2])
					local label = Nodes.as(find(root, "WeaponText"), "TextLabel")
					engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(52, 11))
					engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(55, 12))
					local floor = Nodes.as(label:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
					expect(floor ~= nil):toBe(true)
					expect(floor.MinSize):toBe(engine.types.Vector2.new(55, 12))
					expect(floor.MaxSize):toBe(engine.types.Vector2.new(55, 12))
					engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(41, 12))
					expect(floor.MinSize):toBe(engine.types.Vector2.new(41, 12))
					expect(floor.MaxSize):toBe(engine.types.Vector2.new(41, 12))
					engine.environment.poke(
						assert(label:FindFirstChild("TextBoundsUnit")),
						"AbsoluteSize",
						engine.types.Vector2.new(50, 0.5)
					)
					engine.environment.poke(label, "TextBounds", engine.types.Vector2.new(27.5, 6))
					expect(floor.MinSize):toBe(engine.types.Vector2.new(55, 12))
					stop()
				end
			end,
		})
		it("restores every resolution after repeated rotations and URL bar episodes", {
			id = "native_hud::native HUD::restores every resolution after repeated rotations and URL bar episodes",
			run = function()
				local boxes = { LANDSCAPE, PORTRAIT, TINY, { 1040, 640 } }
				local built, root, stop, _, engine = mount()
				for _, box in boxes do
					local fresh, freshRoot, stopFresh, _, freshEngine = mount()
					measure(freshRoot, freshEngine, box)
					local expected = fresh.report().forms
					stopFresh()
					for _, other in boxes do
						measure(root, engine, other)
						built.steps.openUrlBar()
						built.steps.openOverflow()
						built.steps.closeOverflow()
						built.steps.closeUrlBar()
						measure(root, engine, box)
						expect(built.report().forms):toEqual(expected)
						Nodes.fire(Nodes.as(sink(root), "TextButton").Activated)
						expect(built.report().overflowOpen):toBe(true)
						built.steps.closeOverflow()
					end
				end
				expect(Nodes.as(find(root, "HudBody"), "Frame").LayoutOrder):toBe(3)
				expect(Nodes.as(find(root, "BrowserChrome"), "Frame").Size.Y.Offset):toBe(64)
				stop()
			end,
		})
		it("recovers whole simplified zones in overflow and shares their live model", {
			id = "native_hud::native HUD::recovers whole simplified zones in overflow and shares their live model",
			run = function()
				local built, root, stop, _, engine = mount()
				measure(root, engine, TINY)
				expect(#built.report().unshown > 3):toBe(true)
				Nodes.fire(Nodes.as(sink(root), "TextButton").Activated)
				local body = Nodes.as(find(assert(root.Parent), "OverflowBody"), "ScrollingFrame")
				expect(body.ClassName):toBe("ScrollingFrame")
				for _, id in built.report().unshown do
					expect(`{id} {body:FindFirstChild("Rich" .. id) ~= nil}`):toBe(`{id} true`)
				end
				for _, text in { "Win a round", "+120", "24/90", "7/21", "2:14", "12", "9" } do
					expect((hasText(body, text))):toBe(true)
				end
				built.steps.advanceTask(2, 0.8)
				expect(Nodes.as(find(assert(find(body, "Task2")), "Fill1"), "Frame").Size.X.Scale):toBeCloseTo(
					0.8,
					1e-4
				)
				Nodes.fire(Nodes.as(find(body, "Weapon3"), "TextButton").Activated)
				expect((built.model.selectedWeapon:peek())):toBe(3)
				measure(root, engine, { 1040, 640 })
				expect(#built.report().unshown):toBe(0)
				expect(Nodes.as(find(assert(root.Parent), "OverflowEmpty"), "TextLabel").Text):toBe(
					hud.copy.overflowEmpty
				)
				expect(Nodes.as(find(assert(find(root, "Task2")), "Fill1"), "Frame").Size.X.Scale):toBeCloseTo(
					0.8,
					1e-4
				)
				measure(root, engine, TINY)
				expect((find(assert(root.Parent), "OverflowEmpty"))):toBe(nil)
				stop()
			end,
		})
		it("expands a collapsed zone in context, anchored at it, instead of the overflow sheet", {
			id = "native_hud::native HUD::expands a collapsed zone in context, anchored at it, instead of the overflow sheet",
			run = function()
				local built, root, stop, _, engine = mount()
				measure(root, engine, PORTRAIT)
				expect(built.report().forms.Tasks ~= "full" and built.report().forms.Tasks ~= "hidden"):toBe(true)
				Nodes.fire(Nodes.as(find(assert(find(root, "Tasks")), "Expand"), "TextButton").Activated)
				expect(built.report().overflowOpen):toBe(false)
				local modal = Nodes.as(find(assert(root.Parent), "ExpandModal"), "Frame")
				expect(modal:GetAttribute("FacetRoute")):toBe("popover")
				expect((hasText(modal, hud.copy.tasksTitle))):toBe(true)
				expect((hasText(modal, "+300"))):toBe(true)
				measure(root, engine, { 1040, 640 })
				expect((find(assert(root.Parent), "ExpandModal"))):toBe(nil)
				stop()
			end,
		})
		it("uses native body bounds after chrome layout and disconnects on disposal", {
			id = "native_hud::native HUD::uses native body bounds after chrome layout and disconnects on disposal",
			run = function()
				local built, root, stop, _, engine = mount()
				measure(root, engine, { 1040, 640 })
				local original = built.report().forms
				measure(root, engine, TINY)
				expect(built.report().forms.Tasks):toBe("hidden")
				expect(built.report().forms.Clock):toBe("timer")
				measure(root, engine, { 1040, 640 })
				expect(built.report().forms):toEqual(original)
				local zones = Nodes.as(find(root, "Zones"), "Frame")
				local signal = zones:GetPropertyChangedSignal("AbsoluteSize")
				stop()
				expect((engineLib.connections(signal))):toBe(0)
			end,
		})
	end)
end
