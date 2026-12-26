--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local Shared = require("../src/ui/types")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	type Use = Compose.Use

	local Roblox = require("../src/vendor/compose/src/roblox")
	local context = require("../src/ui/context")
	local Facet = require("../src")
	local themes = require("../src/ui/themes")
	local engineLib = require("./lib/native_engine")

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
					services = { RunService = ({ Heartbeat = frames } :: unknown) :: RunService },
				})
				local panel = ctx.fade({ GroupTransparency = 0.5 }, true)
				runtime.mount(function()
					local child = ctx.Host.Frame { Name = "Late" }
					late = child
					return child
				end, panel)
				return panel
			end, engine.new("ScreenGui"), "Frame")
			local panel = (mounted :: unknown) :: Frame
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

	type WorldOptions = Shared.Config & { runService: RunService? }

	local function world(build: (FacetControls, engineLib.Engine, Compose.Runtime) -> Instance, options: WorldOptions?)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Roblox.createRuntime(engine)
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		local config: Shared.Config = if options then options else {}
		config.types = engine.types
		config.services =
			{ GuiService = gui, UserInputService = input, RunService = if options then options.runService else nil }
		config.guiService = gui
		local UI = Facet.controls(runtime, config)
		local screen = engine.new("ScreenGui")
		local stop, node = Nodes.mount(runtime, function()
			return build(UI, engine, runtime)
		end, screen, "GuiObject")
		return {
			node = node,
			stop = stop,
			engine = engine,
			runtime = runtime,
			gui = gui,
			input = input,
			screen = screen,
			E = engine.types.Enum,
		}
	end

	local function find(root: Instance, path: string): Instance?
		local at: Instance? = root
		for name in string.gmatch(path, "[^/]+") do
			if at == nil then
				return nil
			end
			local found: Instance? = nil
			for _, child in at:GetChildren() do
				if child.Name == name then
					found = child
					break
				end
			end
			at = found
		end
		return at
	end

	local deep = Nodes.find

	local function refused(build: (FacetControls) -> Instance): string?
		local ok, err = pcall(function()
			local w = world(function(UI: FacetControls)
				return build(UI)
			end)
			w.stop()
		end)
		return if ok then nil else tostring(err)
	end

	local function selectable(root: GuiObject): { string }
		local out: { string } = {}
		local function visit(node: Instance)
			if node:IsA("GuiObject") and node.Selectable == true and node.Visible ~= false then
				table.insert(out, node.Name)
			end
			for _, child in node:GetChildren() do
				visit(child)
			end
		end
		visit(root)
		return out
	end

	describe("native field chrome", function()
		it("a field with no chrome keys keeps its native TextBox root", {
			id = "native_fields::native field chrome::a field with no chrome keys keeps its native TextBox root",
			run = function()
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
			end,
		})

		it("minHeight sets the field's floor in the framed and the bare field", {
			id = "native_fields::native field chrome::minHeight sets the field's floor in the framed and the bare field",
			run = function()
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
			end,
		})

		it("the label sits above its field, and a tap or a finger on it puts the caret in the field", {
			id = "native_fields::native field chrome::the label sits above its field, and a tap or a finger on it puts the caret in the field",
			run = function()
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
			end,
		})

		it("a disabled field's label follows it: no press or hover affordance, live both ways", {
			id = "native_fields::native field chrome::a disabled field's label follows it: no press or hover affordance, live both ways",
			run = function()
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
			end,
		})

		it("the label fits its text and adds no focus stop", {
			id = "native_fields::native field chrome::the label fits its text and adds no focus stop",
			run = function()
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
			end,
		})

		it("the required mark is part of the label's words, bound or static; optional paints no word", {
			id = "native_fields::native field chrome::the required mark is part of the label's words, bound or static; optional paints no word",
			run = function()
				local words = Compose.cell("Display name")
				local w = world(function(UI: FacetControls, _, runtime)
					return Facet.host(runtime).Frame {
						UI.TextInput "Static" {
							value = Compose.cell(""),
							label = "Display name",
							requiredMark = "required" :: "required",
						},
						UI.TextInput "Bound" {
							value = Compose.cell(""),
							label = function(use: Use)
								return use(words)
							end,
							requiredMark = "required" :: "required",
						},
						UI.TextInput "Optional" {
							value = Compose.cell(""),
							label = "Display name",
							requiredMark = "optional" :: "optional",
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
			end,
		})
	end)

	describe("native field message line", function()
		it("an error replaces the hint, in the danger role, beside a mark, and the field holds still", {
			id = "native_fields::native field message line::an error replaces the hint, in the danger role, beside a mark, and the field holds still",
			run = function()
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
			end,
		})

		it("the error mark is floored at the icon rung and painted the message's colour", {
			id = "native_fields::native field message line::the error mark is floored at the icon rung and painted the message's colour",
			run = function()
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
			end,
		})

		it("the caller's error outranks the numeric field's own rejection line", {
			id = "native_fields::native field message line::the caller's error outranks the numeric field's own rejection line",
			run = function()
				local failure = Compose.cell("")
				local w = world(function(UI: FacetControls)
					local numberProps: InputProps.TextInputNumberCellProps = {
						value = Compose.cell("3"),
						numericValue = Compose.cell(3),
						presentation = "number" :: "number",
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
			end,
		})
	end)

	describe("native field accessories", function()
		local function accessories(pasted: { count: number }, value: Compose.Value<string>)
			return world(function(UI: FacetControls, _, runtime)
				return UI.TextInput "Name" {
					value = value,
					clearButtonMode = "always" :: "always",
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

		it("a static leading mark is not a stop; the clear and the trailing action are, in that order", {
			id = "native_fields::native field accessories::a static leading mark is not a stop; the clear and the trailing action are, in that order",
			run = function()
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
			end,
		})

		it("the trailing action and the clear fire on activation without changing the other", {
			id = "native_fields::native field accessories::the trailing action and the clear fire on activation without changing the other",
			run = function()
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
			end,
		})

		it("a search field keeps native editing beside its icon and clear button", {
			id = "native_fields::native field accessories::a search field keeps native editing beside its icon and clear button",
			run = function()
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Find" { value = Compose.cell(""), presentation = "search" :: "search" }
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
			end,
		})

		it("a search field keeps its leading mark beside a trailing action, and refuses a second one", {
			id = "native_fields::native field accessories::a search field keeps its leading mark beside a trailing action, and refuses a second one",
			run = function()
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Find" {
						value = Compose.cell("rally"),
						presentation = "search" :: "search",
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
							presentation = "search" :: "search",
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
			end,
		})
	end)

	describe("native field vocabulary", function()
		it("appearance paints the plate a published surface; a bound word repaints in place", {
			id = "native_fields::native field vocabulary::appearance paints the plate a published surface; a bound word repaints in place",
			run = function()
				for word, tag in
					{ standard = "facet-field", contrast = "facet-control", utility = "facet-appearance-utility" } :: { [string]: string }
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
			end,
		})

		it("corners ride a native UICorner, and square is a radius of zero", {
			id = "native_fields::native field vocabulary::corners ride a native UICorner, and square is a radius of zero",
			run = function()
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
			end,
		})

		it("a named rung shrinks the plate, reserves a whole target, and the label still focuses", {
			id = "native_fields::native field vocabulary::a named rung shrinks the plate, reserves a whole target, and the label still focuses",
			run = function()
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" {
						value = Compose.cell(""),
						controlSize = "compact" :: "compact",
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
			end,
		})

		it("an unknown chrome word is a build error that names the key", {
			id = "native_fields::native field vocabulary::an unknown chrome word is a build error that names the key",
			run = function()
				for key, bad in
					{
						appearance = "emphasis",
						corners = "rounded" :: "rounded",
						requiredMark = "maybe" :: "maybe",
						hint = 4,
						controlSize = "tiny" :: "tiny",
					} :: {
						[string]: unknown,
					}
				do
					local err = refused(function(UI: FacetControls)
						local spec: Facet.TextInputCellProps = { value = Compose.cell("") }
						Nodes.merge(spec, { [key] = bad })
						return UI.TextInput(spec, "Name")
					end)
					expect(`{key}: {err ~= nil}`):toBe(`{key}: true`)
					expect(`{key}: {string.find(tostring(err), key, 1, true) ~= nil}`):toBe(`{key}: true`)
				end
			end,
		})

		it("closing the screen leaves no field node or connection behind", {
			id = "native_fields::native field vocabulary::closing the screen leaves no field node or connection behind",
			run = function()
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
						controlSize = "compact" :: "compact",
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
			end,
		})
	end)

	describe("native TextInput readOnly, selectOnFocus and visibleLines", function()
		it("a read-only field keeps its stop and contrast, refuses every edit and commits nothing", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::a read-only field keeps its stop and contrast, refuses every edit and commits nothing",
			run = function()
				local value, commits = Compose.cell("Ada"), 0
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" {
						value = value,
						readOnly = true,
						clearButtonMode = "always" :: "always",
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
			end,
		})

		it("a function readOnly flips live on the same editor, keeping the draft and the edit", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::a function readOnly flips live on the same editor, keeping the draft and the edit",
			run = function()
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
			end,
		})

		it("enabled and readOnly compose onto TextEditable in either order and recover", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::enabled and readOnly compose onto TextEditable in either order and recover",
			run = function()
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
			end,
		})

		it("readOnly refuses anything but a boolean", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::readOnly refuses anything but a boolean",
			run = function()
				expect(refused(function(UI: FacetControls)
					local readOnly = "yes"
					local props: InputProps.TextInputCellProps =
						{ value = Compose.cell(""), readOnly = readOnly :: never }
					return UI.TextInput "Name"(props)
				end) ~= nil):toBe(true)
			end,
		})

		it("the selectOnFocus policy lands on the same editor, live, and an illegal live word keeps the last", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::the selectOnFocus policy lands on the same editor, live, and an illegal live word keeps the last",
			run = function()
				local policy = Compose.cell("all" :: "all" | "end" | "none")
				local w = world(function(UI: FacetControls)
					return UI.TextInput "Name" { value = Compose.cell("12.5 km"), selectOnFocus = policy }
				end)
				local field = Nodes.as(w.node, "TextBox")
				expect((field:GetAttribute("selectOnFocus"))):toBe("all")
				policy:set("end")
				expect((field:GetAttribute("selectOnFocus"))):toBe("end")
				expect(w.node == field):toBe(true)
				local ok, err = pcall(function()
					policy:set("everything" :: never)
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
			end,
		})

		it("an unknown initial selectOnFocus word fails before mount", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::an unknown initial selectOnFocus word fails before mount",
			run = function()
				local words: { number | string } = { "everything", 1 }
				for _, word in words do
					local err = refused(function(UI: FacetControls)
						local props: InputProps.TextInputCellProps =
							{ value = Compose.cell(""), selectOnFocus = word :: never }
						return UI.TextInput "Name"(props)
					end)
					expect(`{tostring(word)} {err ~= nil}`):toBe(`{tostring(word)} true`)
				end
			end,
		})

		it("the box is the count of lines it was told; one line is shorter and still multiline", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::the box is the count of lines it was told; one line is shorter and still multiline",
			run = function()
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
			end,
		})

		it("past the count the box holds still while the editor grows inside it, on the same editor", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::past the count the box holds still while the editor grows inside it, on the same editor",
			run = function()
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
			end,
		})

		it("the caret line stays in view: at the end the box shows the last line, back at the top the first", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::the caret line stays in view: at the end the box shows the last line, back at the top the first",
			run = function()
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
			end,
		})

		it("a title that the engine left shorter than its text is measured again on the next frame", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::a title that the engine left shorter than its text is measured again on the next frame",
			run = function()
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
			end,
		})

		it("an authored root size wins over the line count", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::an authored root size wins over the line count",
			run = function()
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
			end,
		})

		it("a line count is a multiline fact and a whole number of at least one", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::a line count is a multiline fact and a whole number of at least one",
			run = function()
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
			end,
		})

		it("reveals a focused field when its sheet viewport shrinks above the keyboard", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::reveals a focused field when its sheet viewport shrinks above the keyboard",
			run = function()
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
			end,
		})

		it("a focused field scrolls its page up out from under the touch keyboard", {
			id = "native_fields::native TextInput readOnly, selectOnFocus and visibleLines::a focused field scrolls its page up out from under the touch keyboard",
			run = function()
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
			end,
		})
	end)
end
