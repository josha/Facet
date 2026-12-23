--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Facet = require("../src")
local engineLib = require("./lib/native_engine")
local Commands = require("../src/ui/command_types")
type Scope = Commands.CommandScope<number>
type Spec = Commands.CommandSpec<number>
return function(harness: Verify.Harness)
	harness:suite("command scope", function()
		harness:case("F-024 one board command chooses one duplicate letter and text entry wins", function()
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local input, gui = engine.new("UserInputService"), engine.new("GuiService")
			local focused: TextBox? = nil
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return focused
			end)
			local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
			local Host = Facet.host(runtime)
			local scope: Scope?
			local first: GuiObject?, second: GuiObject?, chat: TextBox?
			local letters, placed, returned = { "A", "A" }, 0, 0
			local stop = runtime.mount(function()
				local a = UI.Button "First" { label = "First cell" }
				local b = UI.Button "Second" { label = "Second cell" }
				local text = UI.TextInput "Chat" { value = Facet.Compose.cell(""), placeholder = "Chat" }
				local root = Host.Frame { a, b, text }
				first, second = a, b
				chat = if text:IsA("TextBox") then text else text:FindFirstChildWhichIsA("TextBox", true) :: TextBox?
				local targets: { Facet.CommandTarget<number> } = { { key = 1, node = a }, { key = 2, node = b } }
				local spec: Spec = {
					targets = targets,
					commands = {
						{
							id = "Letter",
							keys = { "A", "ButtonX" },
							onInvoke = function(key: number)
								Verify.expect(key):toBe(1)
								table.remove(letters, 1)
								placed += 1
							end,
						},
						{
							id = "Recall",
							keys = { "Backspace", "ButtonY" },
							onInvoke = function(key: number)
								Verify.expect(key):toBe(2)
								table.insert(letters, "A")
								returned += 1
							end,
						},
					},
				}
				scope = UI.commandScope(root, spec)
				return root
			end, engine.new("ScreenGui"))
			local commands = assert(scope)
			Verify.expect(commands.focus(1)):toBe(true)
			Verify.expect(gui.SelectedObject):toBe(first)
			local press = (commands.actions.Letter.Pressed :: unknown) :: { Fire: (unknown) -> () }
			local release = (commands.actions.Letter.Released :: unknown) :: { Fire: (unknown) -> () }
			press:Fire()
			release:Fire()
			Verify.expect(placed):toBe(1)
			Verify.expect(#letters):toBe(1)
			focused = chat
			Nodes.fire(input.TextBoxFocused, chat)
			Verify.expect(commands.actions.Letter.Enabled):toBe(false)
			press:Fire()
			release:Fire()
			Verify.expect(placed):toBe(1)
			focused = nil
			Nodes.fire(input.TextBoxFocusReleased, chat)
			gui.SelectedObject = second
			Verify.expect(commands.current:peek()):toBe(2)
			local recall = (commands.actions.Recall.Pressed :: unknown) :: { Fire: (unknown) -> () }
			recall:Fire()
			Verify.expect(returned):toBe(1)
			Verify.expect(#letters):toBe(2)
			commands.clear()
			Verify.expect(gui.SelectedObject):toBe(nil)
			press:Fire()
			Verify.expect(placed):toBe(1)
			Verify.expect(commands.focus(99)):toBe(false)
			local root = assert(first).Parent :: GuiObject
			local parent = root.Parent
			root.Parent = nil
			Verify.expect(commands.focus(1)):toBe(false)
			Verify.expect(commands.current:peek()):toBe(nil)
			root.Parent = parent
			stop()
			Verify.expect(commands.focus(1)):toBe(false)
			runtime:dispose()
		end)
		for _, binding in
			{ { key = "A", capture = false }, { key = "Left", capture = true }, { key = "DPadLeft", capture = true } }
		do
			harness:case(
				"typing commands retain native focus and restore navigation during chat: " .. binding.key,
				function()
					local engine = engineLib.new()
					local runtime = Facet.Roblox.createRuntime(engine)
					local input, gui = engine.new("UserInputService"), engine.new("GuiService")
					local chat: TextBox? = nil
					local held: { [string]: boolean } = {}
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return chat
					end)
					engine.environment.fakeOn(input, "IsKeyDown", function(_, key: Enum.KeyCode)
						return held[key.Name] == true
					end)
					engine.environment.fakeOn(input, "IsGamepadButtonDown", function(_, _, key: Enum.KeyCode)
						return held[key.Name] == true
					end)
					input.InputBegan:Connect(function(event: InputObject)
						held[event.KeyCode.Name] = true
					end)
					input.InputEnded:Connect(function(event: InputObject)
						held[event.KeyCode.Name] = nil
					end)
					local UI =
						Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
					local Host = (
						runtime.constructors :: unknown
					) :: typeof(require("../tools/typecheck/aliases").RobloxHost)
					local scope: Scope?
					local target: GuiObject?
					local outside = engine.new("TextButton")
					local calls = 0
					local stop = runtime.mount(function()
						local cell = UI.Button "Cell" { label = "Cell", NextSelectionLeft = outside }
						target = cell
						local root = Host.Frame { cell }
						local targets: { Facet.CommandTarget<number> } = { { key = 1, node = cell } }
						scope = UI.commandScope(root, {
							targets = targets,
							commands = {
								{
									id = "Letter",
									keys = { binding.key },
									onInvoke = function()
										calls += 1
									end,
								},
							},
						})
						return root
					end, engine.new("ScreenGui"))
					local commands, cell = assert(scope), assert(target)
					Verify.expect(commands.focus(1)):toBe(true)
					Verify.expect(cell.NextSelectionLeft):toBe(if binding.capture then cell else outside)
					Verify.expect(cell.NextSelectionRight == cell):toBe(false)
					local event = {
						KeyCode = if binding.key == "A"
							then engine.types.Enum.KeyCode.A
							elseif binding.key == "Left" then engine.types.Enum.KeyCode.Left
							else engine.types.Enum.KeyCode.DPadLeft,
						UserInputType = if binding.key == "DPadLeft"
							then engine.types.Enum.UserInputType.Gamepad1
							else engine.types.Enum.UserInputType.Keyboard,
					}
					Nodes.fire(input.InputBegan, event)
					Verify.expect(cell.NextSelectionLeft):toBe(cell)
					local pressed = (commands.actions.Letter.Pressed :: unknown) :: { Fire: (unknown) -> () }
					pressed:Fire()
					Verify.expect(calls):toBe(1)
					Nodes.fire(input.InputEnded, event)
					Verify.expect(cell.NextSelectionLeft):toBe(if binding.capture then cell else outside)
					Nodes.fire(input.InputBegan, event)
					Verify.expect(cell.NextSelectionLeft):toBe(cell)
					Verify.expect(calls):toBe(2)
					chat = engine.new("TextBox")
					Nodes.fire(input.TextBoxFocused, chat)
					Verify.expect(cell.NextSelectionLeft):toBe(outside)
					Nodes.fire(input.InputBegan, event)
					Verify.expect(calls):toBe(2)
					Nodes.fire(input.InputEnded, event)
					chat = nil
					Nodes.fire(input.TextBoxFocusReleased, nil)
					Verify.expect(cell.NextSelectionLeft):toBe(if binding.capture then cell else outside)
					pressed:Fire()
					Nodes.fire(input.InputBegan, event)
					Verify.expect(calls):toBe(3)
					Verify.expect(cell.NextSelectionLeft):toBe(cell)
					stop()
					Verify.expect(cell.NextSelectionLeft):toBe(outside)
					runtime:dispose()
				end
			)
		end
		harness:case("letter commands keep the advanced cell when native navigation runs before InputBegan", function()
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local input, gui = engine.new("UserInputService"), engine.new("GuiService")
			local down = false
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return nil
			end)
			engine.environment.fakeOn(input, "IsKeyDown", function(_, key: Enum.KeyCode)
				return down and key == engine.types.Enum.KeyCode.A
			end)
			local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
			local scope: Scope?
			local first: GuiObject?, second: GuiObject?
			local placed: { number } = {}
			local stop = runtime.mount(function()
				local a = UI.Button "First" { label = "First cell" }
				local b = UI.Button "Second" { label = "Second cell", NextSelectionLeft = Facet.Compose.static(a) }
				first, second = a, b
				local root = UI.HStack { a, b }
				local targets: { Facet.CommandTarget<number> } = { { key = 1, node = a }, { key = 2, node = b } }
				scope = UI.commandScope(root, {
					targets = targets,
					commands = {
						{
							id = "Letter",
							keys = { "A" },
							onInvoke = function(key: number)
								table.insert(placed, key)
								assert(scope).focus(math.min(2, key + 1))
							end,
						},
					},
				})
				return root
			end, engine.new("ScreenGui"))
			local commands = assert(scope)
			local event =
				{ KeyCode = engine.types.Enum.KeyCode.A, UserInputType = engine.types.Enum.UserInputType.Keyboard }
			commands.focus(1)
			down = true
			Nodes.fire(input.InputBegan, event)
			down = false
			Nodes.fire(input.InputEnded, event)
			Verify.expect(gui.SelectedObject):toBe(second)
			down = true
			gui.SelectedObject = first
			Nodes.fire(input.InputBegan, event)
			down = false
			Nodes.fire(input.InputEnded, event)
			Verify.expect(#placed):toBe(2)
			Verify.expect(placed[1]):toBe(1)
			Verify.expect(placed[2]):toBe(2)
			Verify.expect(gui.SelectedObject):toBe(second)
			gui.SelectedObject = first
			Verify.expect(commands.current:peek()):toBe(1)
			stop()
			runtime:dispose()
		end)
		harness:case("a W command leaves selection links unpinned and DPadDown reaches the neighbour below", function()
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local input, gui = engine.new("UserInputService"), engine.new("GuiService")
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return nil
			end)
			local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
			local scope: Scope?
			local target: GuiObject?, below: GuiObject?
			local calls = 0
			local stop = runtime.mount(function()
				local neighbour = UI.Button "Below" { label = "Below" }
				local cell = UI.Button "Cell" { label = "Cell" }
				cell.NextSelectionDown = neighbour
				target, below = cell, neighbour
				local root = UI.Grid { columns = 1, cell, neighbour }
				local targets: { Facet.CommandTarget<number> } = { { key = 1, node = cell } }
				scope = UI.commandScope(root, {
					targets = targets,
					commands = {
						{
							id = "Letter",
							keys = { "W" },
							onInvoke = function()
								calls += 1
							end,
						},
					},
				})
				return root
			end, engine.new("ScreenGui"))
			local commands, cell, neighbour = assert(scope), assert(target), assert(below)
			Verify.expect(commands.focus(1)):toBe(true)
			Verify.expect(cell.NextSelectionUp == cell):toBe(false)
			Verify.expect(cell.NextSelectionDown):toBe(neighbour)
			Verify.expect(cell.NextSelectionLeft == cell):toBe(false)
			Verify.expect(cell.NextSelectionRight == cell):toBe(false)
			local letter = {
				KeyCode = engine.types.Enum.KeyCode.W,
				UserInputType = engine.types.Enum.UserInputType.Keyboard,
			}
			Nodes.fire(input.InputBegan, letter)
			Verify.expect(cell.NextSelectionUp):toBe(cell)
			Verify.expect(cell.NextSelectionDown):toBe(neighbour)
			Nodes.fire(input.InputEnded, letter)
			Verify.expect(cell.NextSelectionUp == cell):toBe(false)
			Verify.expect(calls):toBe(1)
			local nativeDown = input.InputBegan:Connect(function(event: { KeyCode: Enum.KeyCode })
				if event.KeyCode == engine.types.Enum.KeyCode.DPadDown then
					local selected: GuiObject? = gui.SelectedObject
					if selected and selected.NextSelectionDown then
						gui.SelectedObject = selected.NextSelectionDown
					end
				end
			end)
			Nodes.fire(input.InputBegan, {
				KeyCode = engine.types.Enum.KeyCode.DPadDown,
				UserInputType = engine.types.Enum.UserInputType.Gamepad1,
			})
			Verify.expect(gui.SelectedObject):toBe(neighbour)
			Verify.expect(calls):toBe(1)
			nativeDown:Disconnect()
			stop()
			runtime:dispose()
		end)
		harness:case(
			"a letter that native navigation handled first runs its command once on the original target and keeps the selection",
			function()
				for _, letter in { "D", "A", "W" } do
					local engine = engineLib.new()
					local runtime = Facet.Roblox.createRuntime(engine)
					local input, gui = engine.new("UserInputService"), engine.new("GuiService")
					local down: string? = nil
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return nil
					end)
					engine.environment.fakeOn(input, "IsKeyDown", function(_, key: Enum.KeyCode)
						return key.Name == down
					end)
					local UI =
						Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
					local scope: Scope?
					local cells: { GuiObject } = {}
					local outside: GuiObject?
					local ran: { string } = {}
					local stop = runtime.mount(function()
						local above = UI.Button "Above" { label = "Above" }
						local t1 = UI.Button "T1" { label = "One" }
						local t2 = UI.Button "T2" { label = "Two" }
						local t3 = UI.Button "T3" { label = "Three" }
						t2.NextSelectionLeft, t2.NextSelectionRight, t2.NextSelectionUp = t1, t3, above
						cells, outside = { t1, t2, t3 }, above
						local root = UI.HStack { t1, t2, t3 }
						local targets: { Facet.CommandTarget<number> } =
							{ { key = 1, node = t1 }, { key = 2, node = t2 }, { key = 3, node = t3 } }
						local commands: { Commands.Command<number> } = {}
						for _, id in { "D", "A", "W" } do
							table.insert(commands, {
								id = id,
								keys = { id },
								onInvoke = function(key: number)
									table.insert(ran, `{id}{key}`)
								end,
							})
						end
						scope = UI.commandScope(root, { targets = targets, commands = commands })
						return Facet.host(runtime).Frame { above, root }
					end, engine.new("ScreenGui"))
					local commands = assert(scope)
					Verify.expect(commands.focus(2)):toBe(true)
					local moved = if letter == "D" then cells[3] elseif letter == "A" then cells[1] else assert(outside)
					local event = {
						KeyCode = assert(engine.types.Enum.KeyCode:FromName(letter)),
						UserInputType = engine.types.Enum.UserInputType.Keyboard,
					}
					down = letter
					gui.SelectedObject = moved
					Nodes.fire(input.InputBegan, event, true)
					down = nil
					Nodes.fire(input.InputEnded, event, true)
					Verify.expect(
						`{letter}: {table.concat(ran, ",")} on {gui.SelectedObject and gui.SelectedObject.Name}`
					)
						:toBe(`{letter}: {letter}2 on T2`)
					stop()
					runtime:dispose()
				end
			end
		)
		harness:case("Escape and Tab stay bound on a command's own action", function()
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local input, gui = engine.new("UserInputService"), engine.new("GuiService")
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return nil
			end)
			local UI = Facet.controls(runtime, { types = engine.types, userInputService = input, guiService = gui })
			local scope: Scope?
			local stop = runtime.mount(function()
				local cell = UI.Button "Cell" { label = "Cell" }
				local root = UI.HStack { cell }
				scope = UI.commandScope(root, {
					targets = { { key = 1, node = cell } },
					commands = {
						{ id = "Back", keys = { "Escape", "ButtonB" }, onInvoke = function() end },
						{ id = "Only", keys = { "Tab" }, onInvoke = function() end },
					},
				})
				return root
			end, engine.new("ScreenGui"))
			local function bound(action: InputAction): string
				local names = {}
				for _, child in action:GetChildren() do
					if child:IsA("InputBinding") then
						table.insert(names, child.KeyCode.Name)
					end
				end
				return table.concat(names, ",")
			end
			local commands = assert(scope)
			Verify.expect(`Back=[{bound(commands.actions.Back)}] Only=[{bound(commands.actions.Only)}]`)
				:toBe("Back=[Escape,ButtonB] Only=[Tab]")
			stop()
			runtime:dispose()
		end)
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
			local targets = Facet.Compose.cell({} :: { Facet.CommandTarget<number> })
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
			local event = (
				{
					UserInputType = engine.types.Enum.UserInputType.Touch,
					KeyCode = engine.types.Enum.KeyCode.A,
				} :: unknown
			) :: InputObject
			local began = (cell.InputBegan :: unknown) :: { Fire: (unknown, InputObject) -> () }
			began:Fire(event)
			Verify.expect(gui.SelectedObject):toBe(cell)
			Verify.expect(inner.current:peek()):toBe(7)
			Verify.expect(outer.actions.Outer.Enabled):toBe(false)
			local outerPress = (outer.actions.Outer.Pressed :: unknown) :: { Fire: (unknown) -> () }
			local innerPress = (inner.actions.Inner.Pressed :: unknown) :: { Fire: (unknown) -> () }
			outerPress:Fire()
			innerPress:Fire()
			Verify.expect(outerCalls):toBe(0)
			Verify.expect(innerCalls):toBe(1)
			local innerRelease = (inner.actions.Inner.Released :: unknown) :: { Fire: (unknown) -> () }
			innerRelease:Fire()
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
				assert(scope).actions.Cancel.Parent and (assert(scope).actions.Cancel.Parent :: InputContext).Priority
			)
				:toBe(1500)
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
	end)
end
