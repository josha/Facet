--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	type Use = Compose.Use
	local Roblox = require("../src/vendor/compose/src/roblox")
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local world = require("./native_fields_fixtures").world
	local find = require("./native_fields_fixtures").find
	local refused = require("./native_fields_fixtures").refused

	describe("native field vocabulary", function()
		local case = Cases.bdd(it, "native_fields::native field vocabulary::")
		case("appearance paints the plate a published surface; a bound word repaints in place", function()
			for word, tag in
				typed<<{ [string]: string }>>({
					standard = "facet-field",
					contrast = "facet-control",
					utility = "facet-appearance-utility",
				})
			do
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = Compose.cell(""), appearance = word }
				end)
				expect(`{word}: {Nodes.as(find(w.node, "Input"), "Frame"):HasTag(tag)}`):toBe(`{word}: true`)
				w.stop()
			end
			local word = Compose.cell("standard")
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = Compose.cell(""), appearance = word }
			end)
			local plate = Nodes.as(find(w.node, "Input"), "Frame")
			word:set("contrast")
			expect((plate:HasTag("facet-control"))):toBe(true)
			expect((plate:HasTag("facet-field"))):toBe(false)
			word:set("utility")
			expect((plate:HasTag("facet-appearance-utility"))):toBe(true)
			expect(find(w.node, "Input") == plate):toBe(true)
			local ok, err = pcall(function()
				word:set("emphasis")
			end)
			expect(ok):toBe(false)
			expect(string.find(tostring(err), "standard | contrast | utility", 1, true) ~= nil):toBe(true)
			expect((plate:HasTag("facet-appearance-utility"))):toBe(true)
			w.stop()
		end)

		case("corners ride a native UICorner, and square is a radius of zero", function()
			local function corner(word: ("pill" | "square")?)
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = Compose.cell(""), corners = word, label = "Name" }
				end)
				local found = Nodes.maybe(find(w.node, "Input/Corners"), "UICorner")
				local radius = if found then found.CornerRadius else nil
				w.stop()
				return radius
			end
			expect(assert(corner("pill")).Scale):toBe(1)
			expect(assert(corner("square")).Scale):toBe(0)
			expect(assert(corner("square")).Offset):toBe(0)
			expect((corner(nil))):toBeNil()
		end)

		case("a named rung shrinks the plate, reserves a whole target, and the label still focuses", function()
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" {
					value = Compose.cell(""),
					controlSize = "compact",
					label = "Name",
				}
			end)
			local target = Nodes.as(find(w.node, "Input+target"), "Frame")
			local plate = Nodes.as(find(target, "Input"), "Frame")
			expect(plate.Size.Y.Offset):toBe(36)
			expect(plate.Size.Y.Offset < 44):toBe(true)
			expect(target.Size.Y.Offset >= 44):toBe(true)
			Nodes.fire(Nodes.as(find(w.node, "Label"), "TextButton").Activated)
			expect((Nodes.as(find(plate, "Field"), "TextBox"):IsFocused())):toBe(true)
			w.stop()
		end)

		case("an unknown chrome word is a build error that names the key", function()
			for key, bad in
				typed<<{
					[string]: unknown,
				}>>({
					appearance = "emphasis",
					corners = "rounded",
					requiredMark = "maybe",
					hint = 4,
					controlSize = "tiny",
				})
			do
				local err = refused(function(UI: FacetControls)
					local spec: Facet.TextInputCellProps = { value = Compose.cell("") }
					Nodes.merge(spec, { [key] = bad })
					return UI.TextInput(spec, "Name")
				end)
				expect(`{key}: {err ~= nil}`):toBe(`{key}: true`)
				expect(`{key}: {string.find(tostring(err), key, 1, true) ~= nil}`):toBe(`{key}: true`)
			end
		end)

		case("closing the screen leaves no field node or connection behind", function()
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local input = engine.new("UserInputService")
			local UI = Facet.controls(runtime, { types = engine.types, services = { UserInputService = input } })
			local screen = engine.new("ScreenGui")
			local before = engine.census()
			local stop = runtime.mount(function()
				return UI.NumberInput "Fee" {
					value = Compose.cell("1"),
					numericValue = Compose.cell(1),
					label = "Fee",
					hint = "Per lap",
					errorText = "Wrong",
					controlSize = "compact",
					stepButtons = true,
					prefix = "$",
					scrub = true,
					selectOnFocus = "all",
					min = 0,
					max = 9,
				}
			end, screen)
			stop()
			local after = engine.census()
			expect(#screen:GetChildren()):toBe(0)
			expect(after.connections):toBe(before.connections)
			expect(after.live - before.live):toBe(0)
			runtime:dispose()
		end)
	end)

	describe("native TextInput readOnly, selectOnFocus and visibleLines", function()
		local case = Cases.bdd(it, "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::")
		case("a read-only field keeps its stop and contrast, refuses every edit and commits nothing", function()
			local value, commits = Compose.cell("Ada"), 0
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" {
					value = value,
					readOnly = true,
					clearButtonMode = "always",
					onCommit = function()
						commits += 1
					end,
				}
			end)
			local field = Nodes.as(w.node, "TextBox")
			expect(field.TextEditable):toBe(false)
			expect(field.Selectable):toBe(true)
			expect((field:HasTag("facet-disabled"))):toBe(false)
			expect(Nodes.as(find(field, "Clear"), "TextButton").Visible):toBe(false)
			expect((field:GetAttribute("readOnly"))):toBe(true)
			field:CaptureFocus()
			field.Text = "xyz"
			expect((value:peek())):toBe("Ada")
			expect(field.Text):toBe("Ada")
			field:ReleaseFocus(true)
			expect(`{value:peek()} {commits}`):toBe("Ada 0")
			w.stop()
		end)

		case("a function readOnly flips live on the same editor, keeping the draft and the edit", function()
			local lock, value = Compose.cell(false), Compose.cell("Ada")
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" {
					value = value,
					readOnly = function(use: Use)
						return use(lock)
					end,
				}
			end)
			local field = Nodes.as(w.node, "TextBox")
			field:CaptureFocus()
			field.Text = "Ada!"
			expect((value:peek())):toBe("Ada!")
			lock:set(true)
			expect(w.node == field):toBe(true)
			expect(field.TextEditable):toBe(false)
			expect((field:IsFocused())):toBe(true)
			field.Text = "Ada!?"
			expect((value:peek())):toBe("Ada!")
			lock:set(false)
			expect(field.TextEditable):toBe(true)
			field.Text = "Ada!?"
			expect((value:peek())):toBe("Ada!?")
			w.stop()
		end)

		case("enabled and readOnly compose onto TextEditable in either order and recover", function()
			local enabled, lock = Compose.cell(true), Compose.cell(true)
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = Compose.cell(""), enabled = enabled, readOnly = lock }
			end)
			local field = Nodes.as(w.node, "TextBox")
			expect(field.TextEditable):toBe(false)
			expect(field.Interactable):toBe(true)
			expect(field.Selectable):toBe(true)
			enabled:set(false)
			expect(field.Interactable):toBe(false)
			expect(field.Selectable):toBe(false)
			lock:set(false)
			expect(field.TextEditable):toBe(false)
			enabled:set(true)
			expect(field.Interactable):toBe(true)
			expect(field.Selectable):toBe(true)
			expect(field.TextEditable):toBe(true)
			lock:set(true)
			enabled:set(false)
			lock:set(false)
			expect(field.TextEditable):toBe(false)
			enabled:set(true)
			expect(field.TextEditable):toBe(true)
			w.stop()
		end)

		case("readOnly refuses anything but a boolean", function()
			expect(refused(function(UI: FacetControls)
				local readOnly = "yes"
				local props: InputProps.TextInputCellProps = { value = Compose.cell("") }
				Nodes.merge(props, { readOnly = readOnly })
				return UI.TextInput "Name"(props)
			end) ~= nil):toBe(true)
		end)

		case(
			"the selectOnFocus policy lands on the same editor, live, and an illegal live word keeps the last",
			function()
				local policy = Compose.cell<<"all" | "end" | "none">>("all")
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = Compose.cell("12.5 km"), selectOnFocus = policy }
				end)
				local field = Nodes.as(w.node, "TextBox")
				expect((field:GetAttribute("selectOnFocus"))):toBe("all")
				policy:set("end")
				expect((field:GetAttribute("selectOnFocus"))):toBe("end")
				expect(w.node == field):toBe(true)
				local ok, err = pcall(function()
					Nodes.invoke(policy.set, policy, "everything")
				end)
				expect(ok):toBe(false)
				expect(string.find(tostring(err), "selectOnFocus: one of none | all | end", 1, true) ~= nil):toBe(true)
				expect((field:GetAttribute("selectOnFocus"))):toBe("end")
				field:CaptureFocus()
				expect(`{field.CursorPosition} {field.SelectionStart}`):toBe("8 -1")
				w.stop()
				local plain = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = Compose.cell("") }
				end)
				expect((plain.node:GetAttribute("selectOnFocus"))):toBeNil()
				plain.stop()
			end
		)

		case("an unknown initial selectOnFocus word fails before mount", function()
			local words: { number | string } = { "everything", 1 }
			for _, word in words do
				local err = refused(function(UI: FacetControls)
					local props: InputProps.TextInputCellProps = { value = Compose.cell("") }
					Nodes.merge(props, { selectOnFocus = word })
					return UI.TextInput "Name"(props)
				end)
				expect(`{tostring(word)} {err ~= nil}`):toBe(`{tostring(word)} true`)
			end
		end)

		case("the box is the count of lines it was told; one line is shorter and still multiline", function()
			local heights = {}
			for _, count in { 1, 3, 5 } do
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" {
						value = Compose.cell(""),
						multiline = true,
						visibleLines = count,
					}
				end)
				local viewport = Nodes.as(find(w.node, "Input/Viewport"), "ScrollingFrame")
				heights[count] = viewport.Size.Y.Offset
				expect(Nodes.as(find(viewport, "Measure/Flow/Field"), "TextBox").MultiLine):toBe(true)
				w.stop()
			end
			expect(`{heights[1] < heights[3]} {heights[3] < heights[5]}`):toBe("true true")
		end)

		case("past the count the box holds still while the editor grows inside it, on the same editor", function()
			local value = Compose.cell("")
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = value, multiline = true, visibleLines = 3 }
			end)
			local viewport = Nodes.as(find(w.node, "Input/Viewport"), "ScrollingFrame")
			local field = Nodes.as(find(viewport, "Measure/Flow/Field"), "TextBox")
			local before = viewport.Size
			value:set(string.rep("a line of notes\n", 20))
			expect(viewport.Size == before):toBe(true)
			expect(viewport.ClassName):toBe("ScrollingFrame")
			expect(viewport.AutomaticCanvasSize):toBe(w.E.AutomaticSize.None)
			expect(field.AutomaticSize):toBe(w.E.AutomaticSize.Y)
			local measure = Nodes.as(find(viewport, "Measure"), "Frame")
			expect(measure.AutomaticSize):toBe(w.E.AutomaticSize.None)
			expect(measure.Size.Y.Offset >= 10000):toBe(true)
			w.engine.environment.poke(
				assert(find(viewport, "Measure/Flow")),
				"AbsoluteSize",
				w.engine.types.Vector2.new(300, 420)
			)
			expect(viewport.CanvasSize.Y.Offset):toBe(420)
			expect(find(viewport, "Measure/Flow/Field") == field):toBe(true)
			w.stop()
		end)

		case(
			"the caret line stays in view: at the end the box shows the last line, back at the top the first",
			function()
				local value = Compose.cell(string.rep("a line of notes\n", 20))
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = value, multiline = true, visibleLines = 3 }
				end)
				local V = w.engine.types.Vector2
				local viewport = Nodes.as(find(w.node, "Input/Viewport"), "ScrollingFrame")
				local field = Nodes.as(find(viewport, "Measure/Flow/Field"), "TextBox")
				w.engine.environment.poke(viewport, "AbsoluteWindowSize", V.new(300, 60))
				w.engine.environment.poke(viewport, "AbsoluteCanvasSize", V.new(300, 420))
				w.engine.environment.poke(field, "TextBounds", V.new(280, 420))
				field.CursorPosition = #field.Text + 1
				expect(viewport.CanvasPosition.Y):toBe(360)
				field.CursorPosition = 1
				expect(viewport.CanvasPosition.Y):toBe(0)
				w.stop()
			end
		)

		case("a title that the engine left shorter than its text is measured again on the next frame", function()
			local listeners: { () -> () } = {}
			local frames = {
				Heartbeat = {
					Connect = function(_, callback: () -> ())
						table.insert(listeners, callback)
						return {
							Disconnect = function()
								local at = table.find(listeners, callback)
								if at then
									table.remove(listeners, at)
								end
							end,
						}
					end,
				},
			}
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = Compose.cell(""), label = "Handle" }
			end, { runService = Nodes.service(frames, "RunService") })
			local V = w.engine.types.Vector2
			local title = Nodes.as(find(w.node, "Label/Title"), "TextLabel")
			local before = title.Size
			local measured = 0
			title:GetPropertyChangedSignal("AutomaticSize"):Connect(function()
				if title.AutomaticSize == w.engine.types.Enum.AutomaticSize.Y then
					measured += 1
				end
			end)
			w.engine.environment.poke(title, "AbsoluteSize", V.new(200, 12))
			w.engine.environment.poke(title, "TextBounds", V.new(80, 14))
			expect(#listeners):toBe(1)
			listeners[1]()
			expect(measured):toBe(1)
			expect(title.Size == before):toBe(true)
			expect(#listeners):toBe(0)
			w.stop()
		end)

		case("an authored root size wins over the line count", function()
			local w = world(function(UI: FacetControls, engine)
				return UI.TextInput "Name" {
					value = Compose.cell(""),
					multiline = true,
					visibleLines = 3,
					Size = engine.types.UDim2.fromOffset(300, 200),
				}
			end)
			expect(w.node.Size.Y.Offset):toBe(200)
			w.stop()
		end)

		case("a line count is a multiline fact and a whole number of at least one", function()
			for _, bad in
				{
					{ visibleLines = 3 },
					{ multiline = true, visibleLines = 0 },
					{ multiline = true, visibleLines = 1.5 },
				}
			do
				local err = refused(function(UI: FacetControls)
					local spec: Facet.TextInputCellProps = { value = Compose.cell("") }
					Nodes.merge(spec, bad)
					return UI.TextInput(spec, "Name")
				end)
				expect(err ~= nil):toBe(true)
			end
		end)

		case("reveals a focused field when its sheet viewport shrinks above the keyboard", function()
			local worlds = require("./lib/content_world")
			for _, covered in { false, true } do
				local w = worlds.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.ScrollingFrame "SheetContent" {
						UI.TextInput "Filter" { value = Compose.cell("zzzz") },
					}
				end)
				local V2 = w.engine.types.Vector2
				local page, field = w.get("SheetContent", "ScrollingFrame"), w.get("Filter", "TextBox")
				local pageNode, fieldNode = FixtureRoblox.assertInstance(page), FixtureRoblox.assertInstance(field)
				local poke = w.engine.environment.poke
				poke(pageNode, "AbsolutePosition", V2.new(0, 181))
				poke(pageNode, "AbsoluteWindowSize", V2.new(320, if covered then 232 else 280))
				poke(pageNode, "AbsoluteCanvasSize", V2.new(320, 600))
				poke(fieldNode, "AbsolutePosition", V2.new(20, if covered then 395 else 350))
				poke(fieldNode, "AbsoluteSize", V2.new(180, 44))
				poke(w.input, "OnScreenKeyboardPosition", V2.new(0, if covered then 400 else 500))
				Nodes.fire(field.Focused)
				poke(w.input, "OnScreenKeyboardVisible", true)
				expect(page.CanvasPosition.Y):toBe(if covered then 47 else 0)
				if not covered then
					poke(pageNode, "AbsoluteWindowSize", V2.new(320, 232))
					poke(fieldNode, "AbsolutePosition", V2.new(20, 395))
					expect(page.CanvasPosition.Y):toBe(26)
					poke(fieldNode, "AbsolutePosition", V2.new(20, 369))
					expect(page.CanvasPosition.Y):toBe(26)
					poke(w.input, "OnScreenKeyboardPosition", V2.new(0, 400))
					expect(page.CanvasPosition.Y):toBe(47)
				end
				poke(fieldNode, "AbsolutePosition", V2.new(20, 348))
				expect(page.CanvasPosition.Y):toBe(47)
				w.stop()
			end
		end)

		case("a focused field scrolls its page up out from under the touch keyboard", function()
			local worlds = require("./lib/content_world")
			local w = worlds.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.ScrollingFrame {
					Name = "Page",
					UI.TextInput "Name" { value = Compose.cell("Ada") },
				}
			end)
			local V2 = w.engine.types.Vector2
			local page, field = w.get("Page", "ScrollingFrame"), w.get("Name", "TextBox")
			w.engine.environment.poke(FixtureRoblox.assertInstance(page), "AbsolutePosition", V2.new(0, 0))
			w.engine.environment.poke(FixtureRoblox.assertInstance(page), "AbsoluteWindowSize", V2.new(400, 800))
			w.engine.environment.poke(FixtureRoblox.assertInstance(page), "AbsoluteCanvasSize", V2.new(400, 1400))
			w.engine.environment.poke(FixtureRoblox.assertInstance(field), "AbsolutePosition", V2.new(0, 700))
			w.engine.environment.poke(FixtureRoblox.assertInstance(field), "AbsoluteSize", V2.new(400, 44))
			w.engine.environment.poke(w.input, "OnScreenKeyboardPosition", V2.new(0, 500))
			Nodes.fire(field.Focused)
			expect(page.CanvasPosition.Y):toBe(0)
			w.engine.environment.poke(w.input, "OnScreenKeyboardVisible", true)
			expect(page.CanvasPosition.Y >= 700 + 44 + 8 - 500):toBe(true)
			w.stop()
		end)
	end)
end
