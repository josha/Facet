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
	local overlay = require("./lib/overlay_world")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	type Engine = typeof(engines.new())
	local mount = require("./facet_compose_library_fixtures").mount
	local live = require("./facet_compose_library_fixtures").live
	local case = Cases.harness(verifyHarness, "facet_compose_library::")

	verifyHarness:case("round trips and renders capped natural layout dimensions", function(test)
		for _, kind in { "ScrollView", "VStack", "HStack", "ZStack", "AdaptiveStack" } do
			test:defer(mount(function(ctx)
				local library = live(ctx)
				local document = Design.document.new("CappedPanel", library, kind)
				document = Design.document.setContract(document, library, {
					inputs = { { id = "limit", kind = "readable", type = "number", preview = 240 } },
					outputs = {},
				})
				document = Design.document.change(document, library, document.root.id, "height", { literal = "hug" })
				document = Design.document.change(document, library, document.root.id, "maxWidth", { literal = 320 })
				document = Design.document.change(document, library, document.root.id, "maxHeight", { input = "limit" })
				local source = Design.emit(document, library, { name = document.name })
				local parsed = Design.parse(source, library)
				Verify.expect(Design.emit(parsed, library, { name = parsed.name })):toBe(source)
				Verify.expect(source):toContain("maxHeight = props.limit")
				Verify.expect(source):toContain("maxWidth = 320")
				local limit = Facet.Compose.cell<<Facet.DesignLiteral?>>(240)
				local built = Design.render(parsed, library, { bindings = { limit = { readable = limit } } })
				assert(typeof(built) == "Instance")
				local constraint = assert(built:FindFirstChildWhichIsA("UISizeConstraint"))
				Verify.expect(constraint.MaxSize.X):toBe(320)
				Verify.expect(constraint.MaxSize.Y):toBe(240)
				limit:set(120)
				Verify.expect(constraint.MaxSize.Y):toBe(120)
				local tokenLibrary = Kit.library({
					UI = ctx.UI,
					types = ctx.types,
					tokens = { path = "T.", require = "local T = require(game.ReplicatedStorage.Tokens)" },
				})
				local tokenDocument = Design.document.change(document, tokenLibrary, document.root.id, "maxHeight", {
					token = "size.panelHeight",
				})
				local tokenSource = Design.emit(tokenDocument, tokenLibrary, { name = tokenDocument.name })
				Verify.expect(tokenSource):toContain("maxHeight = T.size.panelHeight")
				Verify.expect(
					Design.emit(Design.parse(tokenSource, tokenLibrary), tokenLibrary, { name = tokenDocument.name })
				)
					:toBe(tokenSource)
				return built
			end).dispose)
		end
	end)

	case("round trips leaf grow and width limits through public control options", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			for _, kind in { "Text", "Label", "Button" } do
				Verify.expect(library.kinds[kind].fields.grow.type):toBe("number")
			end
			for _, kind in { "Text", "Label" } do
				Verify.expect(library.kinds[kind].fields.minWidth.type):toBe("number")
				Verify.expect(library.kinds[kind].fields.maxWidth.type):toBe("number")
			end
			local value = Design.document.setContract(Design.document.new("Bar", library, "HStack"), library, {
				inputs = { { id = "limit", kind = "readable", type = "number", preview = 240 } },
				outputs = {},
			})
			local text, label, button
			value, text = Design.document.insert(value, library, "n1", "Text")
			value, label = Design.document.insert(value, library, "n1", "Label")
			value, button = Design.document.insert(value, library, "n1", "Button")
			value = Design.document.rename(value, library, text, "Body")
			value = Design.document.rename(value, library, label, "Caption")
			value = Design.document.rename(value, library, button, "Go")
			value = Design.document.change(value, library, text, "grow", { literal = 2 })
			value = Design.document.change(value, library, text, "minWidth", { literal = 80 })
			value = Design.document.change(value, library, text, "maxWidth", { input = "limit" })
			value = Design.document.change(value, library, label, "grow", { literal = 1 })
			value = Design.document.change(value, library, label, "maxWidth", { literal = 200 })
			value = Design.document.change(value, library, button, "grow", { literal = 1 })
			local source = Design.emit(value, library, { name = value.name })
			Verify.expect(source):toContain("grow = 2")
			Verify.expect(source):toContain("minWidth = 80")
			Verify.expect(source):toContain("maxWidth = props.limit")
			Verify.expect(source):toContain("maxWidth = 200")
			Verify.expect(string.find(source, "Host.", 1, true)):toBe(nil)
			Verify.expect(string.find(source, "UIFlexItem", 1, true)):toBe(nil)
			Verify.expect(string.find(source, "UISizeConstraint", 1, true)):toBe(nil)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library, { name = parsed.name })):toBe(source)
			local limit = Facet.Compose.cell<<Facet.DesignLiteral?>>(240)
			local built = Design.render(parsed, library, { bindings = { limit = { readable = limit } } })
			assert(typeof(built) == "Instance")
			local function part(name: string): Instance
				return assert(built:FindFirstChild(name), name)
			end
			local function limitsOf(node: Instance): UISizeConstraint?
				local found = Nodes.as(node:FindFirstChild("SizeLimits"), "UISizeConstraint")
				return if found and found:IsA("UISizeConstraint") then found else nil
			end
			local function flexOf(node: Instance): UIFlexItem?
				return node:FindFirstChildWhichIsA("UIFlexItem")
			end
			local body = part("Body")
			local bodyGrow = assert(flexOf(body))
			Verify.expect(bodyGrow.Name):toBe("Grow")
			Verify.expect(bodyGrow.GrowRatio):toBe(2)
			Verify.expect(bodyGrow.ShrinkRatio):toBe(2)
			local bodyLimit = assert(limitsOf(body))
			Verify.expect(bodyLimit.MinSize.X):toBe(80)
			Verify.expect(bodyLimit.MaxSize.X):toBe(240)
			limit:set(60)
			Verify.expect(bodyLimit.MaxSize.X):toBe(80)
			local caption = part("Caption")
			Verify.expect(assert(flexOf(caption)).GrowRatio):toBe(1)
			Verify.expect(assert(limitsOf(caption)).MaxSize.X):toBe(200)
			local go = part("Go")
			local flexes = 0
			for _, child in go:GetChildren() do
				if child:IsA("UIFlexItem") then
					flexes += 1
					Verify.expect(child.Name):toBe("Grow")
				end
			end
			Verify.expect(flexes):toBe(1)
			Verify.expect(assert(flexOf(go)).GrowRatio):toBe(1)
			return built
		end).dispose)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			local rowFields: { Facet.DesignItemField } =
				{ { id = "id", type = "string" }, { id = "label", type = "string" } }
			local value = Design.document.setContract(Design.document.new("Rack", library, "VStack"), library, {
				inputs = {
					{ id = "tiles", kind = "readable", type = "list", fields = rowFields, required = true },
					{ id = "tall", kind = "readable", type = "number", preview = 180 },
				},
				outputs = {},
			})
			local grid, cell
			value, grid = Design.document.insert(value, library, "n1", "VirtualGrid")
			value = Design.document.rename(value, library, grid, "Tiles")
			value = Design.document.bind(value, library, grid, { from = "tiles", key = "id" })
			value, cell = Design.document.insert(value, library, grid, "Text")
			value = Design.document.change(value, library, cell, "text", { item = "label" })
			value = Design.document.bind(value, library, grid, { from = "tiles", key = "id", row = cell })
			value = Design.document.change(value, library, grid, "maxWidth", { literal = 320 })
			value = Design.document.change(value, library, grid, "maxHeight", { input = "tall" })
			local source = Design.emit(value, library, { name = value.name })
			Verify.expect(source):toContain("maxWidth = 320")
			Verify.expect(source):toContain("maxHeight = props.tall")
			Verify.expect(string.find(source, "Host.", 1, true)):toBe(nil)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library, { name = parsed.name })):toBe(source)
			local tall = Facet.Compose.cell<<Facet.DesignLiteral?>>(180)
			local built = Design.render(parsed, library, {
				inputs = { tiles = { { id = "a", label = "A" } } },
				bindings = { tall = { readable = tall } },
			})
			assert(typeof(built) == "Instance")
			local tiles = assert(built:FindFirstChild("Tiles"))
			local found = Nodes.as(tiles:FindFirstChild("SizeLimits"), "UISizeConstraint")
			local constraint = assert(if found and found:IsA("UISizeConstraint") then found else nil)
			Verify.expect(constraint.MaxSize.X):toBe(320)
			Verify.expect(constraint.MaxSize.Y):toBe(180)
			tall:set(90)
			Verify.expect(constraint.MaxSize.Y):toBe(90)
			return built
		end).dispose)
	end)

	case("binds grow on stacks, lists, pagination and leaves and removes it at zero", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local library = live(ctx)
			for _, kind in { "AdaptiveStack", "VirtualList", "VirtualGrid", "Outline", "Pagination" } do
				Verify.expect(library.kinds[kind].fields.grow.type):toBe("number")
			end
			local rowFields: { Facet.DesignItemField } =
				{ { id = "id", type = "string" }, { id = "label", type = "string" } }
			local value = Design.document.setContract(Design.document.new("Panel", library, "VStack"), library, {
				inputs = {
					{ id = "rows", kind = "readable", type = "list", fields = rowFields, required = true },
					{ id = "weight", kind = "readable", type = "number", preview = 1 },
				},
				outputs = {},
			})
			local columns, messages, row, pages, body
			value, columns = Design.document.insert(value, library, "n1", "AdaptiveStack")
			value = Design.document.rename(value, library, columns, "Columns")
			value, messages = Design.document.insert(value, library, "n1", "VirtualList")
			value = Design.document.rename(value, library, messages, "Messages")
			value = Design.document.bind(value, library, messages, { from = "rows", key = "id" })
			value, row = Design.document.insert(value, library, messages, "Text")
			value = Design.document.change(value, library, row, "text", { item = "label" })
			value = Design.document.bind(value, library, messages, { from = "rows", key = "id", row = row })
			value, pages = Design.document.insert(value, library, "n1", "Pagination")
			value = Design.document.rename(value, library, pages, "Pages")
			value, body = Design.document.insert(value, library, "n1", "Text")
			value = Design.document.rename(value, library, body, "Body")
			for _, id in { columns, messages, pages, body } do
				value = Design.document.change(value, library, id, "grow", { input = "weight" })
			end
			local source = Design.emit(value, library, { name = value.name })
			local _, bound = string.gsub(source, "grow = props.weight", "")
			Verify.expect(bound):toBe(4)
			Verify.expect(string.find(source, "UIFlexItem", 1, true)):toBe(nil)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library, { name = parsed.name })):toBe(source)
			local weight = Facet.Compose.cell<<Facet.DesignLiteral?>>(1)
			local built = Design.render(parsed, library, {
				inputs = { rows = { { id = "a", label = "A" } } },
				bindings = { weight = { readable = weight } },
			})
			assert(typeof(built) == "Instance")
			local parts = {}
			for _, name in { "Columns", "Messages", "Pages", "Body" } do
				table.insert(parts, (assert(built:FindFirstChild(name), name)))
			end
			local function check(expected: number?)
				for _, part in parts do
					local flex = part:FindFirstChild("Grow")
					if expected == nil then
						Verify.expect(flex):toBe(nil)
					else
						local item = assert(if flex and flex:IsA("UIFlexItem") then flex else nil, part.Name)
						Verify.expect(item.FlexMode):toBe(ctx.types.Enum.UIFlexMode.Custom)
						Verify.expect(item.GrowRatio):toBe(expected)
						Verify.expect(item.ShrinkRatio):toBe(expected)
					end
				end
			end
			check(1)
			weight:set(3)
			check(3)
			weight:set(0)
			check(nil)
			weight:set(nil)
			check(nil)
			weight:set(2)
			check(2)
			return built
		end).dispose)
	end)

	case("a static grow of zero adds no flex item and a negative grow stops", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context): unknown
			local UI = ctx.UI
			local built = UI.VStack "Root" {
				UI.AdaptiveStack "Columns" { grow = 0 },
				UI.Pagination "Pages" { page = 1, pageCount = 3, onChange = function() end, grow = 2 },
				UI.Button "Go" { label = "Go", grow = 0 },
			}
			Verify.expect(assert(built:FindFirstChild("Columns")):FindFirstChild("Grow")):toBe(nil)
			Verify.expect(assert(built:FindFirstChild("Go")):FindFirstChild("Grow")):toBe(nil)
			local grow = assert(assert(built:FindFirstChild("Pages")):FindFirstChild("Grow"))
			Verify.expect(grow:IsA("UIFlexItem")):toBe(true)
			local ok, failure = pcall(function()
				return UI.Text "Bad" { text = "x", grow = -1 }
			end)
			Verify.expect(ok):toBe(false)
			Verify.expect(string.find(tostring(failure), "Facet grow must be", 1, true) ~= nil):toBe(true)
			return built
		end).dispose)
	end)

	case("round trips Button hover and selection actions without activation", function(test: Verify.Context)
		local exercise: (() -> ())? = nil
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local library = live(ctx)
			local value = Design.document.setContract(Design.document.new("Preview", library, "Button"), library, {
				inputs = {},
				outputs = {
					{ id = "onEnter", args = { "number", "number" } },
					{ id = "onLeave", args = { "number", "number" } },
					{ id = "onFocus" },
					{ id = "onActivate" },
				},
			})
			local events: { [string]: string } = {
				MouseEnter = "onEnter",
				MouseLeave = "onLeave",
				SelectionGained = "onFocus",
			}
			for event, output in events do
				value = Design.document.change(value, library, "n1", event, { output = output })
			end
			value = Design.document.change(value, library, "n1", "onActivate", { output = "onActivate" })
			local source = Design.emit(value, library)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			for event, output in events do
				Verify.expect(Kit.controls.Button.fields[event].type):toBe("event")
				Verify.expect(library.kinds.Button.fields[event].type):toBe("event")
				Verify.expect(parsed.root.props[event].output):toBe(output)
			end
			local entered, left, focused, activated = 0, 0, 0, 0
			local built = Design.render(parsed, library, {
				outputs = {
					onEnter = function(args: { Facet.DesignLiteral })
						entered += 1
						Verify.expect(args):toEqual({ 24, 36 })
					end,
					onLeave = function(args: { Facet.DesignLiteral })
						left += 1
						Verify.expect(args):toEqual({ 140, 90 })
					end,
					onFocus = function(args: { Facet.DesignLiteral })
						focused += 1
						Verify.expect(args):toEqual({})
					end,
					onActivate = function()
						activated += 1
					end,
				},
			})
			assert(typeof(built) == "Instance" and built:IsA("TextButton"))
			exercise = function()
				engine.environment.fire(VerifyRoblox.assertInstance(built), "MouseEnter", 24, 36)
				Verify.expect(entered):toBe(1)
				Verify.expect(left):toBe(0)
				Verify.expect(focused):toBe(0)
				engine.environment.fire(VerifyRoblox.assertInstance(built), "MouseLeave", 140, 90)
				engine.environment.fire(VerifyRoblox.assertInstance(built), "SelectionGained")
				ctx.runtime:settle()
				Verify.expect(entered):toBe(1)
				Verify.expect(left):toBe(1)
				Verify.expect(focused):toBe(1)
				Verify.expect(activated):toBe(0)
				engine.environment.fire(VerifyRoblox.assertInstance(built), "Activated")
				Verify.expect(activated):toBe(1)
			end
			return built
		end).dispose)
		assert(exercise)()
	end)

	case("round trips Sheet initialFocus and selects the named action on opening", function(test: Verify.Context)
		local shown = Facet.Compose.cell(false)
		local world = overlay.new(function(UI, _Host, engine)
			local library = live({ UI = UI, types = engine.types })
			local value = Design.document.setContract(Design.document.new("Actions", library, "Sheet"), library, {
				inputs = { { id = "shown", kind = "cell", type = "boolean", required = true } },
				outputs = {},
			})
			value = Design.document.change(value, library, "n1", "isPresented", { input = "shown" })
			value = Design.document.change(value, library, "n1", "placement", { literal = "center" })
			value = Design.document.change(value, library, "n1", "closeButton", { literal = true })
			local body: string
			value, body = Design.document.insert(value, library, "n1", "VStack")
			for _, name in { "First", "Chosen" } do
				local action: string
				value, action = Design.document.insert(value, library, body, "Button")
				value = Design.document.rename(value, library, action, name)
			end
			value = Design.document.change(value, library, "n1", "initialFocus", { literal = "Chosen" })
			local source = Design.emit(value, library)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			Verify.expect(Kit.controls.Sheet.fields.initialFocus.type):toBe("string")
			Verify.expect(library.kinds.Sheet.fields.initialFocus.type):toBe("string")
			Verify.expect(parsed.root.props.initialFocus.literal):toBe("Chosen")
			local built = Design.render(parsed, library, { bindings = { shown = { readable = shown } } })
			assert(typeof(built) == "Instance")
			return built
		end, { motionLevel = "none" })
		test:defer(world.stop)
		world.engine.environment.poke(world.input, "PreferredInput", world.Enum.PreferredInput.Gamepad)
		Verify.expect(world.gui.SelectedObject):toBe(nil)
		for _ = 1, 2 do
			shown:set(true)
			world.advance(1 / 60, 3)
			local chosen = Nodes.as(world.find("Chosen"), "TextButton")
			Verify.expect(chosen ~= nil):toBe(true)
			Verify.expect(if world.gui.SelectedObject then world.gui.SelectedObject.Name else "nil"):toBe("Chosen")
			Verify.expect(world.gui.SelectedObject == chosen):toBe(true)
			shown:set(false)
			world.advance(1 / 60, 3)
		end
	end)

	case("forwards native TextInput edits and focus through Design events", function(test: Verify.Context)
		local exercise: (() -> ())? = nil
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local library = live(ctx)
			local value = Design.document.setContract(Design.document.new("Editor", library, "VStack"), library, {
				inputs = {
					{
						id = "rows",
						kind = "readable",
						type = "list",
						required = true,
						fields = { { id = "rowKey", type = "string" }, { id = "text", type = "string" } },
					},
				},
				outputs = {
					{ id = "onEdit", args = { "string" } },
					{ id = "onFocus", args = { "string" } },
				},
			})
			local rowId: string
			value, rowId = Design.document.insert(value, library, "n1", "TextInput")
			value = Design.document.bind(value, library, "n1", { from = "rows", key = "rowKey" })
			value = Design.document.change(value, library, rowId, "value", { item = "text" })
			value = Design.document.change(value, library, rowId, "onChange", { output = "onEdit" })
			value =
				Design.document.change(value, library, rowId, "Focused", { output = "onFocus", fields = { "rowKey" } })
			local source = Design.emit(value, library)
			local parsed = Design.parse(source, library)
			Verify.expect(Design.emit(parsed, library)):toBe(source)
			local row = { rowKey = "r1", text = "Before" }
			local edits, focused = 0, 0
			local built = Design.render(parsed, library, {
				inputs = { rows = { row } },
				outputs = {
					onEdit = function(args: { Facet.DesignLiteral })
						edits += 1
						Verify.expect(args):toEqual({ "After" })
					end,
					onFocus = function(args: { Facet.DesignLiteral })
						focused += 1
						Verify.expect(args):toEqual({ "r1" })
					end,
				},
			})
			assert(typeof(built) == "Instance")
			local input = assert(built:FindFirstChild("TextInput", true))
			assert(input:IsA("TextBox"))
			exercise = function()
				engine.environment.fire(VerifyRoblox.assertInstance(input), "Focused")
				input.Text = "After"
				ctx.runtime:settle()
				Verify.expect(edits):toBe(1)
				Verify.expect(focused):toBe(1)
				Verify.expect(row.text):toBe("Before")
			end
			return built
		end).dispose)
		assert(exercise)()
	end)
end
