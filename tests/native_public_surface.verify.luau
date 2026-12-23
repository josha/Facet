--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureEngineTypes = require("../src/ui/engine_types")

	local Facet = require("../src")
	local context = require("../src/ui/context")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose

	verifyHarness:suite("native public surface", function()
		verifyHarness:case("exposes controls over the unwrapped Compose Roblox runtime", {
			id = "native_public_surface::native public surface::exposes controls over the unwrapped Compose Roblox runtime",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local Host = Facet.host(runtime)
				local UI = Facet.controls(runtime, { types = engine.types })
				Verify.expect(((Facet :: unknown) :: { [string]: unknown }).new):toBeNil()
				Verify.expect((type(UI.Screen))):toBe("function")
				Verify.expect(((UI :: unknown) :: { [string]: unknown }).ForEach):toBeNil()
				Verify.expect(((UI :: unknown) :: { [string]: unknown }).When):toBeNil()
				local shown, label = Compose.cell(true), Compose.cell("Before")
				local root = engine.new("ScreenGui")
				local reference: TextButton
				local calls = 0
				local stop, frame = Nodes.mount(runtime, function()
					return Host.Frame {
						Compose.show(shown, function()
							return UI.Button "Action" {
								label = label,
								Attributes = { meaning = "test" } :: FixtureEngineTypes.Attributes,
								ref = function(node)
									reference = node
									calls += 1
								end,
							}
						end),
					}
				end, root, "Frame")
				Verify.expect(reference.ClassName):toBe("TextButton")
				Verify.expect(reference.Parent):toBe(frame)
				Verify.expect((reference:GetAttribute("meaning"))):toBe("test")
				label:set("After")
				Verify.expect(reference.Text):toBe("After")
				Verify.expect(calls):toBe(1)
				shown:set(false)
				Verify.expect((Nodes.isDestroyed(reference))):toBe(true)
				shown:set(true)
				Verify.expect(calls):toBe(2)
				stop()
				Verify.expect(#root:GetChildren()):toBe(0)
				runtime:dispose()
			end,
		})

		verifyHarness:case("gates native actions through retained ancestors and detaches observations", {
			id = "native_public_surface::native public surface::gates native actions through retained ancestors and detaches observations",
			run = function()
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				local Host = Facet.host(runtime)
				local ctx = context(Facet.Compose, runtime, { types = engine.types })
				local root = engine.new("ScreenGui")
				local action: InputAction?, input: InputContext?, button: TextButton?, activated: number =
					nil, nil, nil, 0
				local stop, panel = Nodes.mount(runtime, function()
					button = Host.TextButton {}
					action, input = ctx.action(button, "Test", { engine.types.Enum.KeyCode.X }, true, function()
						activated += 1
					end)
					return Host.Frame { button }
				end, root, "Frame")
				Verify.expect(Nodes.as(input, "InputContext").Enabled):toBe(true)
				Nodes.fire(Nodes.as(action, "InputAction").Pressed)
				panel.Visible = false
				Verify.expect(Nodes.as(input, "InputContext").Enabled):toBe(false)
				Nodes.fire(Nodes.as(action, "InputAction").Pressed)
				panel.Visible = true
				root.Enabled = false
				Verify.expect(Nodes.as(input, "InputContext").Enabled):toBe(false)
				root.Enabled = true
				panel.Interactable = false
				Verify.expect(Nodes.as(input, "InputContext").Enabled):toBe(false)
				panel.Interactable = true
				Verify.expect(Nodes.as(input, "InputContext").Enabled):toBe(true)
				Verify.expect(activated):toBe(1)
				stop()
				Verify.expect((engineLib.connections(Nodes.as(action, "InputAction").Pressed))):toBe(0)
				Verify.expect((engineLib.connections(root:GetPropertyChangedSignal("Enabled")))):toBe(0)
				runtime:dispose()
			end,
		})
	end)
end
