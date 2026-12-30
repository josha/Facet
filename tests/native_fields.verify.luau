--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local Compose = require("../src/vendor/compose/src/core")
	type Use = Compose.Use
	local Roblox = require("../src/vendor/compose/src/roblox")
	local context = require("../src/ui/context")
	local Facet = require("../src")
	local themes = require("../src/ui/themes")
	local engineLib = require("./lib/native_engine")
	local world = require("./native_fields_fixtures").world
	local find = require("./native_fields_fixtures").find
	local deep = require("./native_fields_fixtures").deep
	local selectable = require("./native_fields_fixtures").selectable

	it("collects late fade content on the configured native frame", {
		id = "native_fields::fade lifetime::collects late content on the configured native frame",
		run = function()
			local engine = engineLib.new()
			local frameEngine = engineLib.new()
			local frames = frameEngine.heartbeat
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local late: Frame? = nil
			local stop, mounted = Nodes.mount(runtime, function()
				local ctx = context(Compose, runtime, {
					types = engine.types,
					services = { RunService = Nodes.service({ Heartbeat = frames }, "RunService") },
				})
				local panel = ctx.fade({ GroupTransparency = 0.5 }, true)
				runtime.mount(function()
					local child = ctx.Host.Frame { Name = "Late" }
					late = child
					return child
				end, panel)
				return panel
			end, engine.new("ScreenGui"), "Frame")
			local panel = Nodes.as(mounted, "Frame")
			local child = assert(late)
			expect(child.Parent == panel):toBe(true)
			frames:Fire(1 / 60)
			expect(child.Parent == panel:FindFirstChild("Fade")):toBe(true)
			stop()
			runtime:dispose()
			expect(frameEngine.census().connections):toBe(0)
			expect(engineLib.connections(engine.heartbeat)):toBe(0)
		end,
	})

	describe("native field chrome", function()
		local case = Cases.bdd(it, "native_fields::native field chrome::")
		case("a field with no chrome keys keeps its native TextBox root", function()
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = Compose.cell(""), placeholder = "Your name" }
			end)
			expect(w.node.ClassName):toBe("TextBox")
			expect(w.node.Name):toBe("Name")
			expect((w.node:HasTag("facet-field"))):toBe(true)
			expect((find(w.node, "Label"))):toBeNil()
			expect((find(w.node, "Message"))):toBeNil()
			expect((find(w.node, "Input"))):toBeNil()
			w.stop()
		end)

		case("minHeight sets the field's floor in the framed and the bare field", function()
			local floor = Compose.cell(48)
			local framed = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = Compose.cell(""), label = "Display name", minHeight = floor }
			end)
			local field = Nodes.as(find(assert(find(framed.node, "Input")), "Field"), "TextBox")
			expect(field.Size.Y.Offset):toBe(48)
			floor:set(64)
			expect(field.Size.Y.Offset):toBe(64)
			framed.stop()
			local bare = world(function(UI: FacetControls)
				return UI.TextInput "Bare" { value = Compose.cell(""), minHeight = 72 }
			end)
			expect(bare.node.Size.Y.Offset):toBe(72)
			bare.stop()
		end)

		case("the label sits above its field, and a tap or a finger on it puts the caret in the field", function()
			for _, route in { "pointer", "touch" } do
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = Compose.cell(""), label = "Display name" }
				end)
				local label, plate =
					Nodes.as(find(w.node, "Label"), "TextButton"), Nodes.as(find(w.node, "Input"), "Frame")
				local field = Nodes.as(find(plate, "Field"), "TextBox")
				expect(w.node.ClassName):toBe("Frame")
				expect(label.LayoutOrder < plate.LayoutOrder):toBe(true)
				expect((field:IsFocused())):toBe(false)
				Nodes.fire(label.Activated, {
					UserInputType = if route == "pointer"
						then w.E.UserInputType.MouseButton1
						else w.E.UserInputType.Touch,
				})
				expect(`{route}: {field:IsFocused()}`):toBe(`{route}: true`)
				expect(Nodes.as(find(label, "Title"), "TextLabel").AnchorPoint.Y):toBe(0)
				w.stop()
			end
		end)

		case("a disabled field's label follows it: no press or hover affordance, live both ways", function()
			local enabled = Compose.cell(false)
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" {
					value = Compose.cell(""),
					label = "Display name",
					enabled = enabled,
				}
			end)
			local label, field =
				Nodes.as(find(w.node, "Label"), "TextButton"), Nodes.as(find(w.node, "Input/Field"), "TextBox")
			expect(Nodes.as(w.node, "Frame").Interactable):toBe(false)
			expect(field.Interactable):toBe(false)
			expect(field.Selectable):toBe(false)
			expect(label.Interactable):toBe(false)
			expect(label.AutoButtonColor):toBe(false)
			Nodes.fire(label.Activated)
			expect((field:IsFocused())):toBe(false)
			enabled:set(true)
			expect(Nodes.as(w.node, "Frame").Interactable):toBe(true)
			expect(field.Interactable):toBe(true)
			expect(field.Selectable):toBe(true)
			expect(label.Interactable):toBe(true)
			Nodes.fire(label.Activated)
			expect((field:IsFocused())):toBe(true)
			w.stop()
		end)

		case("the label fits its text and adds no focus stop", function()
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" { value = Compose.cell(""), label = "Display name" }
			end)
			expect((table.concat(selectable(w.node), " "))):toBe("Field")
			local label = Nodes.as(find(w.node, "Label"), "TextButton")
			expect(label.Selectable):toBe(false)
			expect(label.Size.Y.Offset):toBe(0)
			expect(label.AutomaticSize):toBe(w.E.AutomaticSize.Y)
			expect(Nodes.as(find(label, "Title"), "TextLabel").AutomaticSize):toBe(w.E.AutomaticSize.Y)
			expect(label.Parent == Nodes.as(find(w.node, "Input"), "Frame").Parent):toBe(true)
			w.stop()
		end)

		case("the required mark is part of the label's words, bound or static; optional paints no word", function()
			local words = Compose.cell("Display name")
			local w = world(function(UI: FacetControls, _, runtime)
				return Facet.host(runtime).Frame {
					UI.TextInput "Static" {
						value = Compose.cell(""),
						label = "Display name",
						requiredMark = "required",
					},
					UI.TextInput "Bound" {
						value = Compose.cell(""),
						label = function(use: Use)
							return use(words)
						end,
						requiredMark = "required",
					},
					UI.TextInput "Optional" {
						value = Compose.cell(""),
						label = "Display name",
						requiredMark = "optional",
					},
				}
			end)
			expect(Nodes.as(find(w.node, "Static/Label/Title"), "TextLabel").Text):toBe("Display name *")
			expect((deep(find(w.node, "Static"), "RequiredMark"))):toBeNil()
			expect(Nodes.as(find(w.node, "Bound/Label/Title"), "TextLabel").Text):toBe("Display name *")
			words:set("Anzeigename")
			expect(Nodes.as(find(w.node, "Bound/Label/Title"), "TextLabel").Text):toBe("Anzeigename *")
			expect(Nodes.as(find(w.node, "Bound/Label/Title"), "TextLabel").TextWrapped):toBe(true)
			expect(Nodes.as(find(w.node, "Optional/Label/Title"), "TextLabel").Text):toBe("Display name")
			w.stop()
		end)
	end)

	describe("native field message line", function()
		local case = Cases.bdd(it, "native_fields::native field message line::")
		case("an error replaces the hint, in the danger role, beside a mark, and the field holds still", function()
			local failure = Compose.cell("")
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" {
					value = Compose.cell(""),
					hint = "Shown to other players",
					errorText = failure,
				}
			end)
			local line, mark =
				Nodes.as(find(w.node, "Message/Validation"), "TextLabel"),
				Nodes.as(find(w.node, "Message/MessageMark"), "ImageLabel")
			local plate = Nodes.as(find(w.node, "Input"), "Frame")
			expect(line.Text):toBe("Shown to other players")
			expect(mark.Visible):toBe(false)
			expect((line:HasTag("facet-validation"))):toBe(false)
			expect((line:HasTag("facet-type-caption"))):toBe(true)
			local before = plate.Size
			failure:set("That name is taken.")
			expect(line.Text):toBe("That name is taken.")
			expect(mark.Visible):toBe(true)
			expect((line:HasTag("facet-validation"))):toBe(true)
			expect((plate:HasTag("facet-invalid"))):toBe(true)
			expect(plate.Size == before):toBe(true)
			expect((find(plate, "ValidationPulse"))):toBeNil()
			failure:set("")
			expect(line.Text):toBe("Shown to other players")
			expect(mark.Visible):toBe(false)
			expect((plate:HasTag("facet-invalid"))):toBe(false)
			w.stop()
		end)

		case("the error mark is floored at the icon rung and painted the message's colour", function()
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Name" {
					value = Compose.cell(""),
					hint = "Shown to other players",
					errorText = "That name is taken.",
				}
			end)
			local mark = Nodes.as(find(w.node, "Message/MessageMark"), "ImageLabel")
			local line = Nodes.as(find(w.node, "Message/Validation"), "TextLabel")
			line.TextSize = 12
			expect(mark.Size.X.Offset):toBe(16)
			expect(mark.Size.Y.Offset):toBe(12)
			line.TextSize = 20
			expect(mark.Size.Y.Offset):toBe(20)
			expect((mark:HasTag("facet-icon-error"))):toBe(true)
			local e = engineLib.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(e)
			local rules: { [string]: { [string]: unknown } } = {}
			local stop, sheet = Nodes.mount(runtime, function()
				return themes(Compose).createStyleSheet(runtime, nil, { types = e.types })
			end, e.new("Folder"), "StyleSheet")
			for _, child in sheet:GetChildren() do
				local rule = Nodes.as(child, "StyleRule")
				rules[string.split(rule.Selector, ",")[1]] = rule:GetProperties()
			end
			expect(rules[".facet-icon-error"].ImageColor3 ~= nil):toBe(true)
			expect(rules[".facet-validation"].TextColor3 == rules[".facet-icon-error"].ImageColor3):toBe(true)
			expect(rules[".facet-validation"].TextColor3 ~= rules[".facet-text"].TextColor3):toBe(true)
			stop()
			w.stop()
		end)

		case("the caller's error outranks the numeric field's own rejection line", function()
			local failure = Compose.cell("")
			local w = world(function(UI: FacetControls)
				local numberProps: InputProps.TextInputNumberCellProps = {
					value = Compose.cell("3"),
					numericValue = Compose.cell(3),
					presentation = "number",
					min = 1,
					max = 9,
					errorText = failure,
				}
				return UI.TextInput "Laps"(numberProps)
			end)
			local field = Nodes.as(find(w.node, "Input/Field"), "TextBox")
			expect((find(w.node, "Message"))):toBeNil()
			field:CaptureFocus()
			field.Text = "1.2.3"
			field:ReleaseFocus(true)
			local line = Nodes.as(find(w.node, "Message/Validation"), "TextLabel")
			expect(line.Text):toBe("Enter a valid number.")
			failure:set("The server refused that number.")
			expect(line.Text):toBe("The server refused that number.")
			failure:set("")
			expect(line.Text):toBe("Enter a valid number.")
			w.stop()
		end)
	end)

	describe("native field accessories", function()
		local case = Cases.bdd(it, "native_fields::native field accessories::")
		local function accessories(pasted: { count: number }, value: Compose.Value<string>)
			return world(function(UI: FacetControls, _, runtime)
				return UI.TextInput "Name" {
					value = value,
					clearButtonMode = "always",
					leading = Facet.host(runtime).TextLabel {
						Name = "Mark",
						Text = "@",
					},
					trailing = UI.Button "Paste" {
						label = "Paste",
						onActivate = function()
							pasted.count += 1
						end,
					},
				}
			end)
		end

		case("a static leading mark is not a stop; the clear and the trailing action are, in that order", function()
			local w = accessories({ count = 0 }, Compose.cell("Ada"))
			local plate = Nodes.as(find(w.node, "Input"), "Frame")
			local order: { string } = {}
			for _, name in selectable(plate) do
				table.insert(order, name)
			end
			table.sort(order, function(a, b)
				local function at(name: string): number
					local node = find(plate, name) or find(plate, "Trailing/" .. name)
					return Nodes.as(node, "GuiObject").LayoutOrder
						+ (
							if Nodes.as(Nodes.as(node, "GuiBase2d").Parent, "GuiBase2d").Name == "Trailing"
								then Nodes.as(Nodes.as(node, "GuiBase2d").Parent, "GuiObject").LayoutOrder
								else 0
						)
				end
				return at(a) < at(b)
			end)
			expect((table.concat(order, " "))):toBe("Field Clear Paste")
			w.stop()
		end)

		case("the trailing action and the clear fire on activation without changing the other", function()
			local pasted = { count = 0 }
			local value = Compose.cell("Ada")
			local w = accessories(pasted, value)
			local paste = Nodes.as(find(w.node, "Input/Trailing/Paste"), "TextButton")
			Nodes.fire(paste.Activated)
			Nodes.fire(paste.Activated)
			expect(pasted.count):toBe(2)
			expect((value:peek())):toBe("Ada")
			Nodes.fire(Nodes.as(find(w.node, "Input/Clear"), "TextButton").Activated)
			expect((value:peek())):toBe("")
			expect(pasted.count):toBe(2)
			w.stop()
		end)

		case("a search field keeps native editing beside its icon and clear button", function()
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Find" { value = Compose.cell(""), presentation = "search" }
			end)
			local glyph = Nodes.as(w.node:FindFirstChild("SearchIcon", true), "ImageLabel")
			expect(glyph ~= nil):toBe(true)
			expect(glyph.Selectable):toBe(false)
			local field = Nodes.as(w.node:FindFirstChild("Field", true), "TextBox")
			local clear = Nodes.as(w.node:FindFirstChild("Clear", true), "TextButton")
			expect(field.ClassName):toBe("TextBox")
			expect(field.Parent):toBe(glyph.Parent)
			expect(clear.Parent):toBe(field.Parent)
			expect(glyph.LayoutOrder < field.LayoutOrder and field.LayoutOrder < clear.LayoutOrder):toBe(true)
			Nodes.fire(field.Focused)
			field.Text = "A long search whose caret can scroll without moving the icon"
			expect((glyph:IsDescendantOf(field))):toBe(false)
			Nodes.fire(clear.Activated)
			expect(field.Text):toBe("")
			w.stop()
		end)

		case("a search field keeps its leading mark beside a trailing action, and refuses a second one", function()
			local w = world(function(UI: FacetControls)
				return UI.TextInput "Find" {
					value = Compose.cell("rally"),
					presentation = "search",
					trailing = UI.Button "Filter" { label = "Filter", onActivate = function() end },
				}
			end)
			local plate = Nodes.as(find(w.node, "Input"), "Frame")
			local glyph, field =
				Nodes.as(find(plate, "SearchIcon"), "ImageLabel"), Nodes.as(find(plate, "Field"), "TextBox")
			expect(glyph ~= nil):toBe(true)
			expect(glyph.LayoutOrder < field.LayoutOrder):toBe(true)
			expect(glyph.Selectable):toBe(false)
			w.stop()
			local ok, err = pcall(function()
				local nested = world(function(UI: FacetControls, _, runtime)
					return UI.TextInput "Twice" {
						value = Compose.cell(""),
						presentation = "search",
						leading = Facet.host(runtime).TextLabel {
							Text = "@",
						},
					}
				end)
				nested.stop()
			end)
			expect(ok):toBe(false)
			err = tostring(err)
			expect(err ~= nil and string.find(err, "already leads", 1, true) ~= nil):toBe(true)
		end)
	end)

	require("./native_fields_vocabulary")(verifyHarness)
end
