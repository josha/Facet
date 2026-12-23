--!strict
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	local Facet = require("../src")
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local engineLib = require("./lib/native_engine")
	local expect = Verify.expect

	local find = Nodes.find

	local function world(build: (Facet.Controls, Facet.Host) -> Compose.Node, theme: ThemePackage?)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function()
			return nil
		end)
		local UI = Facet.controls(runtime, {
			types = engine.types,
			theme = theme,
			services = { GuiService = gui, UserInputService = input },
			guiService = gui,
		})
		local screen = engine.new("ScreenGui")
		local stop = runtime.mount(function()
			return build(UI, Facet.host(runtime))
		end, screen)
		return { engine = engine, gui = gui, input = input, screen = screen, stop = stop, E = engine.types.Enum }
	end

	type World = typeof(world(nil :: never))

	local function action(w: World, name: string): InputAction?
		for _, child in w.screen:GetChildren() do
			if child:IsA("InputContext") and child.Enabled then
				local found = child:FindFirstChild(name)
				if found then
					return Nodes.as(found, "InputAction")
				end
			end
		end
		return nil
	end

	local function tagWorld(theme: ThemePackage?, rung: ("xsmall" | "compact" | "regular" | "large")?)
		local state = { selected = Compose.cell(false), editing = Compose.cell(false), removes = 0 }
		local w = world(function(UI)
			return UI.Chip "Tag" {
				label = "Rain",
				selected = state.selected,
				editing = state.editing,
				controlSize = rung,
				onRemove = function()
					state.removes += 1
				end,
			}
		end, theme)
		return Nodes.extend(w, { state = state, tag = Nodes.get(w.screen, "Tag", "TextButton") })
	end

	type TagWorld = typeof(tagWorld())

	local function activate(w: TagWorld, input: string)
		if input == "pointer" or input == "touch" then
			Nodes.fire(w.tag.Activated, {
				UserInputType = if input == "pointer" then w.E.UserInputType.MouseButton1 else w.E.UserInputType.Touch,
			}, 1)
		else
			w.gui.SelectedObject = w.tag
			local found = Nodes.as(action(w, "Activate"), "InputAction")
			Nodes.fire(found.Pressed)
			Nodes.fire(found.Released)
		end
	end

	verifyHarness:suite("native Chip edit mode", function()
		for _, input in { "pointer", "touch", "keyboard", "gamepad" } do
			verifyHarness:case(
				"a tag selects with no mark; editing shows the mark in its plate and activation removes, via " .. input,
				{
					id = "native_chip_edit::"
						.. "native Chip edit mode"
						.. "::"
						.. "a tag selects with no mark; editing shows the mark in its plate and activation removes, via "
						.. input,
					run = function()
						local w = tagWorld()
						local mark = Nodes.as(find(w.tag, "Remove"), "TextLabel")
						expect(mark.Visible):toBe(false)
						activate(w, input)
						expect(`{w.state.selected:peek()} {w.state.removes}`):toBe("true 0")
						w.state.editing:set(true)
						expect(mark.Visible):toBe(true)
						expect((mark:IsDescendantOf(w.tag))):toBe(true)
						expect((mark:IsA("TextLabel"))):toBe(true)
						expect((w.tag:GetAttribute("AccessibleLabel"))):toBe("Remove Rain")
						activate(w, input)
						expect(`{w.state.selected:peek()} {w.state.removes}`):toBe("true 1")
						w.stop()
					end,
				}
			)
		end

		verifyHarness:case("Delete and Backspace remove the focused tag only while editing", {
			id = "native_chip_edit::native Chip edit mode::Delete and Backspace remove the focused tag only while editing",
			run = function()
				for _, key in { "Delete", "Backspace" } do
					local w = tagWorld()
					w.gui.SelectedObject = w.tag
					expect(`{key} resting {action(w, "RemoveChip") == nil}`):toBe(`{key} resting true`)
					w.state.editing:set(true)
					local remove = Nodes.as(action(w, "RemoveChip"), "InputAction")
					local keys = {}
					for _, binding in remove:GetChildren() do
						table.insert(keys, Nodes.as(binding, "InputBinding").KeyCode.Name)
					end
					table.sort(keys)
					expect((table.concat(keys, " "))):toBe("Backspace ButtonX Delete")
					Nodes.fire(remove.Pressed)
					Nodes.fire(remove.Released)
					expect(`{key} editing {w.state.removes}`):toBe(`{key} editing 1`)
					w.stop()
				end
			end,
		})

		verifyHarness:case("Delete or Backspace on the last of N tags removes exactly one and lands on the new last", {
			id = "native_chip_edit::native Chip edit mode::Delete or Backspace on the last of N tags removes exactly one and lands on the new last",
			run = function()
				for _, key in { "Delete", "Backspace", "ButtonX" } do
					for _, n in { 3, 2 } do
						local all = { "A", "B", "C" }
						local items = Compose.cell(table.move(all, 1, n, 1, {}))
						local w = world(function(UI, Host)
							return Host.Frame {
								Name = "Tokens",
								Compose.keyed({
									from = items,
									render = function(current, index): GuiObject
										local id = current:peek()
										return UI.Chip {
											Name = id,
											label = id,
											LayoutOrder = index,
											onRemove = function()
												local nextItems = table.clone(items:peek())
												table.remove(nextItems, table.find(nextItems, id) :: number)
												items:set(nextItems)
											end,
										}
									end,
								}),
							}
						end)
						w.screen.Parent = w.engine.new("DataModel")
						w.gui.SelectedObject = Nodes.as(find(w.screen, all[n]), "TextButton")
						local remove = Nodes.as(action(w, "RemoveChip"), "InputAction")
						remove:Fire(true)
						local landed = w.gui.SelectedObject
						local again = Nodes.as(action(w, "RemoveChip"), "InputAction")
						expect(again ~= remove):toBe(true)
						expect((again:GetState())):toBe(false)
						again:Fire(false)
						expect(`{key} last of {n}: {#items:peek()} left, focus {landed and landed.Name}`):toBe(
							`{key} last of {n}: {n - 1} left, focus {all[n - 1]}`
						)
						again:Fire(true)
						expect(`{key} next press of {n}: {#items:peek()} left`):toBe(
							`{key} next press of {n}: {n - 2} left`
						)
						w.stop()
					end
				end
			end,
		})

		verifyHarness:case("a removal key that is still down does not remove the next tag too", {
			id = "native_chip_edit::native Chip edit mode::a removal key that is still down does not remove the next tag too",
			run = function()
				local items = Compose.cell({ "A", "B", "C" })
				local w = assert(world(function(UI, Host)
					return Host.Frame {
						Name = "Tokens",
						Compose.keyed({
							from = items,
							render = function(current, index): GuiObject
								local id = current:peek()
								return UI.Chip {
									Name = id,
									label = id,
									LayoutOrder = index,
									onRemove = function()
										local nextItems = table.clone(items:peek())
										table.remove(nextItems, assert(table.find(nextItems, id)))
										items:set(nextItems)
									end,
								}
							end,
						}),
					}
				end))
				local down = false
				w.engine.environment.fakeOn(w.input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
					return down and code == w.E.KeyCode.Delete
				end)
				w.screen.Parent = w.engine.new("DataModel")
				w.gui.SelectedObject = Nodes.as(find(w.screen, "C"), "TextButton")
				down = true
				Nodes.as(action(w, "RemoveChip"), "InputAction"):Fire(true)
				expect(assert(w.gui.SelectedObject).Name):toBe("B")
				assert(action(w, "RemoveChip")):Fire(true)
				expect(#items:peek()):toBe(2)
				down = false
				assert(action(w, "RemoveChip")):Fire(false)
				assert(action(w, "RemoveChip")):Fire(true)
				expect(#items:peek()):toBe(1)
				w.stop()
			end,
		})

		verifyHarness:case("a removal keeps the focus in the row when the engine moves it to another control first", {
			id = "native_chip_edit::native Chip edit mode::a removal keeps the focus in the row when the engine moves it to another control first",
			run = function()
				local items = Compose.cell({ "A", "B", "C" })
				local w = world(function(UI, Host)
					return Host.Frame {
						UI.Button "Other" { label = "Other" },
						Host.Frame "Tokens" {
							Compose.keyed({
								from = items,
								render = function(current, index): GuiObject
									local id = current:peek()
									return UI.Chip {
										Name = id,
										label = id,
										LayoutOrder = index,
										onRemove = function()
											local nextItems = table.clone(items:peek())
											table.remove(nextItems, assert(table.find(nextItems, id)))
											items:set(nextItems)
										end,
									}
								end,
							}),
						},
					}
				end)
				w.screen.Parent = w.engine.new("DataModel")
				local other = Nodes.as(find(w.screen, "Other"), "TextButton")
				local chip = Nodes.as(find(w.screen, "B"), "TextButton")
				w.gui.SelectedObject = chip
				chip.AncestryChanged:Connect(function()
					if chip.Parent == nil then
						w.gui.SelectedObject = other
					end
				end)
				local remove = Nodes.as(action(w, "RemoveChip"), "InputAction")
				remove:Fire(true)
				remove:Fire(false)
				expect(assert(w.gui.SelectedObject).Name):toBe("C")
				w.gui.SelectedObject = other
				items:set({ "A" })
				expect(w.gui.SelectedObject):toBe(other)
				w.stop()
			end,
		})

		verifyHarness:case("a held removal does not repeat after an input change, and inherited disabled refuses it", {
			id = "native_chip_edit::native Chip edit mode::a held removal does not repeat after an input change, and inherited disabled refuses it",
			run = function()
				local calls, enabled = 0, Compose.cell(true)
				local w = world(function(UI, Host)
					return Host.Frame {
						Name = "Holder",
						UI.Chip "Token" {
							label = "Rain",
							enabled = enabled,
							onRemove = function()
								calls += 1
							end,
						},
					}
				end)
				local token = Nodes.as(find(w.screen, "Token"), "TextButton")
				local content = Nodes.as(find(token, "Content"), "Frame")
				expect(content.AnchorPoint.Y):toBe(0.5)
				expect(content.Position.Y.Scale):toBe(0.5)
				w.gui.SelectedObject = token
				local remove = Nodes.as(action(w, "RemoveChip"), "InputAction")
				Nodes.fire(remove.Pressed)
				expect(calls):toBe(1)
				w.engine.heartbeat:Fire(1)
				expect(calls):toBe(1)
				Nodes.fire(remove.Released)
				Nodes.as(find(w.screen, "Holder"), "Frame").Interactable = false
				Nodes.fire(token.Activated)
				expect(calls):toBe(1)
				Nodes.as(find(w.screen, "Holder"), "Frame").Interactable = true
				enabled:set(false)
				Nodes.fire(token.Activated)
				expect((action(w, "RemoveChip"))):toBeNil()
				expect(calls):toBe(1)
				w.stop()
			end,
		})
	end)
end
