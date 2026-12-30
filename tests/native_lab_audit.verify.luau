--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local styleProperties = require("./lib/style_properties")

return function(verifyHarness: Verify.Harness)
	type Step = typeof(require("@repo/tools/typecheck/aliases").Step)
	type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_lab_audit_fixtures").Compose
	local themes = require("./native_lab_audit_fixtures").themes
	local package = require("./native_lab_audit_fixtures").package
	local tall = require("./native_lab_audit_fixtures").tall
	local tagged = require("./native_lab_audit_fixtures").tagged
	local sheetFor = require("./native_lab_audit_fixtures").sheetFor
	local rule = require("./native_lab_audit_fixtures").rule

	verifyHarness:suite("native lab audit: drag and drop", function()
		require("./native_lab_audit_sheet")(verifyHarness)
		require("./native_lab_audit_sweep")(verifyHarness)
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
					local w = cell(axis, nil)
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
				for _, rung in
					typed<<{ "compact" | "large" | "none" | "regular" }>>({ "compact", "regular", "large", "none" })
				do
					local w, size = cell("y", if rung == "none" then nil else rung)
					sizes[rung] = size
					w.stop()
				end
				Verify.expect(sizes.compact < sizes.regular and sizes.regular < sizes.large):toBe(true)
				Verify.expect(sizes.regular):toBe(sizes.none)
			end,
		})
	end)

	verifyHarness:suite("native lab audit: ProgressView rungs", function()
		local case = Cases.harness(verifyHarness, "native_lab_audit::native lab audit: ProgressView rungs::")
		case("a bar spends its rung on track thickness: small rungs thin, regular and large the theme track", function()
			for rung, px in
				typed<<{ ["xsmall" | "compact" | "regular" | "large" | "none"]: number }>>({
					xsmall = 4,
					compact = 4,
					regular = 6,
					large = 6,
					none = 6,
				})
			do
				local w = worlds.new(function(UI: FacetControls)
					return UI.ProgressView "P" {
						value = 0.5,
						controlSize = if rung == "none" then nil else rung,
					}
				end)
				Verify.expect(`{rung}={w.get("Track", "Frame").Size.Y.Offset}`):toBe(`{rung}={px}`)
				w.stop()
			end
		end)
		case("a large ring shows its value in the gauge", function()
			local w = worlds.new(function(UI: FacetControls)
				return UI.ProgressView "P" {
					value = 0.65,
					presentation = "circular",
					showValue = true,
					controlSize = "large",
					format = function(value: number): string
						return tostring(value)
					end,
				}
			end)
			local value = w.get("Value", "TextLabel", w.get("Gauge", "Frame"))
			Verify.expect(value ~= nil):toBe(true)
			Verify.expect(value.Text):toBe("0.65")
			w.stop()
		end)
		case("refuses a bar rung with a thickness", function()
			local ok, err = pcall(function()
				worlds.new(function(UI: FacetControls)
					return UI.ProgressView "P" {
						value = 0.5,
						controlSize = "compact",
						thickness = 8,
					}
				end)
			end)
			Verify.expect(ok):toBe(false)
			Verify.expect(string.find(tostring(err), "not both", 1, true) ~= nil):toBe(true)
			for _, spec in
				typed<<{ { [string]: unknown } }>>({
					{
						presentation = "circular",
						value = 0.5,
						diameter = 64,
						controlSize = "regular",
					},
					{ presentation = "spinner", controlSize = "huge" },
					{ value = 0.5, endLabel = 7 },
					{ value = 0.5, endLabel = Compose.cell(7) },
				})
			do
				Verify.expect(worlds.mountError(function(UI: FacetControls)
					return Nodes.invoke(UI.ProgressView, spec, "P")
				end) ~= nil):toBe(true)
			end
			Verify.expect((worlds.mountError(function(UI: FacetControls)
				return UI.ProgressView "P" { value = 0.5, endLabel = "Done" }
			end))):toBeNil()
		end)
	end)

	verifyHarness:suite("native lab audit: Vote and one rung plate height", function()
		verifyHarness:case("a readOnly vote keeps the interactive strip's rung height", {
			id = "native_lab_audit::native lab audit: Vote and one rung plate height::a readOnly vote keeps the interactive strip's rung height",
			run = function()
				local heights: { [string]: number } = {}
				for _, readOnly in { false, true } do
					for _, rung in typed<<{ "compact" | "large" }>>({ "compact", "large" }) do
						local w = worlds.new(function(UI: FacetControls)
							return UI.Vote "V" {
								value = "up",
								readOnly = readOnly,
								controlSize = rung,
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
						typed<<{ "compact" | "large" | "regular" | "xsmall" }>>({
							"xsmall",
							"compact",
							"regular",
							"large",
						})
					do
						local options = { { value = "a", label = "Alpha" }, { value = "b", label = "Beta" } }
						local w = worlds.new(function(UI: FacetControls, Host: RobloxHost)
							return Host.Frame {
								Name = "Row",
								UI.Button "B" {
									label = "Settings",
									controlSize = rung,
								},
								UI.Picker "PM" {
									label = "Theme:",
									style = "menu",
									controlSize = rung,
									selected = Compose.cell("a"),
									options = options,
								},
								UI.Picker "PS" {
									style = "segmented",
									controlSize = rung,
									selected = Compose.cell("a"),
									options = options,
								},
								UI.TextInput "TI" {
									value = Compose.cell("x"),
									controlSize = rung,
								},
								UI.Toggle "TK" {
									label = "Motion",
									presentation = "checkbox",
									controlSize = rung,
									value = Compose.cell(false),
								},
								UI.Toggle "TC" {
									label = "Reduced Motion",
									presentation = "checkbox",
									appearance = "plain",
									controlSize = rung,
									value = Compose.cell(false),
								},
								UI.Toggle "TS" {
									label = "Music",
									controlSize = rung,
									value = Compose.cell(false),
								},
							}
						end, { theme = package(name) })
						local button = w.get("B", "TextButton").Size.Y.Offset
						Verify.expect(
							Nodes.as(w.get("PS", "ScrollingFrame"):FindFirstChild("TargetFloor"), "UISizeConstraint").MinSize.Y
						):toBe(button)
						Verify.expect(`{rung} {button > 0}`):toBe(`{rung} true`)
						local plated: { [string]: GuiObject } = {
							menu = w.get("Trigger", "TextButton", w.get("PM", "Frame")),
							segmented = w.get("PS", "ScrollingFrame"),
							field = w.get("Input", "Frame", w.get("TI", "Frame")),
							checkbox = w.get("TK", "TextButton"),
						}
						for key, node in plated do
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
		local case = Cases.harness(verifyHarness, "native_lab_audit::native lab audit: Badge status mark::")
		case("the status mark has no page-colour ring and reads against the badge plate", function()
			for _, name in { "neutral", "pixel_quest", "fantasy_ornate" } do
				for _, status in
					typed<<{ "accent" | "error" | "neutral" | "warning" }>>({ "warning", "error", "accent", "neutral" })
				do
					local w = worlds.new(function(UI: FacetControls)
						return UI.Badge "B" {
							label = "Ready",
							appearance = "status",
							status = status,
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
					typed<<{ "accent" | "error" | "neutral" | "warning" }>>({ "warning", "error", "accent", "neutral" })
				do
					local mark = styleProperties(assert(rule(sheet, ".facet-status-" .. status))).BackgroundColor3
					Verify.expect(`{name} {status} {mark == plate}`):toBe(`{name} {status} false`)
				end
				stop()
			end
		end)
		case("an unplated utility badge draws no status mark", function()
			local w = worlds.new(function(UI: FacetControls)
				return UI.Badge "B" {
					label = "Ready",
					appearance = "utility",
					status = "success",
				}
			end)
			Verify.expect((w.find("Status"))):toBe(nil)
			w.stop()
		end)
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
				for thickness, expected in typed<<{ [number]: boolean }>>({ [0] = false, [2] = true }) do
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
					local soft, report = Nodes.invoke(themes.define, definition)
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
				for _, rung in
					typed<<{ "compact" | "large" | "none" | "regular" }>>({ "compact", "regular", "large", "none" })
				do
					local w = worlds.new(function(UI: FacetControls)
						local steps: { Step } = {
							{ id = "cart", label = "Cart" },
							{ id = "pay", label = "Pay" },
							{ id = "ship", label = "Ship" },
						}
						return UI.StepIndicator "S" {
							steps = steps,
							current = "ship",
							controlSize = if rung == "none" then nil else rung,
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
					for _, appearance in typed<<{ "emphasis" | "standard" }>>({ "standard", "emphasis" }) do
						local w = worlds.new(function(UI: FacetControls)
							local actions: { OverlayAction } = {
								{ id = "Install", label = "Install", onActivate = function() end },
							}
							return UI.Notice "Conn" {
								title = "Update available",
								message = "A new track pack is ready.",
								appearance = appearance,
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
