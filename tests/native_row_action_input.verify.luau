--!strict
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")
local StandardIcons = require("../examples/standard_icons")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local nativeDrag = require("./lib/native_drag")
	local cells = require("./lib/cells")
	local pointerInput = require("./lib/pointer_input")

	type FrameConstructor = typeof(require("@repo/tools/typecheck/aliases").FrameConstructor)
	type TextBoxConstructor = typeof(require("@repo/tools/typecheck/aliases").TextBoxConstructor)
	type TextLabelConstructor = typeof(require("@repo/tools/typecheck/aliases").TextLabelConstructor)
	type UIScaleConstructor = typeof(require("@repo/tools/typecheck/aliases").UIScaleConstructor)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local FixtureEnvironmentTypes = require("../src/ui/environment_types")
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local FixtureEngineTypes = require("../src/ui/engine_types")
	type Use = FixtureComposeTypes.Use
	type Record = { id: number, label: string }

	local Compose = require("../src/vendor/compose/src/core")

	local setup = require("./lib/collection_setup").setup

	describe("row action input", function()
		local case = Cases.bdd(it, "native_row_action_input::row action input::")
		case("listens to the input service only while a row action press is held", function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
			local Host = Facet.host(runtime)
			local service = VerifyRoblox.assertInstance(ctx.config.userInputService)
			local count = engine.environment.connectionsOfInstance
			local function rows(total: number): (() -> (), { Frame })
				local nodes: { Frame } = {}
				local stop = runtime.mount(function()
					local list = {}
					for index = 1, total do
						local spec: FixtureCollectionProps.RowActionsSpec = {
							content = Host.Frame {} :: GuiObject,
							trailing = { { id = "Delete", label = "Delete", onActivate = function() end } },
						}
						local node = UI.RowActions(spec)
						nodes[index] = node
						list[index] = node
					end
					return Host.Frame(list)
				end, target)
				return stop, nodes
			end
			local stopOne = rows(1)
			local one = count(service)
			stopOne()
			local stopMany, nodes = rows(5)
			expect(count(service)):toBe(one)
			local press = pointerInput.object(engine, {
				UserInputType = engine.types.Enum.UserInputType.MouseButton1,
				UserInputState = engine.types.Enum.UserInputState.Begin,
				Position = engine.types.Vector3.new(10, 10, 0),
			})
			engine.environment.fire(VerifyRoblox.assertInstance(nodes[1]), "InputBegan", press)
			local held = count(service)
			expect(held > one):toBe(true)
			press.UserInputState = engine.types.Enum.UserInputState.End
			expect(count(service)):toBe(one)
			press.UserInputState = engine.types.Enum.UserInputState.Begin
			engine.environment.fire(VerifyRoblox.assertInstance(nodes[2]), "InputBegan", press)
			expect(count(service)):toBe(held)
			press.UserInputState = engine.types.Enum.UserInputState.Cancel
			expect(count(service)):toBe(one)
			stopMany()
			runtime:dispose()
		end)

		case(
			"a cancelled press or a lost window drops a row drag, and an outside press closes revealed actions",
			function()
				local engine, runtime, UI, target, _, ctx = setup({ userInputService = {} })
				local E, V2, V3 = engine.types.Enum, engine.types.Vector2, engine.types.Vector3
				local service = VerifyRoblox.assertInstance(ctx.config.userInputService)
				local open = Compose.cell<<("leading" | "trailing")?>>(nil)
				local row: Frame? = nil
				local stop = runtime.mount(function()
					local content: GuiObject = Facet.host(runtime).Frame {}
					local spec: FixtureCollectionProps.RowActionsSpec = {
						open = open,
						content = content,
						trailing = { { id = "Delete", label = "Delete", onActivate = function() end } },
					}
					local node = UI.RowActions(spec)
					row = node
					return node
				end, target)
				local node = assert(row)
				engine.environment.poke(VerifyRoblox.assertInstance(node), "AbsoluteSize", V2.new(300, 40))
				local grip = VerifyRoblox.assertInstance(node:FindFirstChild("SwipeGrip", true))
				local detector = VerifyRoblox.assertInstance(grip:FindFirstChildWhichIsA("UIDragDetector"))
				local function swipe(finish: (InputObject) -> ())
					local press = pointerInput.object(engine, {
						UserInputType = E.UserInputType.MouseButton1,
						Position = V3.new(200, 20, 0),
					})
					engine.environment.fire(grip, "InputBegan", press)
					engine.environment.fire(detector, "DragStart", V2.new(200, 20))
					engine.environment.fire(detector, "DragContinue", V2.new(120, 20))
					finish(press)
					engine.environment.fire(detector, "DragEnd")
				end
				swipe(function(press: InputObject)
					press.UserInputState = E.UserInputState.Cancel
				end)
				expect((open:peek())):toBeNil()
				swipe(function()
					engine.environment.fire(service, "WindowFocusReleased")
				end)
				expect((open:peek())):toBeNil()
				swipe(function(press: InputObject)
					press.UserInputState = E.UserInputState.End
				end)
				expect((open:peek())):toBe("trailing")
				local function tap(x: number, y: number)
					local event = pointerInput.object(engine, {
						UserInputType = E.UserInputType.Touch,
						Position = V3.new(x, y, 0),
					})
					engine.environment.fire(service, "InputBegan", event, false)
				end
				tap(150, 20)
				expect((open:peek())):toBe("trailing")
				tap(150, 200)
				expect((open:peek())):toBeNil()
				stop()
				runtime:dispose()
			end
		)
	end)
end
