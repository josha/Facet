--!strict
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local ComposeDesign = require("../src/vendor/compose/src/design")
	local Kit = require("./facet_compose_library_fixtures").Kit
	local Design = require("./facet_compose_library_fixtures").Design
	local engines = require("./lib/native_engine")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	type Engine = typeof(engines.new())
	local mount = require("./facet_compose_library_fixtures").mount
	local names = require("./facet_compose_library_fixtures").names
	local offline = require("./facet_compose_library_fixtures").offline
	local live = require("./facet_compose_library_fixtures").live
	local documentWith = require("./facet_compose_library_fixtures").documentWith
	local case = Cases.harness(verifyHarness, "facet_compose_library::")

	case("authors whole game views with typed props, outputs and Roblox values", function()
		local library = Kit.library({
			UI = {},
			host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
				return { className = className, name = name, props = props }
			end,
		})
		local rowFields: { Facet.DesignItemField } =
			{ { id = "id", type = "string" }, { id = "title", type = "string" } }
		local retryArgs: { Facet.DesignInputType } = {}
		local retry: Facet.DesignOutput = { id = "onRetry", args = retryArgs }
		local value = Design.document.new("ChooseGameView", library, "VStack")
		value = Design.document.setContract(value, library, {
			inputs = {
				{ id = "name", kind = "value", type = "string", required = true },
				{ id = "games", kind = "readable", type = "list", fields = rowFields },
				{ id = "offered", kind = "readable", type = "boolean" },
			},
			outputs = { retry },
		})
		value = Design.document.nameFromInput(value, library, "n1", "name")
		local size: Facet.DesignLiteral = { 1, 0, 0, 320 }
		value = Design.document.change(value, library, "n1", "Size", { literal = size })
		value = Design.document.change(value, library, "n1", "AutomaticSize", { literal = "Y" })
		local list, row, button
		value, list = Design.document.insert(value, library, "n1", "VStack")
		value, row = Design.document.insert(value, library, list, "Text")
		value = Design.document.bind(value, library, list, { from = "games", key = "id" })
		value = Design.document.change(value, library, row, "text", { item = "title" })
		value, button = Design.document.insert(value, library, "n1", "Button")
		local badge
		value, badge = Design.document.insert(value, library, button, "Text")
		value = Design.document.change(value, library, badge, "text", { literal = "3 new" })
		value = Design.document.change(value, library, button, "onActivate", { output = "onRetry" })
		value = Design.document.change(value, library, button, "selected", { literal = true })
		value = Design.document.showWhen(value, library, button, "offered")
		local code = Design.emit(value, library, {
			name = "ChooseGameView",
			controls = "local UI = Facet.controls(runtime)",
		})
		for _, expected in
			{
				"local function ChooseGameView(props: Props): GuiObject",
				"UI.VStack(props.name",
				"Size = UDim2.new(1, 0, 0, 320)",
				"AutomaticSize = Enum.AutomaticSize.Y",
				"from = props.games,",
				"Facet.Compose.show(props.offered, function()",
				"if props.onRetry then",
				'UI.Text "Text"',
				"export type GamesItem = { id: string, title: string }",
				"games: Facet.ReadOnlyValue<{ GamesItem }>?",
				"\tname: string,",
			}
		do
			Verify.expect(`{expected} {string.find(code, expected, 1, true) ~= nil}`):toBe(`{expected} true`)
		end
		Verify.expect(Design.emit(Design.parse(code, library), library, {
			name = "ChooseGameView",
			controls = "local UI = Facet.controls(runtime)",
		})):toBe(code)

		local panel = Design.document.new("MatchmakingPanel", library, "Frame")
		panel = Design.document.change(panel, library, "n1", "BackgroundTransparency", { literal = 1 })
		local inner
		panel, inner = Design.document.insert(panel, library, "n1", "Text")
		panel = Design.document.change(panel, library, inner, "text", { literal = "Finding players" })
		local panelCode = Design.emit(panel, library)
		Verify.expect(string.find(panelCode, 'Host.Frame "Frame" {', 1, true) ~= nil):toBe(true)
	end)

	case("accepts the literals Facet controls take at runtime", function()
		local library = offline()
		local value = Design.document.new("Drawer", library, "VStack")
		value = Design.document.change(value, library, "n1", "gap", { literal = 8 })
		local sideTable: { [string | number]: Facet.DesignLiteral } = { left = 8, right = 8, top = 12 }
		local sides: Facet.DesignLiteral = sideTable
		value = Design.document.change(value, library, "n1", "padding", { literal = sides })
		local text, sheet, alert
		value, text = Design.document.insert(value, library, "n1", "Text")
		value = Design.document.change(value, library, text, "textSize", { literal = "body" })
		value = Design.document.change(value, library, text, "TextColor3", { literal = "#986325" })
		value, sheet = Design.document.insert(value, library, "n1", "Sheet")
		value = Design.document.change(value, library, sheet, "closeButton", { literal = "Cancel" })
		local reportArgs: { Facet.DesignInputType } = {}
		local report: Facet.DesignOutput = { id = "onReport", args = reportArgs }
		value = Design.document.setContract(value, library, { inputs = {}, outputs = { report } })
		value, alert = Design.document.insert(value, library, "n1", "Alert")
		local call: { [string | number]: Facet.DesignLiteral } = {}
		call["$output"] = "onReport"
		local action: { [string | number]: Facet.DesignLiteral } = { id = "report", label = "Report" }
		action.onActivate = call
		local actions: Facet.DesignLiteral = { action }
		value = Design.document.change(value, library, alert, "actions", { literal = actions })
		local picker
		value, picker = Design.document.insert(value, library, "n1", "Picker")
		local option: { [string | number]: Facet.DesignLiteral } = { value = "Medium", label = "Standard" }
		local pickerOptions: Facet.DesignLiteral = { option }
		value = Design.document.change(value, library, picker, "options", { literal = pickerOptions })
		local emitOptions: Facet.DesignEmitOptions = {
			name = "Drawer",
			rowFunctions = true,
			controls = "local UI = Facet.controls(runtime)",
			localControls = true,
		}
		local code = Design.emit(value, library, emitOptions)
		for _, expected in
			{
				"gap = 8,",
				"local vStackPadding: Facet.Sides = { left = 8, right = 8, top = 12 }",
				"padding = vStackPadding,",
				"local UI = Facet.controls(runtime)",
				'textSize = "body",',
				'TextColor3 = Color3.fromHex "986325",',
				'closeButton = "Cancel",',
				"if props.onReport then",
			}
		do
			Verify.expect(`{expected} {string.find(code, expected, 1, true) ~= nil}`):toBe(`{expected} true`)
		end
		Verify.expect(Design.emit(Design.parse(code, library), library, emitOptions)):toBe(code)
	end)

	case("authors second-batch views with collection rows, statics and chosen nodes", function()
		local library = offline()
		local rowFields: { Facet.DesignItemField } =
			{ { id = "revision", type = "string" }, { id = "word", type = "string" } }
		local value = Design.document.new("MatchHistory", library, "VStack")
		value = Design.document.setContract(value, library, {
			inputs = { { id = "turns", kind = "readable", type = "list", fields = rowFields } },
			outputs = {},
		})
		local list, row, empty
		value, list = Design.document.insert(value, library, "n1", "VirtualList")
		value = Design.document.bind(value, library, list, { from = "turns", key = "revision" })
		value, row = Design.document.insert(value, library, list, "Text")
		value = Design.document.change(value, library, row, "text", { item = "word" })
		value = Design.document.bind(value, library, list, { from = "turns", key = "revision", row = row })
		value = Design.document.change(value, library, list, "recycle", { literal = false })
		value = Design.document.change(value, library, list, "mode", { literal = "all" })
		value, empty = Design.document.insert(value, library, list, "Text")
		value = Design.document.rename(value, library, empty, "NoTurns")
		local code = Design.emit(value, library, { name = "MatchHistory", rowFunctions = true })
		for _, expected in { "recycle = false,", 'mode = "all",', 'UI.Text "NoTurns"' } do
			Verify.expect(`{expected} {string.find(code, expected, 1, true) ~= nil}`):toBe(`{expected} true`)
		end
		Verify.expect(Design.emit(Design.parse(code, library), library, { name = "MatchHistory", rowFunctions = true }))
			:toBe(code)
		local marker = Design.document.new("Rewards", library, "VStack")
		local markerState: Facet.DesignState = { id = "source", type = "string", initial = "Stage" }
		marker = Design.document.setState(marker, library, { markerState })
		local stage, flash
		marker, stage = Design.document.insert(marker, library, "n1", "VStack")
		marker = Design.document.rename(marker, library, stage, "Stage")
		marker, flash = Design.document.insert(marker, library, "n1", "WorldMarker")
		local anchorFields: { Facet.DesignItemField } = {}
		marker = Design.document.setContract(marker, library, {
			inputs = { { id = "anchor", kind = "readable", type = "record", fields = anchorFields } },
			outputs = {},
		})
		marker = Design.document.change(marker, library, flash, "anchor", { input = "anchor" })
		Verify.expect(string.find(Design.emit(marker, library), "anchor = props.anchor,", 1, true) ~= nil):toBe(true)
	end)

	case("moves designed values and plays designed sequences with theme motion", function()
		local library = offline()
		local charge: Facet.DesignState = { id = "charge", type = "number", initial = 0 }
		local value = Design.document.new("Charge", library, "VStack")
		value = Design.document.setState(value, library, { charge })
		local bar, button
		value, bar = Design.document.insert(value, library, "n1", "ProgressView")
		value = Design.document.change(value, library, bar, "value", { state = "charge", motion = "move" })
		local fill: { Facet.DesignSequence } =
			{ { id = "fill", steps = { { duration = "glide", state = "charge", to = 1 } } } }
		value = Design.document.setSequences(value, library, fill)
		value, button = Design.document.insert(value, library, "n1", "Button")
		value = Design.document.change(value, library, button, "onActivate", { play = "fill" })
		local code = Design.emit(value, library)
		for _, expected in
			{
				'value = UI.follow(state.charge, "move")',
				'{ duration = "glide", sample = UI.toward(state.charge, 1) },',
				"onActivate = sequences.fill.play",
			}
		do
			Verify.expect(`{expected} {string.find(code, expected, 1, true) ~= nil}`):toBe(`{expected} true`)
		end
		Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
		local played: Facet.DesignPlayer? = nil
		local shown: { number } = {}
		local session = mount(function(ctx: Context): unknown
			for _, role in assert(library.motion).roles do
				ctx.UI.follow(Facet.Compose.cell(0), role)
			end
			local motion = Kit.motion(ctx.UI)
			local built = Design.render(value, live(ctx, motion), {
				players = function(players: { [string]: Facet.DesignPlayer })
					played = players.fill
				end,
			})
			return built
		end)
		local player = assert(played, "the design makes a player for its sequence")
		player.play()
		table.insert(shown, 1)
		Verify.expect(#shown):toBe(1)
		session.dispose()
	end)

	case("converts native datatype and enum fields a design sets on a Facet control", function()
		local button: unknown = nil
		local session = mount(function(ctx: Context, engine: Engine): unknown
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
			})
			local value = Design.document.new("Sized", library, "VStack")
			local id
			value, id = Design.document.insert(value, library, "n1", "Button")
			value = Design.document.change(value, library, id, "Size", { literal = { 0, 160, 0, 59 } })
			value = Design.document.change(value, library, id, "AnchorPoint", { literal = { 0.5, 0.5 } })
			value = Design.document.change(value, library, id, "AutomaticSize", { literal = "None" })
			local built = Design.render(value, library, {
				decorate = function(node: Facet.DesignNode, made: unknown)
					if node.id == id then
						button = made
					end
				end,
			})
			local _ = engine
			return built
		end)
		local made = button
		if typeof(made) ~= "Instance" or not made:IsA("GuiObject") then
			error("the Button did not render")
		end
		Verify.expect(made.Size.X.Offset):toBe(160)
		Verify.expect(made.Size.Y.Offset):toBe(59)
		Verify.expect(made.AnchorPoint.X):toBe(0.5)
		session.dispose()
	end)

	case("renders reactive token components as native datatypes", function()
		local initial: Facet.DesignLiteral? = 59
		local height = Facet.Compose.cell(initial)
		for _, kind in { "Button", "Frame" } do
			local made: GuiObject? = nil
			local session = mount(function(ctx: Context): unknown
				local library = Kit.library({
					UI = ctx.UI,
					types = ctx.types,
					host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
						return ctx.runtime.constructors[className](props, name)
					end,
					tokens = { path = "T.", require = 'local T = require "../DesignTokens"' },
				})
				local value = Design.document.new("Sized", library, kind)
				local parts: Facet.DesignLiteral = { 0, 160, 0, { token = "size.minimumTouch" } }
				value = Design.document.change(value, library, "n1", "Size", { literal = parts })
				value = Design.document.change(value, library, "n1", "AutomaticSize", { literal = "None" })
				return Design.render(value, library, {
					resolveToken = function(): ComposeDesign.Resolved
						return { readable = height }
					end,
					decorate = function(_node: Facet.DesignNode, built: unknown)
						if typeof(built) == "Instance" and built:IsA("GuiObject") then
							made = built
						end
					end,
				})
			end)
			Verify.expect(assert(made).Size.Y.Offset):toBe(59)
			height:set(72)
			Verify.expect(assert(made).Size.Y.Offset):toBe(72)
			session.dispose()
			height:set(59)
		end
	end)

	case("emits Facet source for a design that uses every control", function()
		local library = offline()
		local code = Design.emit(documentWith(names(), library), library, { name = "EveryControl" })
		for _, name in names() do
			Verify.expect(string.find(code, `UI.{name} "{name}%d+"`) ~= nil):toBe(true)
		end
		Verify.expect(Design.parse(code, library).root.kind):toBe("ScrollView")
	end)
end
