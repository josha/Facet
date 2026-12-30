--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Facet = require("../src")
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	local nativeContext = require("./native_gallery_fixtures").nativeContext
	local find = require("./native_gallery_fixtures").find
	local capture = require("./native_gallery_fixtures").capture
	local case = Cases.bdd(it, "native_gallery::native gallery::")

	case("keeps action controls ordered responsive and interactive through native layout properties", function()
		local ctx, engine, target, viewport = nativeContext()
		local build, result = capture(require("../examples/gallery/scenarios/action_controls").build)
		local scope: ExampleContext = ctx
		local runtime: Facet.Runtime = ctx.runtime
		local stop, root = Nodes.mount(runtime, function(): Instance
			local built = build(scope)
			return built.screen()
		end, target, "Frame")
		local built = result()
		local toolbar = Nodes.as(find(root, "Toolbar"), "Frame")
		expect(Nodes.as(find(root, "Reset"), "TextButton").Parent):toBe(toolbar)
		expect(Nodes.as(find(root, "Enable"), "TextButton").Parent):toBe(toolbar)
		expect(assert(toolbar:FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
			ctx.types.Enum.FillDirection.Horizontal
		)
		local sections = Nodes.as(find(root, "Sections"), "Frame")
		local layout = assert(sections:FindFirstChildWhichIsA("UIListLayout"))
		expect(layout.FillDirection):toBe(ctx.types.Enum.FillDirection.Horizontal)
		expect(Nodes.as(find(root, "Showroom"), "Frame").Size.X.Scale):toBe(0.5)
		expect(Nodes.as(find(root, "Showroom"), "Frame").LayoutOrder):toBe(1)
		expect(Nodes.as(find(root, "RaceSetup"), "Frame").LayoutOrder):toBe(2)
		expect(Nodes.as(find(root, "Hero"), "ImageLabel").AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.Y)
		expect(assert(Nodes.as(find(root, "Hero"), "ImageLabel"):FindFirstChildWhichIsA("UISizeConstraint")).MinSize.Y):toBe(
			240
		)
		expect(Nodes.as(find(root, "Driver1"), "TextButton").AutomaticSize):toBe(ctx.types.Enum.AutomaticSize.None)
		expect(
			assert(Nodes.as(find(root, "Drivers"), "Frame"):FindFirstChildWhichIsA("UIGridLayout")).CellSize.Y.Offset
		):toBe(240)
		expect(
			assert(Nodes.as(find(root, "Backgrounds"), "Frame"):FindFirstChildWhichIsA("UIGridLayout")).CellSize.Y.Offset
		):toBe(260)
		expect(
			assert(
				Nodes.as(Nodes.as(find(root, "Driver1"), "TextButton"):FindFirstChild("Content"), "Frame")
					:FindFirstChildWhichIsA("UIListLayout")
			).FillDirection
		):toBe(ctx.types.Enum.FillDirection.Vertical)
		viewport:set({ width = 600, height = 720 })
		expect(layout.FillDirection):toBe(ctx.types.Enum.FillDirection.Vertical)
		expect(Nodes.as(find(root, "Showroom"), "Frame").Size.X.Scale):toBe(1)
		expect(assert(Nodes.as(find(root, "Drivers"), "Frame"):FindFirstChildWhichIsA("UIGridLayout")).CellSize.X.Scale):toBe(
			1
		)
		expect((Nodes.as(find(root, "Driver1"), "TextButton"):GetAttribute("selected"))):toBe(false)
		Nodes.fire(Nodes.as(find(root, "Driver1"), "TextButton").Activated)
		expect(assert(built.report()).status):toBe("Classic driver selected.")
		expect((Nodes.as(find(root, "Driver1"), "TextButton"):GetAttribute("selected"))):toBe(true)
		expect((Nodes.as(find(root, "Driver2"), "TextButton"):GetAttribute("selected"))):toBe(false)
		Nodes.fire(Nodes.as(find(root, "Enable"), "TextButton").Activated)
		expect(Nodes.as(find(root, "Save"), "TextButton").Interactable):toBe(false)
		Nodes.fire(Nodes.as(find(root, "Reset"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(root, "Save"), "TextButton").Activated)
		expect(assert(built.report()).busy):toBe(true)
		engine.heartbeat:Fire(2)
		expect(assert(built.report()).busy):toBe(false)
		expect(assert(built.report()).status):toBe("Your race is ready.")
		Nodes.fire(Nodes.as(find(root, "OverMediaAction"), "TextButton").Activated)
		expect(assert(built.report()).status):toBe("Replay opened.")
		Nodes.fire(Nodes.as(find(root, "RungLarge"), "TextButton").Activated)
		expect(assert(built.report()).controlSize):toBe("large")
		stop()
		expect((built.report())):toBe(nil)
		ctx.runtime:dispose()
	end)
end
