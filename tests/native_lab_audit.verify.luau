--!strict
local exampleThemes = require("./lib/example_themes")
local Nodes = require("./lib/nodes")
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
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
	type Step = typeof(require("@repo/tools/typecheck/aliases").Step)
	type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")

	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local engineLib = require("./lib/native_engine")
	local Compose: ComposeModule = Facet.Compose
	local themes = Facet.themes
	local fs = require("@std/fs")
	local Lute = require("@verify/src/lute")

	local function loadSource(path: string, environment: unknown): unknown
		local result: unknown = Lute.chunk.load(
			fs.readFileToString(path),
			{ name = path, environment = environment :: { [string]: unknown } }
		)()
		return result
	end

	type CatalogPage = {
		cellWidth: number,
		axes: { { key: string, values: { unknown } } },
		states: { { name: string, props: { [string]: unknown } } },
		base: ({ [string]: unknown }) -> { [string]: unknown },
		make: (FacetControls, { [string]: unknown }, { [string]: unknown }?) -> Instance,
		valid: ({ [string]: unknown }) -> boolean,
	}
	local function catalogPages(environment: unknown): { [string]: CatalogPage }
		local catalog = loadSource("examples/facet-lab/src/catalog.luau", environment)
		return (catalog :: { PAGE_DATA: { [string]: CatalogPage } }).PAGE_DATA
	end

	local function package(name: string)
		if name == "neutral" then
			return themes.neutralPackage()
		end
		return exampleThemes.build(name, themes)
	end

	local function tall(node: GuiObject): number
		local floor = node:FindFirstChildWhichIsA("UISizeConstraint")
		return math.max(node.Size.Y.Offset, if floor then floor.MinSize.Y else 0)
	end

	local function tagged(root: ScreenGui, tag: string): { GuiObject }
		local found: { GuiObject } = {}
		for _, node in root:GetDescendants() do
			if node:IsA("GuiObject") and node:HasTag(tag) then
				table.insert(found, node)
			end
		end
		return found
	end

	local function sheetFor(theme: ThemePackage): (StyleSheet, () -> ())
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local stop, sheet = Nodes.mount(runtime, function()
			return themes.createStyleSheet(runtime, theme, { types = engine.types })
		end, engine.new("Folder"), "StyleSheet")
		return sheet, stop
	end

	local function rule(sheet: StyleSheet, selector: string): StyleRule?
		for _, child in sheet:GetChildren() do
			local node = Nodes.as(child, "StyleRule")
			if table.find(string.split(node.Selector, ", "), selector) ~= nil then
				return node
			end
		end
		return nil
	end

	type SheetDemo = (
		{
			UI: FacetControls,
			Compose: ComposeModule,
			cell: <T>(string, T) -> Facet.Value<T>,
		}
	) -> NavigationProps.SheetSpec

	type Bounded = { width: unknown?, label: unknown?, Size: unknown?, AutomaticSize: unknown? }
	type MatrixProps = {
		width: unknown?,
		label: unknown?,
		Size: unknown?,
		AutomaticSize: unknown?,
		[string]: unknown,
	}

	verifyHarness:suite("native lab audit: drag and drop", function()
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
						local demo =
							loadSource("examples/facet-lab/src/sheet_content_demo.luau", environment) :: SheetDemo
						local props = demo({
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
		verifyHarness:case("Travel rows use the theme surface and its changing readout wraps at each smoke width", {
			id = "native_lab_audit::native lab audit: drag and drop::Travel rows use the theme surface and its changing readout wraps at each smoke width",
			run = function()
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
							local loaded =
								loadSource("examples/facet-lab/src/zoom_travel_demo.luau", environment) :: Demo
							return Host.Frame {
								loaded.travel(UI, Host, Compose, "straight"),
								loaded.shuffle(UI, Host, Compose),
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
			end,
		})
		verifyHarness:case("Theme finish rows take the plate of a look theme and the panel finish without one", {
			id = "native_lab_audit::native lab audit: drag and drop::Theme finish rows take the plate of a look theme and the panel finish without one",
			run = function()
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
						local page = loadSource("examples/facet-lab/src/finish_page.luau", environment) :: Page
						return page.make(UI, { rows = rows }, {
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
					Verify.expect(
						Nodes.as(Nodes.as(row(), "Frame"):FindFirstChild("ChromeShadow"), "UIShadow").Offset.Y.Offset
					)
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
			end,
		})
		verifyHarness:case("mounts catalog controls at the smoke viewports", {
			id = "native_lab_audit::native lab audit: drag and drop::mounts catalog controls at the smoke viewports",
			run = function(context)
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
					local catalog =
						loadSource("examples/facet-lab/src/catalog.luau", environment) :: { PAGE_DATA: { [string]: Page } }
					local count = 0
					for id, data in catalog.PAGE_DATA do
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
								local constructor = ((UI) :: { [string]: (Props) -> Instance })[id]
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
								local node = if data.make then data.make(UI, props, c) else constructor(props)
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
					table.insert(
						rows,
						`{size[1]}x{size[2]}: {count} catalog control mounts; native text and layout unmeasured`
					)
				end
			end,
		})

		verifyHarness:case("matrix bounds intrinsic buttons without changing pure helper arguments", {
			id = "native_lab_audit::native lab audit: drag and drop::matrix bounds intrinsic buttons without changing pure helper arguments",
			run = function()
				local available = Compose.cell(353)
				local w = worlds.new(function(UI, Host, engine)
					local fields: MatrixProps = {
						Name = "LongMatrixButton",
						label = string.rep("Long label ", 12),
					}
					local props = require("../examples/facet-lab/src/matrix_width")(Compose, fields, available, true)
					local node = UI.Button(props :: never)
					require("../examples/facet-lab/src/matrix_limit")(
						Compose,
						Host,
						node,
						available,
						engine.types.Vector2
					)
					return node
				end)
				local limit = w.get("MatrixLimit", "UISizeConstraint")
				Verify.expect(limit.MaxSize.X):toBe(353)
				available:set(280)
				Verify.expect(limit.MaxSize.X):toBe(280)
				w.stop()
			end,
		})

		verifyHarness:case("Lab successful render clears only its prior refusal", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab successful render clears only its prior refusal",
			run = function()
				local render = require("../examples/facet-lab/src/render_result")
				local errors = { Picker = { playground = "old refusal", S1 = "other refusal" } }
				Verify.expect(render(errors, "Picker", "playground", function()
					return "mounted"
				end)):toBe("mounted")
				Verify.expect(errors.Picker.playground):toBe(nil)
				Verify.expect(errors.Picker.S1):toBe("other refusal")
			end,
		})
		verifyHarness:case("Lab Reset remounts control local state", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab Reset remounts control local state",
			run = function()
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
			end,
		})

		verifyHarness:case("LevelPicker disables custom glyph state for bar segments", {
			id = "native_lab_audit::native lab audit: drag and drop::LevelPicker disables custom glyph state for bar segments",
			run = function()
				local data = catalogPages(engineLib.new().types).LevelPicker
				Verify.expect(data.valid({ segment = "bar", glyphs = { filled = "●", empty = "○" } })):toBe(false)
				Verify.expect(data.valid({ segment = "glyph", glyphs = { filled = "●", empty = "○" } })):toBe(true)
			end,
		})

		verifyHarness:case("Lab long label preview gives text a bounded native width", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab long label preview gives text a bounded native width",
			run = function()
				local available = Compose.cell(353)
				local w = worlds.new(function(UI, Host, engine)
					local fields: MatrixProps = { Name = "BoundedLongLabel", label = string.rep("Long label ", 12) }
					local props = require("../examples/facet-lab/src/matrix_width")(
						Compose,
						fields,
						available,
						true,
						engine.types,
						true
					)
					return UI.Button(props :: never)
				end)
				Verify.expect(w.get("BoundedLongLabel", "TextButton").TextTruncate)
					:toBe(w.engine.types.Enum.TextTruncate.AtEnd)
				Verify.expect(w.get("BoundedLongLabel", "TextButton").Size.X.Offset):toBe(353)
				available:set(280)
				Verify.expect(w.get("BoundedLongLabel", "TextButton").Size.X.Offset):toBe(280)
				w.stop()
			end,
		})

		verifyHarness:case("Lab long label bounds use the cell width within a larger viewport", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab long label bounds use the cell width within a larger viewport",
			run = function()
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
					return UI.TextInput(props :: never)
				end)
				Verify.expect(w.get("CellLabel", "Frame").Size.X.Offset):toBe(200)
				available:set(160)
				Verify.expect(w.get("CellLabel", "Frame").Size.X.Offset):toBe(160)
				w.stop()
			end,
		})

		verifyHarness:case("sweep fails a delivered Close that leaves its surface open", {
			id = "native_lab_audit::native lab audit: drag and drop::sweep fails a delivered Close that leaves its surface open",
			run = function()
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
			end,
		})

		verifyHarness:case("sweep drives Controls picker and checkbox input and verifies configuration", {
			id = "native_lab_audit::native lab audit: drag and drop::sweep drives Controls picker and checkbox input and verifies configuration",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local selected: Facet.Value<string> = Compose.cell("first")
				local disabled: Facet.Value<boolean> = Compose.cell(false)
				local w = require("./lib/overlay_world").new(function(UI: FacetControls, Host: RobloxHost)
					local picker: Facet.SinglePickerSpec<string> = {
						Name = "Axis_style",
						label = "style",
						style = "menu" :: "menu",
						selected = selected,
						options = {
							{ id = "first", value = "first", label = "First" } :: FixtureNavigationTypes.PickerOption<string>,
							{ id = "second", value = "second", label = "Second" } :: FixtureNavigationTypes.PickerOption<string>,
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
			end,
		})

		verifyHarness:case("Lab sweep restores options and detects reset and stale focus faults", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep restores options and detects reset and stale focus faults",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				Verify.expect(sweep.options({
					axes = { { key = "style", values = { "first", "second" } } },
					states = { { name = "disabled" }, { name = "matrix", matrixOnly = true } },
				})):toEqual({ "style=first", "style=second", "style=first", "+disabled", "-disabled" })
				local engine = engineLib.new()
				local screen = engine.new("ScreenGui")
				local root = engine.new("Frame")
				root.Parent = screen
				local button = engine.new("TextButton")
				button.Parent = root
				button.Text = "Before"
				local before = sweep.snapshot(root)
				engine.environment.poke(button, "AbsolutePosition", engine.types.Vector2.new(200, 500))
				Verify.expect(sweep.same(before, sweep.snapshot(root))):toBe(true)
				button.Text = "After"
				Verify.expect(sweep.same(before, sweep.snapshot(root))):toBe(false)
				Verify.expect(sweep.detached(button, screen)):toBe(false)
				button.Parent = nil
				Verify.expect(sweep.detached(button, screen)):toBe(true)
				Verify.expect(sweep.same(before, sweep.snapshot(root))):toBe(false)
			end,
		})

		verifyHarness:case("Lab sweep records engine parent conflicts without treating every warning as a fault", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep records engine parent conflicts without treating every warning as a fault",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				Verify.expect(
					sweep.engineFault(
						"Something unexpectedly tried to set the parent of Slide to Fade while trying to set the parent of Slide. Current parent is Picker.",
						"MessageWarning"
					)
				):toBe(true)
				Verify.expect(sweep.engineFault("Asset request was retried", "MessageWarning")):toBe(false)
				Verify.expect(sweep.engineFault("An input callback failed", "MessageError")):toBe(true)
			end,
		})

		verifyHarness:case("Lab sweep finds a dialog cancel command by role instead of its translated label", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep finds a dialog cancel command by role instead of its translated label",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local w = worlds.new(function(UI)
					return UI.Button { Name = "KeepLobby", label = "Stay", role = "cancel" :: "cancel" }
				end)
				Verify.expect(sweep.dismissCommand(w.get("KeepLobby", "TextButton"))):toBe(true)
				w.get("KeepLobby", "TextButton"):RemoveTag("facet-role-cancel")
				Verify.expect(sweep.dismissCommand(w.get("KeepLobby", "TextButton"))):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("Lab sweep includes editing and helper sections outside the standard matrix", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep includes editing and helper sections outside the standard matrix",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local page = engine.new("ScrollingFrame")
				for _, name in { "Header", "Controls", "Content", "Playground", "Editing", "Helper_Label", "States" } do
					local child = engine.new("Frame")
					child.Name = name
					child.Parent = page
				end
				Verify.expect(sweep.sections(page)):toEqual({ "Playground", "Editing", "Helper_Label", "States" })
			end,
		})

		verifyHarness:case("Lab sweep keeps a finite inventory when an interaction adds a new row", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep keeps a finite inventory when an interaction adds a new row",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local page = engine.new("ScrollingFrame")
				local group = engine.new("Frame")
				group.Name = "States"
				group.Parent = page
				local button = engine.new("TextButton")
				button.Name = "Copy"
				button.Parent = group
				local inventory = sweep.inventory(group, page)
				local copy = engine.new("TextButton")
				copy.Name = "NewCopy"
				copy.Parent = group
				Verify.expect(inventory["States[1].Copy[1]"]):toBe(true)
				Verify.expect(inventory["States[1].NewCopy[1]"]):toBe(nil)
				Verify.expect(sweep.inventory(group, page)["States[1].NewCopy[1]"]):toBe(true)
			end,
		})

		verifyHarness:case("Lab sweep keeps commands outside a virtual collection in the section pass", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep keeps commands outside a virtual collection in the section pass",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local page = engine.new("Frame")
				local group = engine.new("Frame")
				group.Name, group.Parent = "Playground", page
				local add = engine.new("TextButton")
				add.Name, add.Parent = "Add", group
				local collection = engine.new("ScrollingFrame")
				collection.Name, collection.Parent = "Rows", group
				collection:AddTag("facet-collection")
				local row = engine.new("TextButton")
				row.Name, row.Parent = "Row", collection
				local inventory = sweep.inventory(group, page, false, true)
				Verify.expect(inventory["Playground[1].Add[1]"]):toBe(true)
				Verify.expect(inventory["Playground[1].Rows[1].Row[1]"]):toBe(nil)
				Verify.expect(sweep.inventory(collection, page)["Playground[1].Rows[1].Row[1]"]):toBe(true)
			end,
		})

		verifyHarness:case("Lab sweep distinguishes controls with the same native name", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep distinguishes controls with the same native name",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local page = engine.new("ScrollingFrame")
				local group = engine.new("Frame")
				group.Parent = page
				for _ = 1, 2 do
					local button = engine.new("TextButton")
					button.Name = "Action"
					button.Parent = group
				end
				local count = 0
				for _ in sweep.inventory(group, page) do
					count += 1
				end
				Verify.expect(count):toBe(2)
			end,
		})

		verifyHarness:case("Lab sweep bounds virtual targets to three native scroll windows", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep bounds virtual targets to three native scroll windows",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local scroll = engine.new("ScrollingFrame")
				engine.environment.poke(scroll, "AbsoluteCanvasSize", engine.types.Vector2.new(900, 1200))
				engine.environment.poke(scroll, "AbsoluteWindowSize", engine.types.Vector2.new(300, 200))
				local positions = sweep.scrollStops(scroll)
				Verify.expect(#positions):toBe(3)
				Verify.expect(positions[1]):toEqual({ x = 0, y = 0 })
				Verify.expect(positions[2]):toEqual({ x = 300, y = 500 })
				Verify.expect(positions[3]):toEqual({ x = 600, y = 1000 })
				engine.environment.poke(scroll, "AbsoluteCanvasSize", engine.types.Vector2.new(20, 40))
				Verify.expect(#sweep.scrollStops(scroll)):toBe(1)
			end,
		})

		verifyHarness:case("Lab sweep does not activate a preparing presentation or its drag detector", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab sweep does not activate a preparing presentation or its drag detector",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local page = engine.new("Frame")
				local group = engine.new("CanvasGroup")
				engine.environment.poke(page, "AbsoluteSize", engine.types.Vector2.new(100, 100))
				engine.environment.poke(group, "AbsoluteSize", engine.types.Vector2.new(100, 100))
				group.Parent = page
				local button = engine.new("TextButton")
				engine.environment.poke(button, "AbsoluteSize", engine.types.Vector2.new(20, 20))
				button.Parent = group
				local detector = engine.new("UIDragDetector")
				detector.Parent = button
				group.GroupTransparency = 1
				Verify.expect(sweep.targetVisible(button)):toBe(false)
				Verify.expect(sweep.targetVisible(detector)):toBe(false)
				group.GroupTransparency = 0
				Verify.expect(sweep.targetVisible(button)):toBe(true)
				Verify.expect(sweep.targetVisible(detector)):toBe(true)
			end,
		})

		verifyHarness:case("sweep reveals offscreen ordinary cells but bounds virtual window visits", {
			id = "native_lab_audit::native lab audit: drag and drop::sweep reveals offscreen ordinary cells but bounds virtual window visits",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local clip = engine.new("ScrollingFrame")
				clip.ClipsDescendants = true
				engine.environment.poke(clip, "AbsolutePosition", engine.types.Vector2.zero)
				engine.environment.poke(clip, "AbsoluteSize", engine.types.Vector2.new(300, 200))
				local button = engine.new("TextButton")
				button.Parent = clip
				engine.environment.poke(button, "AbsolutePosition", engine.types.Vector2.new(20, 300))
				engine.environment.poke(button, "AbsoluteSize", engine.types.Vector2.new(80, 40))
				Verify.expect(sweep.targetVisible(button)):toBe(false)
				Verify.expect(sweep.targetVisible(button, true)):toBe(true)
				local preparing = engine.new("CanvasGroup")
				preparing.Parent = clip
				preparing.GroupTransparency = 1
				button.Parent = preparing
				Verify.expect(sweep.targetVisible(button, true)):toBe(false)
			end,
		})

		verifyHarness:case("sweep Reset differences identify changed structural rows", {
			id = "native_lab_audit::native lab audit: drag and drop::sweep Reset differences identify changed structural rows",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				Verify.expect(sweep.difference({ "A|old", "B|same" }, { "A|new", "B|same" })):toEqual({
					"before: A|old",
					"after: A|new",
				})
				Verify.expect(sweep.difference({ "B|same" }, { "B|same" })):toEqual({})
			end,
		})

		verifyHarness:case("sweep reads native destination failures even when the Lab error map is empty", {
			id = "native_lab_audit::native lab audit: drag and drop::sweep reads native destination failures even when the Lab error map is empty",
			run = function()
				local sweep = require("../examples/facet-lab/src/lab_sweep")
				local engine = engineLib.new()
				local root = engine.new("Frame")
				root:SetAttribute("FacetError", "destination mount failed")
				Verify.expect(sweep.failure(root)):toBe("destination mount failed")
				root:SetAttribute("FacetError", nil)
				Verify.expect(sweep.failure(root)):toBe(nil)
				local label = engine.new("TextLabel")
				label.Name = "DestinationError"
				label.Text = "This page could not be displayed."
				Verify.expect(sweep.failure(label)):toBe(label.Text)
				label.Name = "OrdinaryLabel"
				label.Text = "Track loaded"
				Verify.expect(sweep.failure(label)):toBe(nil)
			end,
		})

		verifyHarness:case("Lab Screen body rows wrap inside the scroll window", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab Screen body rows wrap inside the scroll window",
			run = function()
				local w = worlds.new(function(UI, Host, engine)
					local data = catalogPages(engine.types).Screen
					return data.make(UI, {}, { Compose = Compose })
				end)
				local rows = 0
				for _, node in w.screen:GetDescendants() do
					if node:IsA("TextLabel") and string.find(node.Text, "Body row", 1, true) then
						rows += 1
						Verify.expect(node.TextWrapped):toBe(true)
						Verify.expect(node.Size.X.Scale):toBe(1)
						Verify.expect(node.AutomaticSize):toBe(w.engine.types.Enum.AutomaticSize.Y)
					end
				end
				Verify.expect(rows):toBe(8)
				w.stop()
			end,
		})

		verifyHarness:case("Lab pinned AdaptiveStack keeps all four commands in a native scroll window", {
			id = "native_lab_audit::native lab audit: drag and drop::Lab pinned AdaptiveStack keeps all four commands in a native scroll window",
			run = function()
				local w = worlds.new(function(UI, Host, engine)
					local data = catalogPages(engine.types).AdaptiveStack
					local props = data.base({ UI = UI })
					props.axis = "x"
					props.width = 240
					return data.make(UI, props)
				end)
				local root = assert(w.screen:FindFirstChildWhichIsA("ScrollingFrame", true))
				Verify.expect(root:IsA("ScrollingFrame")):toBe(true)
				Verify.expect(root.ScrollingDirection):toBe(w.engine.types.Enum.ScrollingDirection.X)
				Verify.expect(root.ClipsDescendants):toBe(true)
				local labels = {}
				for _, node in root:GetDescendants() do
					if node:IsA("TextButton") then
						table.insert(labels, node.Text)
					end
				end
				Verify.expect(labels):toEqual({ "Start race", "Garage", "Leaderboard", "Settings" })
				w.stop()
			end,
		})

		verifyHarness:case("pure helper output fills its declared cell without changing decision arguments", {
			id = "native_lab_audit::native lab audit: drag and drop::pure helper output fills its declared cell without changing decision arguments",
			run = function()
				local w = worlds.new(function(UI, Host, engine)
					local data = catalogPages(engine.types)
					local nodes: { TextLabel } = {}
					for _, id in { "adaptive", "civilDate" } do
						Verify.expect(data[id].cellWidth):toBe(360)
						local node = Nodes.as(data[id].make(UI, { width = 700 }, { Facet = Facet }), "TextLabel")
						Verify.expect(node.Size.X.Scale):toBe(1)
						Verify.expect(node.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
						table.insert(nodes, node)
					end
					Verify.expect(nodes[1].Text):toContain("sizeClass(700) = regular")
					return UI.VStack { width = 360, table.unpack(nodes) }
				end)
				w.stop()
			end,
		})

		verifyHarness:case("pure adaptive matrix decisions keep numeric arguments", {
			id = "native_lab_audit::native lab audit: drag and drop::pure adaptive matrix decisions keep numeric arguments",
			run = function()
				local fields: Bounded = { width = 360 }
				local bounded =
					require("../examples/facet-lab/src/matrix_width")(Compose, fields, Compose.cell(300), false)
				Verify.expect(bounded.width):toBe(360)
				Verify.expect(Facet.adaptive.sizeClass(assert(tonumber(bounded.width)))):toBe("compact")
			end,
		})

		verifyHarness:case("fixed width matrix controls use the offered phone width", {
			id = "native_lab_audit::native lab audit: drag and drop::fixed width matrix controls use the offered phone width",
			run = function()
				local available = Compose.cell(353)
				local w = worlds.new(function(UI)
					local fields: MatrixProps = { Name = "FixedMatrixControl", width = 460, maxWidth = 280 }
					local props = require("../examples/facet-lab/src/matrix_width")(Compose, fields, available)
					return UI.AdaptiveStack(props :: never)
				end)
				local node = w.get("FixedMatrixControl", "Frame")
				Verify.expect(node.Size.X.Offset):toBe(353)
				available:set(807)
				Verify.expect(node.Size.X.Offset):toBe(460)
				Verify.expect(assert(node:FindFirstChildWhichIsA("UISizeConstraint")).MaxSize.X):toBe(280)
				w.stop()
			end,
		})

		verifyHarness:case("audit checks text only inside its visible clipping window", {
			id = "native_lab_audit::native lab audit: drag and drop::audit checks text only inside its visible clipping window",
			run = function()
				local visible = require("../examples/facet-lab/src/audit_visible")
				local engine = engineLib.new()
				local screen = engine.new("ScreenGui")
				local clip = engine.new("ScrollingFrame")
				clip.Parent = screen
				clip.ClipsDescendants = true
				engine.environment.poke(clip, "AbsolutePosition", engine.types.Vector2.new(0, 0))
				engine.environment.poke(clip, "AbsoluteSize", engine.types.Vector2.new(300, 200))
				local label = engine.new("TextLabel")
				label.Parent = clip
				engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(100, 20))
				engine.environment.poke(label, "AbsolutePosition", engine.types.Vector2.new(20, 220))
				Verify.expect(visible(label)):toBe(false)
				engine.environment.poke(label, "AbsolutePosition", engine.types.Vector2.new(20, 190))
				Verify.expect(visible(label)):toBe(true)
				engine.environment.poke(label, "AbsoluteSize", engine.types.Vector2.new(0, 20))
				Verify.expect(visible(label)):toBe(true)
				screen.Enabled = false
				Verify.expect(visible(label)):toBe(false)
			end,
		})

		verifyHarness:case("AdaptiveStack matrix cells contain the fixed width variants", {
			id = "native_lab_audit::native lab audit: drag and drop::AdaptiveStack matrix cells contain the fixed width variants",
			run = function()
				local engine = engineLib.new()
				local catalog = catalogPages(engine.types)
				local data = catalog.AdaptiveStack
				for _, axis in data.axes do
					if axis.key == "width" then
						for _, width in axis.values do
							if type(width) == "number" then
								Verify.expect(data.cellWidth >= width):toBe(true)
							end
						end
					end
				end
			end,
		})

		verifyHarness:case("matrix pages display with native Vector2 viewport facts", {
			id = "native_lab_audit::native lab audit: drag and drop::matrix pages display with native Vector2 viewport facts",
			run = function()
				local available: Facet.Value<number> = Compose.cell(0)
				local w = worlds.new(function(UI, Host, engine)
					return require("../examples/facet-lab/src/matrix_row")(UI, Compose, {
						Name = "Cells",
						width = "fill",
						wrap = true,
						Host.TextLabel { Text = "DefaultButton", Size = engine.types.UDim2.fromOffset(200, 44) },
					}, available)
				end)
				local row = w.get("Cells", "Frame")
				w.resize(row, 560, 200)
				Verify.expect(available:peek()):toBe(560)
				w.resize(row, 340, 400)
				Verify.expect(available:peek()):toBe(340)
				w.stop()
			end,
		})

		verifyHarness:case("Sheet lab keeps a Close command when interactive dismissal is disabled", {
			id = "native_lab_audit::native lab audit: drag and drop::Sheet lab keeps a Close command when interactive dismissal is disabled",
			run = function()
				local engine = engineLib.new()
				local catalog = catalogPages(engine.types)
				local data = catalog.Sheet
				local spec = data.base({
					cell = function(_, value)
						return Compose.cell(value)
					end,
				})
				for _, state in data.states do
					if state.name == "no interactive dismiss" then
						for key, value in state.props do
							spec[key] = value
						end
					end
				end
				Verify.expect(spec.interactiveDismissDisabled):toBe(true)
				Verify.expect(spec.closeButton):toBe(true)
			end,
		})

		verifyHarness:case("loads the canvas without mesh APIs and supports touch apply undo and reset", {
			id = "native_lab_audit::native lab audit: drag and drop::loads the canvas without mesh APIs and supports touch apply undo and reset",
			run = function()
				local engine = engineLib.new()
				local runtime = Facet.Roblox.createRuntime(engine)
				local Host = Facet.host(runtime)
				local world = engine.new("Folder")
				local screen = engine.new("ScreenGui")
				local input = engine.new("UserInputService")
				engine.environment.poke(FixtureRoblox.assertInstance(input), "TouchEnabled", true)
				engine.environment.poke(FixtureRoblox.assertInstance(input), "KeyboardEnabled", false)
				engine.environment.poke(FixtureRoblox.assertInstance(input), "GamepadEnabled", false)
				engine.environment.poke(input, "PreferredInput", engine.types.Enum.PreferredInput.Touch)
				engine.environment.fakeOn(input, "GetFocusedTextBox", function()
					return nil
				end)
				engine.environment.fakeOn(input, "IsKeyDown", function()
					return false
				end)
				local UI = Facet.controls(runtime, {
					types = engine.types,
					inputParent = screen,
					userInputService = input,
					services = { UserInputService = input },
					motionLevel = "none",
				})
				local demo = require("../examples/facet-lab/src/drag_drop_demo")
				local stop, node = Nodes.mount(runtime, function()
					return demo({
						UI = UI,
						Host = Host,
						Compose = Compose,
						runtime = runtime,
						types = engine.types,
						worldTarget = world,
					})
				end, screen, "Frame")
				local grid = Nodes.as(node:FindFirstChild("AppearanceAssets", true), "ScrollingFrame")
				engine.environment.poke(grid, "AbsoluteWindowSize", engine.types.Vector2.new(480, 120))
				local canvas = Nodes.as(world:FindFirstChild("ImageCanvas", true), "Part")
				Verify.expect(canvas:IsA("Part")):toBe(true)
				Verify.expect(canvas:FindFirstChildWhichIsA("Decal") ~= nil):toBe(true)
				local function apply(id: string)
					local tap = {
						UserInputType = engine.types.Enum.UserInputType.Touch,
						UserInputState = engine.types.Enum.UserInputState.Begin,
					}
					Nodes.fire(
						Nodes.as(
							Nodes.as(node:FindFirstChild(id, true), "Frame"):FindFirstChild("RowHit", true),
							"TextButton"
						).Activated,
						tap,
						1
					)
					local choice = Nodes.as(node:FindFirstChild("ChooseCanvas", true), "TextButton")
					Verify.expect(choice.Visible):toBe(true)
					Nodes.fire(choice.InputBegan, tap)
				end
				apply("portrait")
				for _, decal in canvas:GetChildren() do
					if decal:IsA("Decal") then
						Verify.expect(decal.Texture):toBe("rbxassetid://75342910516929")
					end
				end
				Nodes.fire(Nodes.as(node:FindFirstChild("UndoAppearance", true), "TextButton").Activated)
				Verify.expect(assert(canvas:FindFirstChildWhichIsA("Decal")).Texture):toBe("")
				engine.heartbeat:Fire(1)
				apply("Red")
				Verify.expect(canvas.Color):toBe(engine.types.Color3.fromRGB(245, 92, 97))
				Nodes.fire(Nodes.as(node:FindFirstChild("ResetAppearance", true), "TextButton").Activated)
				Verify.expect(canvas.Color):toBe(engine.types.Color3.fromRGB(180, 180, 180))
				stop()
				Verify.expect(#world:GetChildren()):toBe(0)
				runtime:dispose()
			end,
		})
	end)

	verifyHarness:suite("native lab audit: menu submenu rows", function()
		verifyHarness:case("a submenu row shows its chevron beside a shortcut row, and the shortcut row shows none", {
			id = "native_lab_audit::native lab audit: menu submenu rows::a submenu row shows its chevron beside a shortcut row, and the shortcut row shows none",
			run = function()
				local opened: Facet.Value<boolean> = Compose.cell(false)
				local w = worlds.new(function(UI: FacetControls)
					local copy: Facet.MenuCommand =
						{ id = "copy", label = "Copy", shortcutLabel = "Ctrl+C", onSelect = function() end }
					local mail: Facet.MenuCommand = { id = "mail", label = "Mail", onSelect = function() end }
					local share: FixtureNavigationTypes.MenuSubmenu<string> =
						{ id = "share", label = "Share", children = { mail } }
					local spec: Facet.MenuSpec<string> = { isPresented = opened, items = { copy, share } }
					return UI.Menu(spec)
				end)
				opened:set(true)
				local share, copy = w.get("share", "TextButton"), w.get("copy", "TextButton")
				Verify.expect(share ~= nil and copy ~= nil):toBe(true)
				Verify.expect(w.get("TrailingIcon", "ImageLabel", share) ~= nil):toBe(true)
				Verify.expect((w.find("TrailingIcon", copy))):toBe(nil)
				Verify.expect(#w.all("TrailingIcon", "GuiObject", w.screen)):toBe(1)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native lab audit: Slider rung thumb and track floor", function()
		local function cell(
			axis: "x" | "y",
			size: ("xsmall" | "compact" | "regular" | "large")?
		): (worlds.World, number)
			local w = worlds.new(function(UI: FacetControls, Host: RobloxHost, engine)
				return Host.Frame {
					Name = "Cell",
					AutomaticSize = engine.types.Enum.AutomaticSize.XY,
					UI.Slider "Vol" {
						label = "Vol",
						value = Compose.cell(50),
						min = 0,
						max = 100,
						axis = axis,
						controlSize = size,
						onChange = function() end,
					},
				}
			end)
			local thumbs = tagged(w.screen, "facet-slider-thumb")
			Verify.expect(#thumbs >= 1):toBe(true)
			return w, thumbs[1].Size.X.Offset
		end
		for _, axis in { "x", "y" } do
			verifyHarness:case(`axis {axis}: the track keeps one target of travel in a hugging cell`, {
				id = "native_lab_audit::"
					.. "native lab audit: Slider rung thumb and track floor"
					.. "::"
					.. `axis {axis}: the track keeps one target of travel in a hugging cell`,
				run = function()
					local w = cell(axis :: "x" | "y", nil)
					local floor = assert(w.get("Track", "Frame"):FindFirstChildWhichIsA("UISizeConstraint"))
					Verify.expect(floor ~= nil):toBe(true)
					Verify.expect(if axis == "y" then floor.MinSize.Y else floor.MinSize.X):toBe(44)
					w.stop()
				end,
			})
		end
		verifyHarness:case("compact and large thumbs differ, and regular is the theme's thumb", {
			id = "native_lab_audit::native lab audit: Slider rung thumb and track floor::compact and large thumbs differ, and regular is the theme's thumb",
			run = function()
				local sizes: { [string]: number } = {}
				for _, rung in { "compact", "regular", "large", "none" } :: { "compact" | "large" | "none" | "regular" } do
					local w, size =
						cell("y", if rung == "none" then nil else rung :: "xsmall" | "compact" | "regular" | "large")
					sizes[rung] = size
					w.stop()
				end
				Verify.expect(sizes.compact < sizes.regular and sizes.regular < sizes.large):toBe(true)
				Verify.expect(sizes.regular):toBe(sizes.none)
			end,
		})
	end)

	verifyHarness:suite("native lab audit: ProgressView rungs", function()
		verifyHarness:case(
			"a bar spends its rung on track thickness: small rungs thin, regular and large the theme track",
			{
				id = "native_lab_audit::native lab audit: ProgressView rungs::a bar spends its rung on track thickness: small rungs thin, regular and large the theme track",
				run = function()
					for rung, px in
						{ xsmall = 4, compact = 4, regular = 6, large = 6, none = 6 } :: { [string]: number }
					do
						local w = worlds.new(function(UI: FacetControls)
							return UI.ProgressView "P" {
								value = 0.5,
								controlSize = if rung == "none"
									then nil
									else rung :: "xsmall" | "compact" | "regular" | "large",
							}
						end)
						Verify.expect(`{rung}={w.get("Track", "Frame").Size.Y.Offset}`):toBe(`{rung}={px}`)
						w.stop()
					end
				end,
			}
		)
		verifyHarness:case("a large ring shows its value in the gauge", {
			id = "native_lab_audit::native lab audit: ProgressView rungs::a large ring shows its value in the gauge",
			run = function()
				local w = worlds.new(function(UI: FacetControls)
					return UI.ProgressView "P" {
						value = 0.65,
						presentation = "circular" :: "circular",
						showValue = true,
						controlSize = "large" :: "large",
						format = function(value: number): string
							return tostring(value)
						end,
					}
				end)
				local value = w.get("Value", "TextLabel", w.get("Gauge", "Frame"))
				Verify.expect(value ~= nil):toBe(true)
				Verify.expect(value.Text):toBe("0.65")
				w.stop()
			end,
		})
		verifyHarness:case("refuses a bar rung with a thickness", {
			id = "native_lab_audit::native lab audit: ProgressView rungs::refuses a bar rung with a thickness",
			run = function()
				local ok, err = pcall(function()
					worlds.new(function(UI: FacetControls)
						return UI.ProgressView "P" {
							value = 0.5,
							controlSize = "compact" :: "compact",
							thickness = 8,
						}
					end)
				end)
				Verify.expect(ok):toBe(false)
				Verify.expect(string.find(tostring(err), "not both", 1, true) ~= nil):toBe(true)
				for _, spec in
					{
						{
							presentation = "circular" :: "circular",
							value = 0.5,
							diameter = 64,
							controlSize = "regular" :: "regular",
						},
						{ presentation = "spinner" :: "spinner", controlSize = "huge" :: "huge" },
						{ value = 0.5, endLabel = 7 },
						{ value = 0.5, endLabel = Compose.cell(7) },
					} :: { { [string]: unknown } }
				do
					Verify.expect(worlds.mountError(function(UI: FacetControls)
						return UI.ProgressView(spec :: never, "P")
					end) ~= nil):toBe(true)
				end
				Verify.expect((worlds.mountError(function(UI: FacetControls)
					return UI.ProgressView "P" { value = 0.5, endLabel = "Done" }
				end))):toBeNil()
			end,
		})
	end)

	verifyHarness:suite("native lab audit: Vote and one rung plate height", function()
		verifyHarness:case("a readOnly vote keeps the interactive strip's rung height", {
			id = "native_lab_audit::native lab audit: Vote and one rung plate height::a readOnly vote keeps the interactive strip's rung height",
			run = function()
				local heights: { [string]: number } = {}
				for _, readOnly in { false, true } do
					for _, rung in { "compact", "large" } :: { "compact" | "large" } do
						local w = worlds.new(function(UI: FacetControls)
							return UI.Vote "V" {
								value = "up" :: "up",
								readOnly = readOnly,
								controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
								onChange = function() end,
							}
						end)
						heights[`{readOnly}/{rung}`] = tall(w.get("Opt1", "GuiObject", w.get("V", "Frame")))
						w.stop()
					end
				end
				Verify.expect(heights["true/compact"]):toBe(heights["false/compact"])
				Verify.expect(heights["true/large"]):toBe(heights["false/large"])
				Verify.expect(heights["true/compact"] < heights["true/large"]):toBe(true)
			end,
		})
		for _, name in
			{
				"neutral",
				"classic_desktop",
				"compact_pointer",
				"fantasy_ornate",
				"fantasy_parchment",
				"glossy_mobile",
				"glossy_touch",
				"pixel_quest",
				"scifi_hud",
			}
		do
			verifyHarness:case(`{name}: a Button, the segmented track and a checkbox land on one rung height`, {
				id = "native_lab_audit::"
					.. "native lab audit: Vote and one rung plate height"
					.. "::"
					.. `{name}: a Button, the segmented track and a checkbox land on one rung height`,
				run = function()
					local boxes: { number } = {}
					for _, rung in
						{ "xsmall", "compact", "regular", "large" } :: { "compact" | "large" | "regular" | "xsmall" }
					do
						local options = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } }
						local w = worlds.new(function(UI: FacetControls, Host: RobloxHost)
							return Host.Frame {
								Name = "Row",
								UI.Button "B" {
									label = "Settings",
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
								},
								UI.Picker "PM" {
									label = "Theme:",
									style = "menu" :: "menu",
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
									selected = Compose.cell("a"),
									options = options,
								},
								UI.Picker "PS" {
									style = "segmented" :: "segmented",
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
									selected = Compose.cell("a"),
									options = options,
								},
								UI.TextInput "TI" {
									value = Compose.cell("x"),
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
								},
								UI.Toggle "TK" {
									label = "Motion",
									presentation = "checkbox",
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
									value = Compose.cell(false),
								},
								UI.Toggle "TC" {
									label = "Reduced Motion",
									presentation = "checkbox",
									appearance = "plain",
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
									value = Compose.cell(false),
								},
								UI.Toggle "TS" {
									label = "Music",
									controlSize = rung :: "xsmall" | "compact" | "regular" | "large",
									value = Compose.cell(false),
								},
							}
						end, { theme = package(name) })
						local button = w.get("B", "TextButton").Size.Y.Offset
						Verify.expect(
							Nodes.as(w.get("PS", "ScrollingFrame"):FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.Y
						):toBe(button)
						Verify.expect(`{rung} {button > 0}`):toBe(`{rung} true`)
						local plated = {
							menu = w.get("Trigger", "TextButton", w.get("PM", "Frame")),
							segmented = w.get("PS", "ScrollingFrame"),
							field = w.get("Input", "Frame", w.get("TI", "Frame")),
							checkbox = w.get("TK", "TextButton"),
						}
						for key, node in plated :: { [string]: GuiObject } do
							Verify.expect(`{rung} {key} {node.Size.Y.Offset}`):toBe(`{rung} {key} {button}`)
						end
						for _, key in { "TC", "TS" } do
							Verify.expect(`{rung} {key} {w.get(key, "TextButton").Size.Y.Offset <= button}`)
								:toBe(`{rung} {key} true`)
						end
						local box = w.get("Indicator", "Frame", w.get("TC", "TextButton")).Size
						Verify.expect(`{rung} {box.X.Offset == box.Y.Offset and box.Y.Offset <= button}`)
							:toBe(`{rung} true`)
						table.insert(boxes, box.Y.Offset)
						w.stop()
					end
					Verify.expect(boxes[1] <= boxes[2] and boxes[2] <= boxes[3] and boxes[3] <= boxes[4]):toBe(true)
					Verify.expect(boxes[1] < boxes[4]):toBe(true)
				end,
			})
		end
	end)

	verifyHarness:suite("native lab audit: Toggle without a size", function()
		verifyHarness:case("an unsized switch and checkbox follow the theme's regular rung", {
			id = "native_lab_audit::native lab audit: Toggle without a size::an unsized switch and checkbox follow the theme's regular rung",
			run = function()
				for _, icon in { 20, 38 } do
					local themes = require("../src/ui/themes")(Compose)
					local source = themes.neutralPackage()
					source.metrics.controlSizes.regular.iconSize = icon
					local w = worlds.new(function(UI: FacetControls, Host: RobloxHost)
						return Host.Frame {
							UI.Toggle "TS" { label = "Music", value = Compose.cell(false) },
							UI.Toggle "TC" {
								label = "Motion",
								presentation = "checkbox",
								value = Compose.cell(false),
							},
						}
					end, { theme = assert((themes.define(source))) })
					local switch = w.get("Indicator", "Frame", w.get("TS", "TextButton")).Size
					local box = w.get("Indicator", "Frame", w.get("TC", "TextButton")).Size
					Verify.expect(switch.Y.Offset):toBe(icon + 4)
					Verify.expect(switch.X.Offset):toBe(math.round(38 * (icon + 4) / 24))
					Verify.expect(box.X.Offset):toBe(icon + 4)
					Verify.expect(box.Y.Offset):toBe(icon + 4)
					w.stop()
				end
			end,
		})
	end)

	verifyHarness:suite("native lab audit: Badge status mark", function()
		verifyHarness:case("the status mark has no page-colour ring and reads against the badge plate", {
			id = "native_lab_audit::native lab audit: Badge status mark::the status mark has no page-colour ring and reads against the badge plate",
			run = function()
				for _, name in { "neutral", "pixel_quest", "fantasy_ornate" } do
					for _, status in
						{ "warning", "error", "accent", "neutral" } :: { "accent" | "error" | "neutral" | "warning" }
					do
						local w = worlds.new(function(UI: FacetControls)
							return UI.Badge "B" {
								label = "Ready",
								appearance = "status" :: "status",
								status = status :: "accent" | "error" | "neutral" | "warning",
							}
						end, { theme = package(name) })
						Verify.expect(w.get("Status", "TextLabel") ~= nil):toBe(true)
						Verify.expect((w.find("Cutout"))):toBe(nil)
						Verify.expect(#tagged(w.screen, "facet-cutout")):toBe(0)
						w.stop()
					end
					local sheet, stop = sheetFor(package(name))
					local plate = styleProperties(assert(rule(sheet, ".facet-badge-status"))).BackgroundColor3
					for _, status in
						{ "warning", "error", "accent", "neutral" } :: { "accent" | "error" | "neutral" | "warning" }
					do
						local mark = styleProperties(assert(rule(sheet, ".facet-status-" .. status))).BackgroundColor3
						Verify.expect(`{name} {status} {mark == plate}`):toBe(`{name} {status} false`)
					end
					stop()
				end
			end,
		})
		verifyHarness:case("an unplated utility badge draws no status mark", {
			id = "native_lab_audit::native lab audit: Badge status mark::an unplated utility badge draws no status mark",
			run = function()
				local w = worlds.new(function(UI: FacetControls)
					return UI.Badge "B" {
						label = "Ready",
						appearance = "utility" :: "utility",
						status = "success" :: "success",
					}
				end)
				Verify.expect((w.find("Status"))):toBe(nil)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native lab audit: ShortcutHint keycap outline", function()
		verifyHarness:case("the keycap stroke is a theme metric: Neutral the hairline, 0 draws none", {
			id = "native_lab_audit::native lab audit: ShortcutHint keycap outline::the keycap stroke is a theme metric: Neutral the hairline, 0 draws none",
			run = function()
				local neutral = themes.neutralPackage()
				local sheet, stop = sheetFor(neutral)
				local stroke = styleProperties(assert(rule(sheet, ".facet-shortcut-hint::UIStroke")))
				Verify.expect(stroke.Thickness):toBe(neutral.metrics.strokes.hairline)
				stop()
				for thickness, expected in { [0] = false, [2] = true } :: { [number]: boolean } do
					local definition: Facet.ThemeDefinition = {
						base = themes.neutralPackage(),
						identity = {
							id = "soft",
							displayName = "Soft",
							schemaVersion = themes.SCHEMA,
							version = "1.0.0",
						},
						metrics = { controls = { shortcutHint = { capStroke = thickness, capGap = 2 } } },
					}
					local soft, report = themes.define(definition)
					assert(soft ~= nil, tostring(report.errors[1] and report.errors[1].message))
					local other, done = sheetFor(soft)
					local found = rule(other, ".facet-shortcut-hint::UIStroke")
					Verify.expect(found ~= nil):toBe(expected)
					if found then
						Verify.expect(found:GetProperties().Thickness):toBe(thickness)
					end
					done()
				end
			end,
		})
	end)

	verifyHarness:suite("native lab audit: StepIndicator rung marker", function()
		verifyHarness:case("the rung sizes the step marker, and regular is the theme's medium icon", {
			id = "native_lab_audit::native lab audit: StepIndicator rung marker::the rung sizes the step marker, and regular is the theme's medium icon",
			run = function()
				local sizes: { [string]: number } = {}
				for _, rung in { "compact", "regular", "large", "none" } :: { "compact" | "large" | "none" | "regular" } do
					local w = worlds.new(function(UI: FacetControls)
						local steps: { Step } = {
							{ id = "cart", label = "Cart" },
							{ id = "pay", label = "Pay" },
							{ id = "ship", label = "Ship" },
						}
						return UI.StepIndicator "S" {
							steps = steps,
							current = "ship",
							controlSize = if rung == "none"
								then nil
								else rung :: "xsmall" | "compact" | "regular" | "large",
						}
					end)
					sizes[rung] = w.get("Cue", "Frame").Size.Y.Offset
					w.stop()
				end
				Verify.expect(sizes.compact <= sizes.regular and sizes.regular < sizes.large):toBe(true)
				Verify.expect(sizes.regular):toBe(sizes.none)
			end,
		})
	end)

	verifyHarness:suite("native lab audit: Notice plate carve", function()
		verifyHarness:case("an art theme's panel carve pads the standard plate; emphasis keeps the plain inset", {
			id = "native_lab_audit::native lab audit: Notice plate carve::an art theme's panel carve pads the standard plate; emphasis keeps the plain inset",
			run = function()
				for _, name in { "neutral", "pixel_quest", "fantasy_ornate", "glossy_mobile" } do
					local theme = package(name)
					local panel = if theme.chrome then theme.chrome.panel else nil
					local carve: { left: number?, top: number? } = if panel and panel.contentInsets
						then panel.contentInsets
						else {}
					for _, appearance in { "standard", "emphasis" } :: { "emphasis" | "standard" } do
						local w = worlds.new(function(UI: FacetControls)
							local actions: { OverlayAction } = {
								{ id = "Install", label = "Install", onActivate = function() end },
							}
							return UI.Notice "Conn" {
								title = "Update available",
								message = "A new track pack is ready.",
								appearance = appearance :: "emphasis" | "standard",
								actions = actions,
								onDismiss = function() end,
							}
						end, { theme = theme })
						local root = w.get("Conn", "Frame")
						local padding = assert(root:FindFirstChildWhichIsA("UIPadding"))
						local want = if appearance == "emphasis" then 8 else math.max(8, carve.left or 0)
						Verify.expect(`{name} {appearance} {padding.PaddingLeft.Offset}`)
							:toBe(`{name} {appearance} {want}`)
						local top = if appearance == "emphasis" then 8 else math.max(8, carve.top or 0)
						Verify.expect(`{name} {appearance} {padding.PaddingTop.Offset}`)
							:toBe(`{name} {appearance} {top}`)
						local title = w.get("Title", "TextLabel", root)
						Verify.expect(title.TextWrapped):toBe(true)
						w.stop()
					end
				end
			end,
		})
	end)
end
