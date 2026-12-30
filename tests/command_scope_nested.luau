--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local engineLib = require("./lib/native_engine")

return function(harness: Verify.Harness)
	harness:case("F-024 nested scope wins, pointer focus follows targets and disposal releases commands", function()
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local input, gui = engine.new("UserInputService"), engine.new("GuiService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
		local Host = Facet.host(runtime)
		local parent: Facet.CommandScope<number>?
		local child: Facet.CommandScope<number>?
		local enabled = Facet.Compose.cell(true)
		local targets = Facet.Compose.cell({})
		local target: GuiObject?
		local outerCalls, innerCalls = 0, 0
		local stop = runtime.mount(function()
			local button = UI.Button "Cell" { label = "Cell" }
			local inside = Host.Frame { button }
			local root = Host.Frame { inside }
			target = button
			targets:set({ { key = 7, node = button } })
			parent = UI.commandScope(root, {
				targets = { { key = 1, node = inside } },
				commands = {
					{
						id = "Outer",
						keys = { "A", "Escape" },
						onInvoke = function()
							outerCalls += 1
						end,
					},
				},
			})
			child = UI.commandScope(inside, {
				targets = targets,
				enabled = enabled,
				commands = {
					{
						id = "Inner",
						keys = { "A", "Escape" },
						onInvoke = function(key: number)
							Verify.expect(key):toBe(7)
							innerCalls += 1
						end,
					},
				},
			})
			return root
		end, engine.new("ScreenGui"))
		local outer, inner, cell = assert(parent), assert(child), assert(target)
		local event = {
			UserInputType = engine.types.Enum.UserInputType.Touch,
			KeyCode = engine.types.Enum.KeyCode.A,
		}
		local began = cell.InputBegan
		Nodes.fire(began, event)
		Verify.expect(gui.SelectedObject):toBe(cell)
		Verify.expect(inner.current:peek()):toBe(7)
		Verify.expect(outer.actions.Outer.Enabled):toBe(false)
		local outerPress = outer.actions.Outer.Pressed
		local innerPress = inner.actions.Inner.Pressed
		Nodes.fire(outerPress)
		Nodes.fire(innerPress)
		Verify.expect(outerCalls):toBe(0)
		Verify.expect(innerCalls):toBe(1)
		local innerRelease = inner.actions.Inner.Released
		Nodes.fire(innerRelease)
		Nodes.fire(input.InputBegan, { KeyCode = engine.types.Enum.KeyCode.Escape })
		Nodes.fire(input.InputEnded, { KeyCode = engine.types.Enum.KeyCode.Escape })
		Verify.expect(outerCalls):toBe(0)
		Verify.expect(innerCalls):toBe(2)
		enabled:set(false)
		Verify.expect(outer.actions.Outer.Enabled):toBe(true)
		Verify.expect(inner.focus(7)):toBe(false)
		cell.Interactable = false
		Verify.expect(outer.focus(1)):toBe(false)
		cell.Interactable = true
		enabled:set(true)
		targets:set({})
		Verify.expect(inner.current:peek()):toBe(nil)
		Verify.expect(inner.focus(7)):toBe(false)
		targets:set({ { key = 7, node = cell } })
		Verify.expect(inner.current:peek()):toBe(7)
		stop()
		Verify.expect(inner.current:peek()):toBe(nil)
		Verify.expect(engineLib.connections(input.TextBoxFocused)):toBe(0)
		Verify.expect(engineLib.connections(input.TextBoxFocusReleased)):toBe(0)
		Verify.expect(engineLib.connections(cell.InputBegan)):toBe(0)
		runtime:dispose()
	end)

	harness:case("F-024 modal Escape wins over the board command", function()
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local input, gui = engine.new("UserInputService"), engine.new("GuiService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
		local Host = Facet.host(runtime)
		local shown = Facet.Compose.cell(false)
		local scope: Facet.CommandScope<number>?
		local calls, dismissed = 0, 0
		local stop = runtime.mount(function()
			local cell = UI.Button { label = "Cell" }
			local dialogSpec: Facet.DialogSpec = {
				isPresented = shown,
				title = "Pause",
				onPresentedChange = function(value: boolean)
					shown:set(value)
				end,
				onDismiss = function(_reason: "close" | "outside" | "cancel" | "action")
					dismissed += 1
				end,
				content = function(): Instance
					return UI.Button { label = "Inside" }
				end,
			}
			local dialog = UI.Dialog(dialogSpec)
			local root = Host.Frame { cell, dialog }
			local targets: { Facet.CommandTarget<number> } = { { key = 1, node = cell } }
			local spec: Facet.CommandSpec<number> = {
				targets = targets,
				commands = {
					{
						id = "Cancel",
						keys = { "Escape" },
						onInvoke = function()
							calls += 1
						end,
					},
				},
			}
			scope = UI.commandScope(root, spec)
			return root
		end, engine.new("ScreenGui"))
		Verify.expect(assert(scope).focus(1)):toBe(true)
		Verify.expect(
			assert(scope).actions.Cancel.Parent
				and (Nodes.as(assert(scope).actions.Cancel.Parent, "InputContext")).Priority
		):toBe(1500)
		shown:set(true)
		Nodes.fire(input.InputBegan, { KeyCode = engine.types.Enum.KeyCode.Escape })
		Nodes.fire(input.InputEnded, { KeyCode = engine.types.Enum.KeyCode.Escape })
		Verify.expect(calls):toBe(0)
		Verify.expect(dismissed):toBe(1)
		Verify.expect(shown:peek()):toBe(false)
		stop()
		runtime:dispose()
	end)

	harness:case("F-024 duplicate command keys are rejected", function()
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local UI = Facet.controls(runtime, { types = engine.types })
		local Host = Facet.host(runtime)
		local ok, message = pcall(function()
			runtime.mount(function()
				local root = Host.Frame {}
				UI.commandScope(root, {
					targets = {},
					commands = {
						{ id = "First", keys = { "A" }, onInvoke = function() end },
						{ id = "Second", keys = { "A" }, onInvoke = function() end },
					},
				})
				return root
			end, engine.new("ScreenGui"))
		end)
		Verify.expect(ok):toBe(false)
		Verify.expect(string.find(tostring(message), "keys belong to one command", 1, true) ~= nil):toBe(true)
		runtime:dispose()
	end)
end
