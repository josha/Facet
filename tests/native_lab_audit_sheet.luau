--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local styleProperties = require("./lib/style_properties")
local function record(value: unknown): { [string]: unknown }
	assert(type(value) == "table")
	local fields: { [string]: unknown } = {}
	for key, item in value do
		if type(key) == "string" then
			fields[key] = item
		end
	end
	return fields
end

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local engineLib = require("./lib/native_engine")
	local Compose = require("./native_lab_audit_fixtures").Compose
	local themes = require("./native_lab_audit_fixtures").themes
	local loadSource = require("./native_lab_audit_fixtures").loadSource
	local catalogPages = require("./native_lab_audit_fixtures").catalogPages
	local sheetFor = require("./native_lab_audit_fixtures").sheetFor
	local rule = require("./native_lab_audit_fixtures").rule
	type SheetDemo = (
		{
			UI: FacetControls,
			Compose: ComposeModule,
			cell: <T>(string, T) -> Facet.Value<T>,
		}
	) -> NavigationProps.SheetSpec
	type MatrixProps = {
		width: unknown?,
		label: unknown?,
		Size: unknown?,
		AutomaticSize: unknown?,
		[string]: unknown,
	}
	local case = Cases.harness(verifyHarness, "native_lab_audit::native lab audit: drag and drop::")

	verifyHarness:case("mounts the live Sheet body-height demo when presented", {
		id = "native_lab_audit::live Sheet body height presented",
		run = function()
			for _, size in { { 389, 824 }, { 1280, 720 } } do
				local initial = engineLib.new()
				local w = worlds.new(function(UI, _Host, engine)
					local environment = record(engine.types)
					environment.require = function(path: string)
						assert(path == "./catalog_types")
						return {}
					end
					local demo = loadSource("examples/facet-lab/src/sheet_content_demo.luau", environment)
					local props = Nodes.fixtures().sheetDemo(demo, {
						UI = UI,
						Compose = Compose,
						cell = function<T>(_name: string, value: T): Facet.Value<T>
							return Compose.cell(value)
						end,
					})
					props.isPresented = Compose.cell(true)
					return UI.Sheet(props)
				end, {
					environment = { viewportSize = initial.types.Vector2.new(size[1], size[2]) },
					motionLevel = "none",
				})
				Verify.expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
				w.stop()
			end
		end,
	})

	case("Travel rows use the theme surface and its changing readout wraps at each smoke width", function()
		type Demo = {
			travel: (FacetControls, RobloxHost, ComposeModule, "straight" | "arc") -> Frame,
			shuffle: (FacetControls, RobloxHost, ComposeModule) -> Frame,
		}
		for _, width in { 389, 430, 1280 } do
			for _, mode in { "foundation-dark", "foundation-light" } do
				local foundation = require("../examples/facet-lab/themes/foundation")
				local theme = assert((foundation.build(themes, mode)))
				local w = worlds.new(function(UI, Host, engine)
					local environment: { [string]: unknown } = {}
					for key, value in record(engine.types) do
						environment[key] = value
					end
					local loaded = loadSource("examples/facet-lab/src/zoom_travel_demo.luau", environment)
					return Host.Frame {
						Nodes.method(loaded, "travel")(UI, Host, Compose, "straight"),
						Nodes.method(loaded, "shuffle")(UI, Host, Compose),
					}
				end, { theme = theme })
				for _, name in { "SourceRow", "DestinationRow" } do
					Verify.expect(w.get(name, "Frame"):HasTag("facet-surface")):toBe(true)
				end
				local readout = w.get("TravelReadout", "TextLabel")
				Verify.expect(readout ~= nil):toBe(true)
				Verify.expect(readout.TextWrapped):toBe(true)
				Verify.expect(readout.Size.X.Scale):toBe(1)
				Verify.expect(readout.AutomaticSize):toBe(w.engine.types.Enum.AutomaticSize.Y)
				w.bounds(readout, width - 80, 24)
				local sheet, stopSheet = sheetFor(theme)
				local paint = styleProperties(assert(rule(sheet, ".facet-surface"))).BackgroundColor3
				local palette = theme.style.themes[if mode == "foundation-dark" then 1 else 2].colors.surface
				Verify.expect(paint):toBe(w.engine.types.Color3.new(palette.r, palette.g, palette.b))
				stopSheet()
				w.stop()
			end
		end
	end)

	case("Theme finish rows take the plate of a look theme and the panel finish without one", function()
		type Page = { make: (FacetControls, { [string]: unknown }, { [string]: unknown }) -> Instance }
		local looks = require("../examples/facet-lab/themes/looks")
		local plated = looks.make(themes, "hard")
		local plain = assert((themes.define(themes.neutralPackage())))
		for _, rows in { "cards", "stacks" } do
			local selected = Compose.cell(plated)
			local w = worlds.new(function(UI, Host, engine, runtime)
				local environment: { [string]: unknown } = {}
				for key, value in record(engine.types) do
					environment[key] = value
				end
				environment.require = function(path: string): unknown
					local name = assert(string.match(path, "^%./([%w_]+)$"))
					return loadSource(`examples/facet-lab/src/{name}.luau`, environment)
				end
				local page = loadSource("examples/facet-lab/src/finish_page.luau", environment)
				return Nodes.method(page, "make")(UI, { rows = rows }, {
					UI = UI,
					Host = Host,
					Compose = Compose,
					Facet = Facet,
					app = { runtime = runtime },
					types = engine.types,
					ctx = { theme = selected },
					log = function(_name: string)
						return function(...: unknown) end
					end,
				})
			end, { theme = selected, motionLevel = "none" })
			local function row()
				local found = w.get("TaroMilk", "Frame")
				return if rows == "cards" then found:FindFirstChild("Body") else found
			end
			Verify.expect(Nodes.as(row(), "Frame"):HasTag("facet-plate-row")):toBe(true)
			Verify.expect(Nodes.as(Nodes.as(row(), "Frame"):FindFirstChild("ChromeShadow"), "UIShadow").Offset.Y.Offset)
				:toBe(3)
			selected:set(plain)
			Verify.expect(Nodes.as(row(), "Frame"):HasTag("facet-plate-row")):toBe(false)
			selected:set(plated)
			Verify.expect(Nodes.as(row(), "Frame"):HasTag("facet-plate-row")):toBe(true)
			w.stop()
		end
		local neutral = themes.neutralPackage().style.themes
		for _, name in { "flat", "raised", "glow" } do
			local look = looks.make(themes, name)
			Verify.expect(assert(look.chrome)["plate-row"] ~= nil):toBe(true)
			Verify.expect(#look.style.themes):toBe(#neutral)
			for index, palette in look.style.themes do
				Verify.expect(palette.name):toBe(neutral[index].name)
				Verify.expect(palette.colors.surface.r):toBe(neutral[index].colors.surface.r)
			end
		end
	end)

	case("mounts catalog controls at the smoke viewports", function(context)
		type Props = { [string | number]: unknown }
		type PageContext = {
			UI: FacetControls,
			Host: RobloxHost,
			Compose: ComposeModule,
			[string]: unknown,
		}
		type Page = {
			base: ((PageContext) -> Props)?,
			make: ((FacetControls, Props, PageContext) -> Instance)?,
		}
		local rows: { string } = {}
		for _, size in { { 389, 762 }, { 430, 932 }, { 1280, 720 } } do
			local initial = engineLib.new()
			local runService = Nodes.service({ Heartbeat = initial.heartbeat }, "RunService")
			local environment: { [string]: unknown } = {}
			for key, value in record(initial.types) do
				if type(key) == "string" then
					environment[key] = value
				end
			end
			environment.game = {
				GetService = function(_self: unknown, name: string)
					assert(name == "RunService")
					return runService
				end,
			}
			environment.require = function(path: string): unknown
				local name = assert(string.match(path, "^%./([%w_]+)$"))
				return loadSource(`examples/facet-lab/src/{name}.luau`, environment)
			end
			local catalog = loadSource("examples/facet-lab/src/catalog.luau", environment)
			local count = 0
			for id, data in Nodes.fixtures().catalog(catalog) do
				if not string.match(id, "^[A-Z]") or data.base == nil then
					continue
				end
				local mounted = false
				local w = worlds.new(
					function(
						UI: FacetControls,
						Host: RobloxHost,
						engine: engineLib.Engine,
						runtime: ComposeRuntime
					): Instance
						Nodes.merge(runService, { Heartbeat = engine.heartbeat })
						local constructor = Nodes.fields(UI)[id]
						if constructor == nil then
							return Host.Folder {}
						end
						local c: PageContext = {
							UI = UI,
							Host = Host,
							Compose = Compose,
							Facet = Facet,
							app = { runtime = runtime },
							types = engine.types,
							logical = Compose.cell({ width = size[1], height = size[2] }),
							cell = function<T>(_name: string, initial: T)
								return Compose.cell(initial)
							end,
							log = function(_name: string)
								return function(...: unknown) end
							end,
						}
						local props = assert(data.base)(c)
						local node = if data.make then data.make(UI, props, c) else Nodes.method(UI, id)(props)
						mounted = true
						return node
					end,
					{
						environment = { viewportSize = initial.types.Vector2.new(size[1], size[2]) },
						motionLevel = "none",
					}
				)
				if mounted then
					count += 1
				end
				w.stop()
			end
			Verify.expect(count > 0):toBe(true)
			table.insert(rows, `{size[1]}x{size[2]}: {count} catalog control mounts; native text and layout unmeasured`)
		end
	end)

	case("matrix bounds intrinsic buttons without changing pure helper arguments", function()
		local available = Compose.cell(353)
		local w = worlds.new(function(UI, Host, engine)
			local fields: MatrixProps = {
				Name = "LongMatrixButton",
				label = string.rep("Long label ", 12),
			}
			local props = require("../examples/facet-lab/src/matrix_width")(Compose, fields, available, true)
			local node = Nodes.invoke(UI.Button, props)
			require("../examples/facet-lab/src/matrix_limit")(Compose, Host, node, available, engine.types.Vector2)
			return node
		end)
		local limit = w.get("MatrixLimit", "UISizeConstraint")
		Verify.expect(limit.MaxSize.X):toBe(353)
		available:set(280)
		Verify.expect(limit.MaxSize.X):toBe(280)
		w.stop()
	end)

	case("Lab successful render clears only its prior refusal", function()
		local render = require("../examples/facet-lab/src/render_result")
		local errors = { Picker = { playground = "old refusal", S1 = "other refusal" } }
		Verify.expect(render(errors, "Picker", "playground", function()
			return "mounted"
		end)):toBe("mounted")
		Verify.expect(errors.Picker.playground):toBe(nil)
		Verify.expect(errors.Picker.S1):toBe("other refusal")
	end)

	case("Lab Reset remounts control local state", function()
		local items = Compose.cell({ { id = "Rating", revision = 0 } })
		local w = worlds.new(function(UI)
			return UI.VStack {
				Compose.keyed({
					from = items,
					key = require("../examples/facet-lab/src/page_key"),
					render = function()
						return UI.Text { Name = "ResetValue", text = "Before" }
					end,
				}),
			}
		end)
		local old = w.get("ResetValue", "TextLabel")
		old.Text = "After"
		items:set({ { id = "Rating", revision = 1 } })
		Verify.expect(w.get("ResetValue", "TextLabel").Text):toBe("Before")
		Verify.expect(old.Parent):toBe(nil)
		w.stop()
	end)

	case("LevelPicker disables custom glyph state for bar segments", function()
		local data = catalogPages(engineLib.new().types).LevelPicker
		Verify.expect(data.valid({ segment = "bar", glyphs = { filled = "●", empty = "○" } })):toBe(false)
		Verify.expect(data.valid({ segment = "glyph", glyphs = { filled = "●", empty = "○" } })):toBe(true)
	end)

	case("Lab long label preview gives text a bounded native width", function()
		local available = Compose.cell(353)
		local w = worlds.new(function(UI, Host, engine)
			local fields: MatrixProps = { Name = "BoundedLongLabel", label = string.rep("Long label ", 12) }
			local props =
				require("../examples/facet-lab/src/matrix_width")(Compose, fields, available, true, engine.types, true)
			return Nodes.invoke(UI.Button, props)
		end)
		Verify.expect(w.get("BoundedLongLabel", "TextButton").TextTruncate):toBe(w.engine.types.Enum.TextTruncate.AtEnd)
		Verify.expect(w.get("BoundedLongLabel", "TextButton").Size.X.Offset):toBe(353)
		available:set(280)
		Verify.expect(w.get("BoundedLongLabel", "TextButton").Size.X.Offset):toBe(280)
		w.stop()
	end)

	case("Lab long label bounds use the cell width within a larger viewport", function()
		local available = Compose.cell(353)
		local w = worlds.new(function(UI, Host, engine)
			local fields: MatrixProps =
				{ Name = "CellLabel", label = string.rep("Long label ", 12), value = Compose.cell("Value") }
			local props = require("../examples/facet-lab/src/matrix_width")(
				Compose,
				fields,
				available,
				true,
				engine.types,
				true,
				200
			)
			return Nodes.invoke(UI.TextInput, props)
		end)
		Verify.expect(w.get("CellLabel", "Frame").Size.X.Offset):toBe(200)
		available:set(160)
		Verify.expect(w.get("CellLabel", "Frame").Size.X.Offset):toBe(160)
		w.stop()
	end)

	case("sweep fails a delivered Close that leaves its surface open", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		Verify.expect(sweep.dismissalResult(true, false)):toBe("faults")
		Verify.expect(sweep.dismissalResult(false, false)):toBe("unsupported")
		Verify.expect(sweep.dismissalResult(true, true)):toBe(nil)
		local reservedKeys = require("../src/ui/reserved_keys")
		local w = worlds.new(function(UI: FacetControls)
			return UI.Label { title = "Escape receiver" }
		end)
		local calls = 0
		local E = w.engine.types.Enum
		local keys: { Enum.ModifierKey } = { E.ModifierKey.Ctrl, E.ModifierKey.Alt, E.ModifierKey.Meta }
		local release = reservedKeys.add(w.input, keys, {
			keys = { Escape = true },
			priority = 2000,
			sink = true,
			gui = w.gui,
			enabled = function()
				return true
			end,
			press = function()
				calls += 1
			end,
			release = function() end,
		})
		local delivered = sweep.escapeInput(w.input, w.gui, keys, reservedKeys, function()
			Nodes.fire(w.input.InputBegan, { KeyCode = w.engine.types.Enum.KeyCode.Escape })
			Nodes.fire(w.input.InputEnded, { KeyCode = w.engine.types.Enum.KeyCode.Escape })
		end)
		Verify.expect(delivered):toBe(true)
		Verify.expect(calls):toBe(1)
		Verify.expect(sweep.dismissalResult(delivered, false)):toBe("faults")
		Verify.expect(sweep.escapeInput(w.input, w.gui, keys, reservedKeys, function() end)):toBe(false)
		release()
		w.stop()
	end)

	case("sweep drives Controls picker and checkbox input and verifies configuration", function()
		local sweep = require("../examples/facet-lab/src/lab_sweep")
		local selected: Facet.Value<string> = Compose.cell("first")
		local disabled: Facet.Value<boolean> = Compose.cell(false)
		local w = require("./lib/overlay_world").new(function(UI: FacetControls, Host: RobloxHost)
			local picker: Facet.SinglePickerSpec<string> = {
				Name = "Axis_style",
				label = "style",
				style = "menu",
				selected = selected,
				options = {
					typed<<FixtureNavigationTypes.PickerOption<string>>>({
						id = "first",
						value = "first",
						label = "First",
					}),
					typed<<FixtureNavigationTypes.PickerOption<string>>>({
						id = "second",
						value = "second",
						label = "Second",
					}),
				},
			}
			local toggle: Facet.ToggleCellProps = {
				Name = "State_disabled",
				label = "disabled",
				presentation = "checkbox",
				value = disabled,
			}
			return Host.Frame { UI.Picker(picker), UI.Toggle(toggle) }
		end)
		local calls = 0
		local function locate(name: string): GuiButton?
			local node = w.get(name, "GuiObject")
			if not node then
				return nil
			end
			return if node:IsA("GuiButton") then node else node:FindFirstChildWhichIsA("GuiButton", true)
		end
		local function press(node: GuiButton): boolean
			calls += 1
			Nodes.fire(w.get(node.Name, "TextButton").Activated)
			w.advance(1, 60)
			return true
		end
		local function report(): { [string]: string | boolean }
			return { style = selected:peek(), ["+disabled"] = disabled:peek() }
		end
		Verify.expect(sweep.controlInput("style=second", locate, press, report)):toBe("passed")
		Verify.expect(calls):toBe(2)
		Verify.expect(sweep.controlInput("+disabled", locate, press, report)):toBe("passed")
		Verify.expect(sweep.controlInput("-disabled", locate, press, report)):toBe("passed")
		Verify.expect(calls):toBe(4)
		press(assert(locate("Axis_style")))
		Verify.expect(locate("second") ~= nil):toBe(true)
		Verify.expect(sweep.controlInput("style=second", locate, function()
			return true
		end, function()
			return { style = "first" }
		end)):toBe("faults")
		Verify.expect(sweep.controlInput("style=second", locate, function()
			return false
		end, report)):toBe("unsupported")
		w.stop()
	end)
end
