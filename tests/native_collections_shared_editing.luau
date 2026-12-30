--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")
local Facet = require("../src")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local FixtureCollectionTypes = require("../src/ui/collection_types")
	local FixtureCollectionProps = require("../src/ui/collection_props")
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local records = require("./native_collections_fixtures").records
	local key = require("./native_collections_fixtures").key

	describe("shared container editing", function()
		local scenario = Cases.bdd(it, "native_collections::shared container editing::")
		scenario("replaces plain selection and toggles only in explicit edit mode across all containers", function()
			for _, kind in { "VirtualList", "VirtualGrid", "Table" } do
				local engine, runtime, UI, target = setup()
				local selection, editing = Compose.cell({}), Compose.cell(false)
				local stop, node = Nodes.mount(runtime, function()
					local spec: { [string]: unknown } = {
						from = records(3),
						key = key,
						selection = selection,
						selectionMode = "multiple",
						editing = editing,
						mode = "all",
						render = function(): GuiObject
							return Facet.host(runtime).Frame({})
						end,
					}
					if kind == "Table" then
						spec.columns = { { id = "label", label = "Label", width = 100 } }
						spec.mode, spec.render = nil, nil
					end
					return Nodes.method(UI, kind)(spec)
				end, target, "GuiObject")
				local body = Nodes.as(if kind == "Table" then node:FindFirstChild("Body") else node, "ScrollingFrame")
				engine.environment.poke(
					VerifyRoblox.assertInstance(body),
					"AbsoluteWindowSize",
					engine.types.Vector2.new(300, 200)
				)
				local inputs: { Enum.UserInputType | boolean } = {
					engine.types.Enum.UserInputType.Touch,
					engine.types.Enum.UserInputType.Gamepad1,
					engine.types.Enum.UserInputType.Keyboard,
					engine.types.Enum.UserInputType.MouseButton1,
					false,
				}
				for _, inputType in inputs do
					local input = if inputType then { UserInputType = inputType } else nil
					local function tap(id: number)
						Nodes.fire(
							Nodes.as(
								Nodes.as(body:FindFirstChild(tostring(id), true), "Frame")
									:FindFirstChild("RowHit", true),
								"TextButton"
							).Activated,
							input,
							0
						)
					end
					selection:set({})
					tap(1)
					tap(2)
					expect((selection:peek())):toEqual({ [2] = true })
					tap(2)
					expect((selection:peek())):toEqual({ [2] = true })
					editing:set(true)
					tap(1)
					expect((selection:peek())):toEqual({ [1] = true, [2] = true })
					tap(2)
					expect((selection:peek())):toEqual({ [1] = true })
					editing:set(false)
					expect((selection:peek())):toEqual({ [1] = true })
					tap(3)
					expect((selection:peek())):toEqual({ [3] = true })
				end
				stop()
				runtime:dispose()
			end
		end)

		scenario("keeps rejected drafts through remount and cancels to the latest model value", function()
			local engine, runtime, UI, target = setup()
			local value, draft = Compose.cell("Alpha"), Compose.cell<<FixtureCollectionTypes.CellDraft?>>(nil)
			local accept, commits = false, 0
			local function mount()
				local stop, node = Nodes.mount(runtime, function()
					return UI.CellEditor {
						editor = "text",
						value = value,
						draft = draft,
						validate = function(v)
							return if v == "" then "Required" else nil
						end,
						onChange = function(v: unknown)
							assert(type(v) == "string")
							commits += 1
							if accept then
								value:set(v)
							end
						end,
					}
				end, target, "Frame")
				require("../src/ui/activation").edits(node)[1].onActivate()
				return stop, assert(node:FindFirstChildWhichIsA("TextBox", true))
			end
			local stop, field = mount()
			Nodes.fire(field.Focused)
			field.Text = "Beta"
			Nodes.fire(field.FocusLost, true)
			expect(commits):toBe(1)
			expect((value:peek())):toBe("Alpha")
			expect(assert(draft:peek()).text):toBe("Beta")
			expect(assert(draft:peek()).error ~= nil):toBe(true)
			stop()
			stop, field = mount()
			expect(field.Text):toBe("Beta")
			value:set("Remote")
			expect(field.Text):toBe("Beta")
			Nodes.fire(field.Focused)
			Nodes.fire(field.FocusLost, false, { KeyCode = engine.types.Enum.KeyCode.Escape })
			expect((draft:peek())):toBe(nil)
			expect(field.Text):toBe("Remote")
			accept = true
			Nodes.fire(field.Focused)
			field.Text = "Saved"
			Nodes.fire(field.FocusLost, true)
			expect((value:peek())):toBe("Saved")
			expect((draft:peek())):toBe(nil)
			stop()
		end)

		scenario("does not focus an editing field outside its ancestor clipping window", function()
			local engine, runtime, UI, target, gui = setup()
			local clip = engine.new("Frame")
			clip.Parent = target
			clip.ClipsDescendants = true
			engine.environment.poke(VerifyRoblox.assertInstance(clip), "AbsolutePosition", engine.types.Vector2.zero)
			engine.environment.poke(
				VerifyRoblox.assertInstance(clip),
				"AbsoluteSize",
				engine.types.Vector2.new(430, 874)
			)
			local editing = Compose.cell(false)
			local stop, mounted = Nodes.mount(runtime, function()
				return UI.CellEditor {
					editor = "text",
					value = "Coast",
					editing = editing,
					onChange = function() end,
				}
			end, clip, "Frame")
			local node = Nodes.as(mounted, "Frame")
			editing:set(true)
			local field = Nodes.as(assert(node:FindFirstChildWhichIsA("TextBox", true)), "TextBox")
			editing:set(false)
			gui.SelectedObject = nil
			engine.environment.poke(
				VerifyRoblox.assertInstance(field),
				"AbsolutePosition",
				engine.types.Vector2.new(-121.67, 837)
			)
			engine.environment.poke(
				VerifyRoblox.assertInstance(field),
				"AbsoluteSize",
				engine.types.Vector2.new(20, 30)
			)
			editing:set(true)
			expect(field:IsFocused()):toBe(false)
			expect(gui.SelectedObject):toBeNil()
			engine.environment.poke(
				VerifyRoblox.assertInstance(field),
				"AbsolutePosition",
				engine.types.Vector2.new(32, 100)
			)
			engine.heartbeat:Fire(1 / 60)
			expect(field:IsFocused()):toBe(true)
			expect(gui.SelectedObject):toBe(field)
			local hit = Nodes.as(assert(node:FindFirstChild("EditLabel", true)), "TextButton")
			engine.environment.poke(
				VerifyRoblox.assertInstance(hit),
				"AbsolutePosition",
				engine.types.Vector2.new(32, 100)
			)
			engine.environment.poke(VerifyRoblox.assertInstance(hit), "AbsoluteSize", engine.types.Vector2.new(61, 44))
			editing:set(false)
			expect(gui.SelectedObject):toBe(hit)
			editing:set(true)
			engine.environment.poke(
				VerifyRoblox.assertInstance(field),
				"AbsolutePosition",
				engine.types.Vector2.new(-121.67, 837)
			)
			engine.environment.poke(
				VerifyRoblox.assertInstance(hit),
				"AbsolutePosition",
				engine.types.Vector2.new(-121.67, 837)
			)
			editing:set(false)
			expect(gui.SelectedObject):toBeNil()
			stop()
			runtime:dispose()
		end)

		scenario("keeps inline editors compact on pointer input and enlarges their input target for touch", function()
			local engine, runtime, UI, target, _, ctx = setup({ userInputService = { MouseEnabled = true } })
			local enabled = Compose.cell(true)
			local stop, node = Nodes.mount(runtime, function()
				return UI.CellEditor {
					editor = "text",
					value = "Alpha",
					enabled = enabled,
					onChange = function() end,
				}
			end, target, "Frame")
			require("../src/ui/activation").edits(node)[1].onActivate()
			local hit = Nodes.as(node:FindFirstChild("Input+target", true), "Frame")
			local compactHeight = hit.Size.Y.Offset
			local input = assert(ctx.config.userInputService)
			expect(compactHeight < 44):toBe(true)
			engine.environment.poke(
				VerifyRoblox.assertInstance(input),
				"PreferredInput",
				engine.types.Enum.PreferredInput.Touch
			)
			expect(hit.Size.Y.Offset >= 44):toBe(true)
			engine.environment.poke(
				VerifyRoblox.assertInstance(input),
				"PreferredInput",
				engine.types.Enum.PreferredInput.Gamepad
			)
			expect(hit.Size.Y.Offset >= 44):toBe(true)
			engine.environment.poke(
				VerifyRoblox.assertInstance(input),
				"PreferredInput",
				engine.types.Enum.PreferredInput.KeyboardAndMouse
			)
			expect(hit.Size.Y.Offset):toBe(compactHeight)
			enabled:set(false)
			require("../src/ui/activation").edits(node)[1].onActivate()
			local field = assert(node:FindFirstChildWhichIsA("TextBox", true))
			expect(field.TextEditable):toBe(false)
			expect(field.Selectable):toBe(false)
			expect(field.Interactable):toBe(false)
			expect((field:GetAttribute("readOnly"))):toBe(true)
			expect(hit.Size.Y.Offset):toBe(compactHeight)
			stop()
			runtime:dispose()
		end)

		scenario("does not save an unfinished draft when its cell is removed", function()
			local _, runtime, UI, target = setup()
			local draft, commits = Compose.cell<<FixtureCollectionTypes.CellDraft?>>(nil), 0
			local stop, node = Nodes.mount(runtime, function()
				return UI.CellEditor {
					editor = "text",
					value = "Alpha",
					draft = draft,
					onChange = function()
						commits += 1
					end,
				}
			end, target, "Frame")
			require("../src/ui/activation").edits(node)[1].onActivate()
			local field = assert(node:FindFirstChildWhichIsA("TextBox", true))
			Nodes.fire(field.Focused)
			field.Text = "Unfinished"
			stop()
			expect(commits):toBe(0)
			expect(assert(draft:peek()).text):toBe("Unfinished")
		end)

		scenario("commits clamped numbers and keeps pending text until the model confirms it", function()
			local _, runtime, UI, target = setup()
			local value, draft, busy =
				Compose.cell(5), Compose.cell<<FixtureCollectionTypes.CellDraft?>>(nil), Compose.cell(false)
			local proposed
			local stop, node = Nodes.mount(runtime, function()
				return UI.CellEditor {
					editor = "number",
					value = value,
					draft = draft,
					busy = busy,
					min = 0,
					max = 10,
					onChange = function(v: unknown)
						assert(type(v) == "number")
						proposed = v
						busy:set(true)
					end,
				}
			end, target, "Frame")
			require("../src/ui/activation").edits(node)[1].onActivate()
			local field = assert(node:FindFirstChildWhichIsA("TextBox", true))
			Nodes.fire(field.Focused)
			field.Text = "25"
			Nodes.fire(field.FocusLost, true)
			expect(proposed):toBe(10)
			expect((value:peek())):toBe(5)
			expect(assert(draft:peek()).text):toBe("10")
			value:set(10)
			busy:set(false)
			expect((draft:peek())):toBe(nil)
			stop()
		end)
	end)

	describe("container presentation and shared cells", function()
		require("./native_collections_tile_reflow")(verifyHarness)
		require("./native_collections_toggle_cells")(verifyHarness)
	end)

	describe("input-aware collection commands", function()
		it("routes a shared selection delete including hidden records only through the focused collection", {
			id = "native_collections::input-aware collection commands::routes a shared selection delete including hidden records only through the focused collection",
			run = function()
				local engine, runtime, UI, target, gui = setup()
				local rows, selection = Compose.cell(records(3)), Compose.cell({ [2] = true, [3] = true })
				local proposals: { { view: number, keys: { number } } } = {}
				local nodes: { ScrollingFrame }, stops: { () -> () } = {}, {}
				for index = 1, 2 do
					local stop, node = Nodes.mount(runtime, function()
						local listSpec: FixtureCollectionProps.KeyedCollectionSpec<{ id: number, label: string }, number> =
							{
								from = { rows:peek()[1], rows:peek()[2] },
								selectionFrom = rows,
								key = key,
								mode = "all",
								selection = selection,
								selectionMode = "multiple",
								editing = true,
								deletable = true,
								onDelete = function(keys: { number })
									table.insert(proposals, { view = index, keys = keys })
								end,
								render = function(): GuiObject
									return Facet.host(runtime).Frame({})
								end,
							}
						return UI.VirtualList(listSpec)
					end, target, "ScrollingFrame")
					table.insert(nodes, node)
					table.insert(stops, assert(stop))
				end
				gui.SelectedObject = Nodes.as(
					Nodes.as(nodes[1]:FindFirstChild("2", true), "Frame"):FindFirstChild("RowHit", true),
					"TextButton"
				)
				for _, child in target:GetChildren() do
					if child.Name == "FacetDeleteRows" then
						Nodes.fire(Nodes.as(child:FindFirstChild("DeleteRows"), "InputAction").Pressed)
					end
				end
				expect(#proposals):toBe(1)
				expect(proposals[1].view):toBe(1)
				expect(proposals[1].keys):toEqual({ 2, 3 })
				for _, stop in stops do
					stop()
				end
			end,
		})
	end)
end
