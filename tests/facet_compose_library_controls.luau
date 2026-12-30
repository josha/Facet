--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Kit = require("./facet_compose_library_fixtures").Kit
	local Design = require("./facet_compose_library_fixtures").Design
	local engines = require("./lib/native_engine")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	type Engine = typeof(engines.new())
	local mount = require("./facet_compose_library_fixtures").mount
	local designEnvironment = require("./facet_compose_library_fixtures").designEnvironment
	local sample = require("./facet_compose_library_fixtures").sample
	local names = require("./facet_compose_library_fixtures").names
	local offline = require("./facet_compose_library_fixtures").offline
	local live = require("./facet_compose_library_fixtures").live
	local documentWith = require("./facet_compose_library_fixtures").documentWith
	local case = Cases.harness(verifyHarness, "facet_compose_library::")

	case("inserts every Facet control with its defaults into a valid design", function()
		local library = offline()
		local failures: { string } = {}
		for _, name in names() do
			local ok, problem = pcall(function()
				local value = Design.document.new("Probe", library, "VStack")
				Design.document.insert(value, library, "n1", name)
			end)
			if not ok then
				table.insert(failures, `{name}: {problem}`)
			end
		end
		Verify.expect(table.concat(failures, "\n")):toBe("")
	end)

	case("renders every Facet control through Compose Design", function()
		local built: { [string]: boolean } = {}
		local misnamed: { string } = {}
		local mounted = mount(function(ctx: Context)
			local library = live(ctx)
			return Design.render(documentWith(names(), library), library, {
				decorate = function(node: Facet.DesignNode, instance: unknown)
					if typeof(instance) == "Instance" then
						built[node.kind] = true
						local named = instance.Name
						if named ~= node.name and named ~= node.name .. "Host" then
							table.insert(misnamed, `{node.kind}: {named} ~= {node.name}`)
						end
					elseif instance ~= nil then
						built[node.kind] = true
					end
				end,
			})
		end)
		for _, name in names() do
			Verify.expect(`{name} {built[name] == true}`):toBe(`{name} true`)
		end
		Verify.expect(table.concat(misnamed, "\n")):toBe("")
		mounted.dispose()
	end)

	case("edits a Facet design in the Compose design editor", function()
		local DesignEditor = require("../src/vendor/compose/design-editor")
		local editor: DesignEditor.Editor? = nil
		local runtime: Facet.Runtime? = nil
		local mounted = mount(function(ctx: Context, engine: Engine)
			runtime = ctx.runtime
			local library = live(ctx)
			local environment = designEnvironment(ctx, engine)
			local host = ctx.UI.VStack "Editor" { width = "fill" }
			editor = DesignEditor.create(library, Design.document.new("Shop", library, "VStack"), host, {
				runtime = ctx.runtime,
				environment = environment,
				stageSize = { X = 480, Y = 320 },
				slots = {
					body = function(): unknown
						return ctx.UI.Text { text = "Prepared" }
					end,
				},
			})
			return host
		end)
		local opened = assert(editor)
		Verify.expect(opened.session.insert("Button")):toBe(true)
		Verify.expect(opened.session.change("label", { literal = "Buy" })):toBe(true)
		local value = opened.session.document:peek()
		local found = Design.document.find(value.root, opened.session.selected:peek())
		assert(found)
		Verify.expect(found.kind):toBe("Button")
		Verify.expect(found.props.label.literal):toBe("Buy")
		Verify.expect(string.find(Design.emit(value, opened.session.library), 'label = "Buy"', 1, true) ~= nil)
			:toBe(true)
		local library = opened.session.library
		for _, kind in { "Dialog", "Sheet", "DisclosureGroup" } do
			opened.session.replace(
				Design.document.setContract(Design.document.new("Prepared", library, kind), library, {
					inputs = { { id = "body", kind = "value", type = "slot", required = true } },
					outputs = {},
				})
			)
			opened.session.select("n1")
			Verify.expect(opened.session.change("content", { input = "body" })):toBe(true)
			assert(runtime):settle()
			Verify.expect(opened.session.problem:peek()):toBe(nil)
			Verify.expect(assert(opened.canvas.current().stage).nodes.n1 ~= nil):toBe(true)
			local code = Design.emit(opened.session.document:peek(), library)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			Verify.expect(opened.session.content("content", "Text")):toBe(true)
			Verify.expect(opened.session.undo()):toBe(true)
			Verify.expect(opened.session.document:peek().root.props.content.input):toBe("body")
		end
		opened.dispose()
		mounted.dispose()
	end)

	case("edits every field of every Facet control in the Compose design editor", function()
		local DesignEditor = require("../src/vendor/compose/design-editor")
		local editor: DesignEditor.Editor? = nil
		local runtime: Facet.Runtime? = nil
		local mounted = mount(function(ctx: Context, engine: Engine)
			local library = live(ctx)
			runtime = ctx.runtime
			local host = ctx.UI.VStack "Editor" { width = "fill" }
			editor = DesignEditor.create(library, Design.document.new("Every", library, "VStack"), host, {
				runtime = ctx.runtime,
				environment = designEnvironment(ctx, engine),
				stageSize = { X = 1280, Y = 720 },
			})
			return host
		end)
		local opened = assert(editor)
		local library = opened.session.library
		local failures: { string } = {}
		local edited = 0
		for _, name in names() do
			opened.session.replace(Design.document.new("Every", library, "VStack"))
			local anchor: string? = nil
			if name == "Callout" then
				opened.session.select("n1")
				Verify.expect(opened.session.insert("Button")):toBe(true)
				anchor = opened.session.selected:peek()
			end
			opened.session.select("n1")
			if not opened.session.insert(name) then
				table.insert(failures, `{name}: insert`)
				continue
			end
			local id = opened.session.selected:peek()
			local kind = library.kinds[name]
			local stage = assert(opened.canvas.current().stage)
			assert(runtime):settle()
			if stage.nodes[id] == nil then
				table.insert(failures, `{name}: {opened.session.problem:peek() or "not rendered"}`)
				continue
			end
			local keys: { string } = {}
			for key in kind.fields do
				table.insert(keys, key)
			end
			table.sort(keys)
			for _, key in keys do
				local defaults = kind.defaults
				local value = sample(kind.fields[key], if defaults then defaults[key] else nil)
				if value ~= nil and value.node ~= nil and anchor ~= nil then
					value.node = anchor
				end
				local field = kind.fields[key]
				local steps = 0
				local pending: { [string]: Facet.DesignValue } = {}
				local requires: { [string]: { Facet.DesignLiteral } } = field.requires or {}
				for other, allowed in requires do
					local needed: Facet.DesignValue? = if #allowed > 0
						then { literal = allowed[1] }
						else sample(kind.fields[other], if defaults then defaults[other] else nil)
					if needed == nil then
						value = nil
					else
						pending[other] = needed
					end
				end
				local progressed = value ~= nil
				while progressed and next(pending) ~= nil do
					progressed = false
					for other, needed in pending do
						opened.session.select(id)
						if opened.session.change(other, needed) then
							steps += 1
							pending[other] = nil
							progressed = true
						end
					end
				end
				if value ~= nil then
					opened.session.select(id)
					local ok, changed = pcall(opened.session.change, key, value)
					assert(runtime):settle()
					if not ok or not changed then
						table.insert(failures, `{name}.{key}: {if ok then opened.session.problem:peek() else changed}`)
					elseif stage.nodes[id] == nil then
						table.insert(failures, `{name}.{key}: {opened.session.problem:peek() or "not rendered"}`)
					else
						edited += 1
					end
					if ok and changed then
						steps += 1
					end
				end
				for _ = 1, steps do
					opened.session.undo()
				end
			end
		end
		Verify.expect(table.concat(failures, "\n")):toBe("")
		Verify.expect(edited):toBeGreaterThan(900)
		opened.dispose()
		mounted.dispose()
	end)

	case("tags Facet controls for theme rules from Compose Design", function()
		local tagged: Instance? = nil
		local mounted = mount(function(ctx: Context)
			local library = live(ctx)
			local value, id =
				Design.document.insert(Design.document.new("Tagged", library, "VStack"), library, "n1", "Button")
			value = Design.document.tag(value, library, id, { "amigos-stat" })
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, "Facet.tag(", 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			return Design.render(value, library, {
				decorate = function(node: Facet.DesignNode, instance: unknown)
					if node.id == id and typeof(instance) == "Instance" then
						tagged = instance
					end
				end,
			})
		end)
		Verify.expect(assert(tagged):HasTag("amigos-stat")):toBe(true)
		mounted.dispose()
	end)

	case("writes a game's design tokens as table paths", function()
		local library = Kit.library({
			UI = {},
			tokens = {
				path = "T.",
				require = 'local T = require(game:GetService("ReplicatedStorage").Shared.UI.DesignSystem)',
			},
		})
		local value, text =
			Design.document.insert(Design.document.new("Tokens", library, "VStack"), library, "n1", "Text")
		value = Design.document.change(value, library, "n1", "gap", { token = "space.md" })
		value = Design.document.change(value, library, text, "ZIndex", { token = "layer.overlay" })
		local code = Design.emit(value, library, { name = "Tokens" })
		for _, expected in
			{
				'local T = require(game:GetService("ReplicatedStorage").Shared.UI.DesignSystem)',
				"gap = T.space.md,",
				"ZIndex = T.layer.overlay,",
			}
		do
			Verify.expect(`{expected} {string.find(code, expected, 1, true) ~= nil}`):toBe(`{expected} true`)
		end
		Verify.expect(Design.emit(Design.parse(code, library), library, { name = "Tokens" })):toBe(code)
	end)

	case("round trips native datatype tokens and button toggles", function()
		local library = Kit.library({
			UI = {},
			host = function(): unknown
				return nil
			end,
			tokens = { path = "T.", require = 'local T = require "../DesignTokens"' },
		})
		for _, kind in { "Frame", "Button" } do
			local value = Design.document.new("Tokens", library, kind)
			for _, key in { "Size", "Position", "AnchorPoint" } do
				value = Design.document.change(value, library, "n1", key, { token = "example" })
				local code = Design.emit(value, library)
				Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
				local parts: Facet.DesignLiteral = if key == "AnchorPoint"
					then { 0, { token = "values.size.ratio" } }
					else { 1, 0, 0, { token = "values.size.minimumTouch" } }
				value = Design.document.change(value, library, "n1", key, { literal = parts })
			end
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, "T.values.size.minimumTouch", 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
		end
		local value = Design.document.change(
			Design.document.new("Choice", library, "Toggle"),
			library,
			"n1",
			"presentation",
			{ literal = "button" }
		)
		local code = Design.emit(value, library)
		Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
		value = Design.document.change(value, library, "n1", "presentation", { literal = "checkbox" })
		value = Design.document.change(value, library, "n1", "mixed", { literal = true })
		value = Design.document.change(value, library, "n1", "presentation", { literal = "button" })
		Verify.expect(value.root.props.mixed):toBe(nil)
		local session = mount(function(ctx: Context): unknown
			return Design.render(value, live(ctx))
		end)
		session.dispose()
	end)

	case("hoists typed action tables for each action control", function()
		local library = offline()
		local shapes: { [string]: string } = {
			Dialog = "{ Facet.DialogAction }",
			Notice = "{ Facet.OverlayAction }",
			Sheet = "{ Facet.OverlayAction }",
			Callout = "{ Facet.OverlayAction }",
			Alert = "{ Facet.AlertAction }",
			RowActions = "{ Facet.RowAction }",
		}
		for kind, shape in shapes do
			local value = Design.document.setContract(Design.document.new("Confirm", library, kind), library, {
				inputs = {},
				outputs = { { id = "onReady", args = {} } },
			})
			local key = if kind == "RowActions" then "leading" else "actions"
			local actions: Facet.DesignLiteral = {
				{ id = "ready", label = "I'm ready", onActivate = { ["$output"] = "onReady" } },
			}
			value = Design.document.change(value, library, "n1", key, { literal = actions })
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, `: {shape} =`, 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
		end
		local value = Design.document.change(Design.document.new("Panel", library, "Sheet"), library, "n1", "detents", {
			literal = { "medium", { id = "large", fraction = 1 }, { id = "short", height = 180 } },
		})
		local code = Design.emit(value, library)
		Verify.expect(string.find(code, ": { Facet.SheetDetent } =", 1, true) ~= nil):toBe(true)
		Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
	end)

	verifyHarness:case("round trips strict Table Sheet and TabView consumers without casts", function()
		local fs = require("@std/fs")
		local code = fs.readFileToString("tests/types/design_consumers.luau")
		local library = offline()
		library.prelude = { 'local Facet = require("../../src")' }
		local value = Design.parse(code, library)
		Verify.expect(Design.emit(value, library)):toBe(code)
		for _, shape in { "{ Facet.TableColumn<RowsItem, string> }", "{ Facet.SheetDetent }", "{ Facet.Tab }" } do
			Verify.expect(string.find(code, `: {shape} =`, 1, true) ~= nil):toBe(true)
		end
		Verify.expect(string.find(code, "::", 1, true)):toBeNil()
		local tabs = Design.document.find(value.root, "n6")
		assert(tabs)
		Verify.expect(tabs.kind):toBe("TabView")
		Verify.expect(#tabs.children):toBe(2)
		Verify.expect(tabs.props.selection.state):toBe("selection")
	end)

	case("represents fill and constrained Text with native editable children", function()
		for _, weighted in { false, true } do
			local session = mount(function(ctx: Context): unknown
				local library = Kit.library({
					UI = ctx.UI,
					types = ctx.types,
					host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
						return ctx.runtime.constructors[className](props, name)
					end,
				})
				local value, text =
					Design.document.insert(Design.document.new("Identity", library, "VStack"), library, "n1", "Text")
				local limit
				value, limit = Design.document.insert(value, library, text, "UISizeConstraint")
				value = Design.document.change(value, library, limit, "MaxSize", { literal = { 240, 80 } })
				local fill
				value, fill = Design.document.insert(value, library, "n1", "UIFlexItem")
				value = Design.document.change(
					value,
					library,
					fill,
					"FlexMode",
					{ literal = if weighted then "Custom" else "Fill" }
				)
				if weighted then
					for _, key in { "GrowRatio", "ShrinkRatio" } do
						value = Design.document.change(value, library, fill, key, { literal = 2 })
					end
				end
				local code = Design.emit(value, library)
				Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
				local root = Design.render(value, library)
				assert(typeof(root) == "Instance")
				local actual = assert(root:FindFirstChildWhichIsA("UIFlexItem"))
				local expected = ctx.UI.fill(if weighted then 2 else nil)
				local read = assert(ctx.runtime.host.observation).readProperty
				for _, key in { "FlexMode", "GrowRatio", "ShrinkRatio" } do
					Verify.expect(read(actual, key)):toBe(read(expected, key))
				end
				local constraint = assert(root:FindFirstChildWhichIsA("UISizeConstraint", true))
				Verify.expect(read(assert(constraint), "MaxSize")):toBe(ctx.types.Vector2.new(240, 80))
				return root
			end)
			session.dispose()
		end
	end)

	case("binds prepared content inputs on lazy controls", function()
		for _, kind in { "Dialog", "Sheet", "DisclosureGroup" } do
			local calls = 0
			local session = mount(function(ctx: Context): unknown
				local library = live(ctx)
				local value = Design.document.new("Prepared", library, kind)
				for _, child in value.root.children do
					value = Design.document.remove(value, library, child.id)
				end
				value = Design.document.setContract(value, library, {
					inputs = {
						{ id = "body", kind = "value", type = "slot", required = true },
					},
					outputs = {},
				})
				value = Design.document.change(value, library, "n1", "content", { input = "body" })
				local code = Design.emit(value, library)
				Verify.expect(string.find(code, "content = props.body", 1, true) ~= nil):toBe(true)
				Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
				return Design.render(value, library, {
					slots = {
						body = function(): unknown
							calls += 1
							return ctx.UI.Text "PreparedBody" { text = "Prepared" }
						end,
					},
				})
			end)
			Verify.expect(calls):toBe(1)
			session.dispose()
		end
	end)

	case("designs a Menu trigger and a Button glyph as content subtrees", function()
		local triggered: Instance? = nil
		local mounted = mount(function(ctx: Context)
			local library = live(ctx)
			local value, menu =
				Design.document.insert(Design.document.new("Commands", library, "VStack"), library, "n1", "Menu")
			local trigger
			value, trigger = Design.document.content(value, library, menu, "trigger", "Button")
			value = Design.document.change(value, library, trigger, "label", { literal = "More" })
			local code = Design.emit(value, library, { name = "Commands" })
			Verify.expect(string.find(code, "trigger = function()", 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library, { name = "Commands" })):toBe(code)
			return Design.render(value, library, {
				decorate = function(node: Facet.DesignNode, instance: unknown)
					if node.id == trigger and typeof(instance) == "Instance" then
						triggered = instance
					end
				end,
			})
		end)
		Verify.expect(assert(triggered):IsA("GuiButton")):toBe(true)
		mounted.dispose()
	end)
end
