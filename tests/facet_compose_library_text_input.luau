--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Kit = require("./facet_compose_library_fixtures").Kit
	local Design = require("./facet_compose_library_fixtures").Design
	local engines = require("./lib/native_engine")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	type Engine = typeof(engines.new())
	local mount = require("./facet_compose_library_fixtures").mount
	local live = require("./facet_compose_library_fixtures").live
	local case = Cases.harness(verifyHarness, "facet_compose_library::")

	case("forwards TextInput commits through a Design event", function(test: Verify.Context)
		local exercise: (() -> ())? = nil
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local library = live(ctx)
			Verify.expect(library.kinds.TextInput.fields.onCommit.type):toBe("event")
			local value = Design.document.setContract(Design.document.new("Search", library, "TextInput"), library, {
				inputs = {},
				outputs = { { id = "onSubmit", args = { "string", "string" } } },
			})
			value = Design.document.change(value, library, "n1", "onCommit", { output = "onSubmit" })
			local source = Design.emit(value, library)
			Verify.expect(source):toContain("onCommit = function(")
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			Verify.expect(parsed.root.props.onCommit.output):toBe("onSubmit")
			local commits: { { Facet.DesignLiteral } } = {}
			local built = Design.render(parsed, library, {
				outputs = {
					onSubmit = function(args: { Facet.DesignLiteral })
						table.insert(commits, args)
					end,
				},
			})
			assert(typeof(built) == "Instance")
			local input = if built:IsA("TextBox") then built else built:FindFirstChildWhichIsA("TextBox", true)
			assert(input ~= nil)
			exercise = function()
				engine.environment.fire(VerifyRoblox.assertInstance(input), "Focused")
				input.Text = "Lamp"
				ctx.runtime:settle()
				engine.environment.fire(VerifyRoblox.assertInstance(input), "FocusLost", true, nil)
				ctx.runtime:settle()
				Verify.expect(#commits):toBe(1)
				Verify.expect(commits[1]):toEqual({ "Lamp", "submit" })
			end
			return built
		end).dispose)
		assert(exercise)()
	end)

	case("parses a searchable Picker with a query cell input", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			Verify.expect(library.kinds.Picker.fields.query.type):toBe("string")
			local value = Design.document.setContract(Design.document.new("Browser", library, "Picker"), library, {
				inputs = {
					{ id = "selected", kind = "cell", type = "string", required = true },
					{
						id = "options",
						kind = "readable",
						type = "list",
						required = true,
						fields = { { id = "label", type = "string" }, { id = "value", type = "string" } },
					},
					{ id = "query", kind = "cell", type = "string" },
				},
				outputs = {},
			})
			value = Design.document.change(value, library, "n1", "style", { literal = "menu" })
			value = Design.document.change(value, library, "n1", "selected", { input = "selected" })
			value = Design.document.change(value, library, "n1", "options", { input = "options" })
			value = Design.document.change(value, library, "n1", "query", { input = "query" })
			local source = Design.emit(value, library)
			Verify.expect(source):toContain("query = props.query")
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			Verify.expect(parsed.root.props.query.input):toBe("query")
			local query = Facet.Compose.cell("sec")
			local options: Facet.DesignLiteral = {
				{ label = "First", value = "first" },
				{ label = "Second", value = "second" },
			}
			local built = Design.render(parsed, library, {
				bindings = {
					selected = { readable = Facet.Compose.cell("first") },
					options = { readable = Facet.Compose.cell(options) },
					query = { readable = query },
				},
			})
			assert(typeof(built) == "Instance")
			query:set("fir")
			local literal = Design.document.change(parsed, library, "n1", "query", { literal = "sec" })
			local again = Design.render(literal, library, {
				bindings = {
					selected = { readable = Facet.Compose.cell("first") },
					options = { readable = Facet.Compose.cell(options) },
				},
			})
			assert(typeof(again) == "Instance")
			again:Destroy()
			return built
		end).dispose)
	end)

	case("accepts theme-registered icon names and icon tokens", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local plain = live(ctx)
			local rejected = Design.document.new("Spark", plain, "Button")
			local refused, failure = pcall(function()
				return Design.document.change(rejected, plain, "n1", "icon", { literal = "studio.sparkle" })
			end)
			Verify.expect(refused):toBe(false)
			Verify.expect(tostring(failure)):toContain("icon must be one of its options")
			local definition: Facet.ThemeDefinition = {
				identity = { id = "registered-icons" },
				icons = { ["studio.sparkle"] = "rbxassetid://1" },
			}
			local theme = assert((Nodes.invoke(Facet.themes.define, definition)))
			local library = Kit.library({ UI = ctx.UI, types = ctx.types, theme = theme })
			local icon = library.kinds.Button.fields.icon
			Verify.expect(table.find(assert(icon.options), "studio.sparkle") ~= nil):toBe(true)
			Verify.expect(table.find(assert(icon.options), "check") ~= nil):toBe(true)
			local value = Design.document.new("Spark", library, "Button")
			value = Design.document.change(value, library, "n1", "icon", { literal = "studio.sparkle" })
			local source = Design.emit(value, library)
			Verify.expect(source):toContain('icon = "studio.sparkle"')
			Verify.expect(Design.emit(Design.parse(source, library), library)):toBe(source)
			local tokened = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				theme = theme,
				tokens = { path = "T.", require = "local T = require(game.ReplicatedStorage.Tokens)" },
			})
			Verify.expect(tokened.kinds.Button.fields.icon.tokens):toBe(true)
			local tokenDocument = Design.document.change(
				Design.document.new("Spark", tokened, "Button"),
				tokened,
				"n1",
				"icon",
				{ token = "icons.sparkle" }
			)
			local tokenSource = Design.emit(tokenDocument, tokened)
			Verify.expect(tokenSource):toContain("icon = T.icons.sparkle")
			Verify.expect(Design.emit(Design.parse(tokenSource, tokened), tokened)):toBe(tokenSource)
			return ctx.UI.VStack "Empty" {}
		end).dispose)
	end)

	case("binds an accessible label on a stack and keeps its other attributes", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			for _, kind in { "VStack", "HStack", "ZStack" } do
				Verify.expect(library.kinds[kind].fields.accessibleLabel.type):toBe("string")
			end
			local value = Design.document.setContract(Design.document.new("Entry", library, "VStack"), library, {
				inputs = { { id = "spoken", kind = "readable", type = "string", preview = "Quest" } },
				outputs = {},
			})
			local row
			value, row = Design.document.insert(value, library, "n1", "HStack")
			value = Design.document.rename(value, library, row, "Row")
			value = Design.document.change(value, library, row, "accessibleLabel", { input = "spoken" })
			local source = Design.emit(value, library, { name = value.name })
			Verify.expect(source):toContain("accessibleLabel = props.spoken")
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library, { name = parsed.name })):toBe(source)
			local spoken = Facet.Compose.cell<<Facet.DesignLiteral?>>("Find the lamp")
			local built = Design.render(parsed, library, { bindings = { spoken = { readable = spoken } } })
			assert(typeof(built) == "Instance")
			local node = assert(built:FindFirstChild("Row"))
			Verify.expect(node:GetAttribute("AccessibleLabel")):toBe("Find the lamp")
			spoken:set("Light the lamp")
			Verify.expect(node:GetAttribute("AccessibleLabel")):toBe("Light the lamp")
			local plain = ctx.UI.ZStack "Plain" {
				accessibleLabel = "Map",
				Attributes = { FacetKeep = true },
			}
			Verify.expect(plain:GetAttribute("AccessibleLabel")):toBe("Map")
			Verify.expect(plain:GetAttribute("FacetKeep")):toBe(true)
			plain:Destroy()
			return built
		end).dispose)
	end)

	case("types a row function whose variants build different Facet kinds", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local fields: { Facet.DesignItemField } = {
				{ id = "id", type = "string" },
				{ id = "kind", type = "string", options = { "note", "action" } },
				{ id = "text", type = "string" },
			}
			local value = Design.document.setContract(Design.document.new("Feed", library, "VStack"), library, {
				inputs = { { id = "rows", kind = "readable", type = "list", fields = fields, required = true } },
				outputs = {},
			})
			local list, row
			value, list = Design.document.insert(value, library, "n1", "VirtualList")
			value = Design.document.rename(value, library, list, "Entries")
			value = Design.document.bind(value, library, list, { from = "rows", key = "id" })
			value, row = Design.document.insert(value, library, list, "VStack")
			value = Design.document.bind(value, library, list, { from = "rows", key = "id", row = row })
			value = Design.document.setRowVariant(value, library, row, {
				item = "kind",
				cases = {
					{ value = "action", kind = "Button", props = { label = { item = "text" } }, children = {} },
				},
			})
			for _, rowFunctions in { true, false } do
				local options: Facet.DesignEmitOptions = { rowFunctions = rowFunctions }
				local source = Design.emit(value, library, options)
				Verify.expect(string.find(source, "%b()%: GuiObject\n") ~= nil):toBe(true)
				Verify.expect(Design.emit(Design.parse(source, library), library, options)):toBe(source)
			end
			local built = Design.render(value, library, {
				inputs = {
					rows = {
						{ id = "a", kind = "note", text = "Note" },
						{ id = "b", kind = "action", text = "Act" },
					},
				},
			})
			assert(typeof(built) == "Instance")
			return built
		end).dispose)
	end)

	case("keeps a Sheet header template when root variants share their content", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local value = Design.document.setContract(Design.document.new("Shared", library, "VStack"), library, {
				inputs = {
					{
						id = "presentation",
						kind = "value",
						type = "string",
						options = { "inline", "sheet" },
						required = true,
					},
				},
				outputs = {},
			})
			local content, body
			value, content = Design.document.insert(value, library, "n1", "VStack")
			value = Design.document.rename(value, library, content, "Content")
			value, body = Design.document.insert(value, library, content, "Text")
			value = Design.document.change(value, library, body, "text", { literal = "Body" })
			local inline = value.root.props
			value.root.props = {}
			value.root.kind = "Sheet"
			local heading
			value, heading = Design.document.content(value, library, "n1", "header", "Text")
			value = Design.document.rename(value, library, heading, "Heading")
			value = Design.document.change(value, library, heading, "text", { literal = "Title" })
			local props = value.root.props
			value.root.props = inline
			value.root.kind = "VStack"
			value = Design.document.setRootVariant(value, library, {
				input = "presentation",
				value = "sheet",
				kind = "Sheet",
				props = props,
			})
			local source = Design.emit(value, library)
			Verify.expect(source):toContain('header = UI.Text "Heading"')
			Verify.expect(source):toContain("rootContent()")
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			local built = Design.render(parsed, library, { inputs = { presentation = "inline" } })
			assert(typeof(built) == "Instance")
			Verify.expect(built:FindFirstChild("Content") ~= nil):toBe(true)
			local sheet = Design.render(parsed, library, { inputs = { presentation = "sheet" } })
			assert(typeof(sheet) == "Instance")
			sheet:Destroy()
			return built
		end).dispose)
	end)

	case("round trips Toggle requests from readable inputs to one named host action", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local library = live(ctx)
			Verify.expect(Kit.controls.Toggle.fields.onChange.type):toBe("event")
			Verify.expect(library.kinds.Toggle.fields.onChange.type):toBe("event")
			local value = Design.document.setContract(Design.document.new("Setting", library, "Toggle"), library, {
				inputs = { { id = "checked", kind = "readable", type = "boolean", required = true } },
				outputs = { { id = "onChecked", args = { "boolean" } } },
			})
			value = Design.document.change(value, library, "n1", "presentation", { literal = "button" })
			value = Design.document.change(value, library, "n1", "value", { input = "checked" })
			value = Design.document.change(value, library, "n1", "onChange", { output = "onChecked" })
			local source = Design.emit(value, library)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			Verify.expect(parsed.root.props.value.input):toBe("checked")
			Verify.expect(parsed.root.props.onChange.output):toBe("onChecked")
			local checked = Facet.Compose.cell(false)
			local readable = Facet.Compose.formula(function(use: Facet.Use): boolean
				return use(checked)
			end)
			local calls = 0
			local built = Design.render(parsed, library, {
				bindings = { checked = { readable = readable } },
				outputs = {
					onChecked = function(args: { Facet.DesignLiteral })
						calls += 1
						Verify.expect(args):toEqual({ true })
						local nextValue = args[1]
						assert(type(nextValue) == "boolean")
						checked:set(nextValue)
					end,
				},
			})
			assert(typeof(built) == "Instance" and built:IsA("TextButton"))
			Verify.expect(built:HasTag("facet-selected")):toBe(false)
			engine.environment.fire(VerifyRoblox.assertInstance(built), "Activated")
			Verify.expect(calls):toBe(1)
			Verify.expect(checked:peek()):toBe(true)
			Verify.expect(built:HasTag("facet-selected")):toBe(true)
			checked:set(false)
			Verify.expect(built:HasTag("facet-selected")):toBe(false)
			Verify.expect(calls):toBe(1)
			return built
		end).dispose)
	end)

	case(
		"round trips generic Picker changes with readable options and one named host action",
		function(test: Verify.Context)
			test:defer(mount(function(ctx: Context, engine: Engine): unknown
				local library = live(ctx)
				Verify.expect(Kit.controls.Picker.fields.onChange.type):toBe("event")
				Verify.expect(library.kinds.Picker.fields.onChange.type):toBe("event")
				local value = Design.document.setContract(Design.document.new("Setting", library, "Picker"), library, {
					inputs = {
						{ id = "selected", kind = "cell", type = "string", required = true },
						{
							id = "options",
							kind = "readable",
							type = "list",
							required = true,
							fields = { { id = "label", type = "string" }, { id = "value", type = "string" } },
						},
					},
					outputs = { { id = "onSelected", args = { "string" } } },
				})
				value = Design.document.change(value, library, "n1", "selected", { input = "selected" })
				value = Design.document.change(value, library, "n1", "options", { input = "options" })
				value = Design.document.change(value, library, "n1", "onChange", { output = "onSelected" })
				local source = Design.emit(value, library)
				local parsed = Design.parse(source, library)
				Verify.expect(Design.emit(parsed, library)):toBe(source)
				Verify.expect(parsed.root.props.options.input):toBe("options")
				Verify.expect(parsed.root.props.onChange.output):toBe("onSelected")
				local selected = Facet.Compose.cell("first")
				local options: Facet.DesignLiteral = {
					{ label = "First", value = "first" },
					{ label = "Second", value = "second" },
				}
				local sourceOptions = Facet.Compose.cell(options)
				local readableOptions = Facet.Compose.formula(function(use: Facet.Use): Facet.DesignLiteral
					return use(sourceOptions)
				end)
				local calls = 0
				local built = Design.render(parsed, library, {
					bindings = { selected = { readable = selected }, options = { readable = readableOptions } },
					outputs = {
						onSelected = function(args: { Facet.DesignLiteral })
							calls += 1
							Verify.expect(args):toEqual({ "second" })
							Verify.expect(selected:peek()):toBe("second")
						end,
					},
				})
				assert(typeof(built) == "Instance")
				local second = assert(built:FindFirstChild("second", true))
				assert(second:IsA("TextButton"))
				Verify.expect(second:HasTag("facet-selected")):toBe(false)
				engine.environment.fire(VerifyRoblox.assertInstance(second), "Activated")
				Verify.expect(calls):toBe(1)
				Verify.expect(selected:peek()):toBe("second")
				Verify.expect(second:HasTag("facet-selected")):toBe(true)
				engine.environment.fire(VerifyRoblox.assertInstance(second), "Activated")
				Verify.expect(calls):toBe(1)
				selected:set("first")
				Verify.expect(second:HasTag("facet-selected")):toBe(false)
				Verify.expect(calls):toBe(1)
				sourceOptions:set({ { label = "First", value = "first" }, { label = "Updated", value = "second" } })
				local label = assert(second:FindFirstChild("Title", true))
				assert(label:IsA("TextLabel"))
				Verify.expect(label.Text):toBe("Updated")
				Verify.expect(calls):toBe(1)
				return built
			end).dispose)
		end
	)

	case("imports edits exports and renders readable group transparency", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			Verify.expect(library.kinds.Group.children):toBe("list")
			Verify.expect(library.kinds.Group.fields.groupTransparency.type):toBe("number")
			local value = Design.document.setContract(Design.document.new("Strip", library, "Group"), library, {
				inputs = { { id = "dim", kind = "readable", type = "number", required = true } },
				outputs = {},
			})
			for _, kind in { "Image", "Text", "Button" } do
				value = Design.document.insert(value, library, "n1", kind)
			end
			value = Design.document.change(value, library, "n1", "groupTransparency", { input = "dim" })
			local source = Design.emit(value, library)
			value = Design.parse(source, library)
			Verify.expect(Design.emit(value, library)):toBe(source)
			value = Design.document.change(value, library, "n1", "groupTransparency", { literal = 0.7 })
			local edited = Design.emit(value, library)
			Verify.expect(Design.emit(Design.parse(edited, library), library)):toBe(edited)
			Verify.expect(edited == source):toBe(false)
			value = Design.document.change(value, library, "n1", "groupTransparency", { input = "dim" })
			Verify.expect(Design.emit(value, library)):toBe(source)
			local dim = Facet.Compose.cell(0.4)
			local built = Design.render(value, library, { bindings = { dim = { readable = dim } } })
			assert(typeof(built) == "Instance" and built:IsA("CanvasGroup"))
			Verify.expect(built.GroupTransparency):toBe(0.4)
			Verify.expect(built:FindFirstChild("Image") ~= nil):toBe(true)
			Verify.expect(built:FindFirstChild("Text") ~= nil):toBe(true)
			Verify.expect(built:FindFirstChild("Button") ~= nil):toBe(true)
			dim:set(0.8)
			Verify.expect(built.GroupTransparency):toBe(0.8)
			return built
		end).dispose)
	end)

	case("keeps Pagination native children through source and rendering", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local Host = ctx.runtime.constructors
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
					return Host[className](props, name)
				end,
			})
			Verify.expect(library.kinds.Pagination.children):toBe("list")
			Verify.expect(Kit.seeds("Pagination")):toHaveLength(0)
			local value, fill =
				Design.document.insert(Design.document.new("Pages", library, "Pagination"), library, "n1", "UIFlexItem")
			value = Design.document.change(value, library, fill, "FlexMode", { literal = "Fill" })
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, 'Host.UIFlexItem "UIFlexItem"', 1, true) ~= nil):toBe(true)
			local parsed = Design.parse(code, library)
			Verify.expect(Design.emit(parsed, library)):toBe(code)
			local built = Design.render(parsed, library)
			assert(typeof(built) == "Instance" and built:IsA("Frame"))
			local actual = assert(built:FindFirstChildWhichIsA("UIFlexItem"))
			Verify.expect(actual.FlexMode):toBe(ctx.types.Enum.UIFlexMode.Fill)
			return built
		end).dispose)
	end)
end
