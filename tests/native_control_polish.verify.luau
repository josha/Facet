--!strict
local Nodes = require("./lib/nodes")
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
	local Facet = require("../src")
	local styleRules = require("./lib/style_rules")
	local Compose = require("./native_control_polish_fixtures").Compose
	local themes = require("./native_control_polish_fixtures").themes
	local expect = require("./native_control_polish_fixtures").expect
	local THREE = require("./native_control_polish_fixtures").THREE
	local SHIPPED = require("./native_control_polish_fixtures").SHIPPED
	local find = require("./native_control_polish_fixtures").find
	local world = require("./native_control_polish_fixtures").world
	local clear = require("./native_control_polish_fixtures").clear
	local sheetFor = require("./native_control_polish_fixtures").sheetFor
	local offsetOf = require("./native_control_polish_fixtures").offsetOf
	local rule = require("./native_control_polish_fixtures").rule

	verifyHarness:suite("native option rows keep the mark in its own slot", function()
		verifyHarness:case("an inline list and a menu keep the check after the label", {
			id = "native_control_polish::native option rows keep the mark in its own slot::an inline list and a menu keep the check after the label",
			run = function()
				local inline = world(function(UI)
					return UI.Picker "P" {
						style = "inline",
						indicator = "none",
						selected = Compose.cell("normal"),
						options = THREE,
					}
				end)
				clear("inline", find(inline.screen, "normal"), "TrailingIcon", "trailing")
				inline.stop()
				local menu = world(function(UI)
					return UI.Picker "P" {
						style = "menu",
						selected = Compose.cell("normal"),
						options = THREE,
					}
				end)
				Nodes.fire(Nodes.as(find(menu.screen, "Trigger"), "TextButton").Activated)
				local row: Instance? = nil
				for _, node in menu.screen:GetDescendants() do
					if node.Name == "normal" and node:HasTag("facet-menu-item") then
						row = node
					end
				end
				clear("menu", row, "TrailingIcon", "trailing")
				menu.stop()
			end,
		})
	end)

	verifyHarness:suite("native segmented picker track", function()
		local scenario = Cases.harness(verifyHarness, "native_control_polish::native segmented picker track::")
		scenario(
			"the selected segment sits inside the track with an even inset in every theme and control size",
			function()
				local packages: { Facet.ThemePackage } = { themes.neutralPackage() }
				for _, module in SHIPPED do
					table.insert(packages, assert((module.build(themes))))
				end
				local neutralSizes = themes.neutralPackage().metrics.controlSizes
				for _, package in packages do
					local id = package.identity.id
					local sizes: { Facet.ControlSize } = { "compact", "regular", "large" }
					for _, size in sizes do
						local w = world(function(UI)
							return UI.Picker "P" {
								style = "segmented",
								controlSize = size,
								selected = Compose.cell("normal"),
								options = THREE,
							}
						end, { theme = package })
						local sheet = sheetFor(w, package)
						local padding = Nodes.as(rule(sheet, ".facet-segmented::UIPadding"), "StyleRule")
							:GetProperties()
						local inset = padding.PaddingTop.Offset
						for _, side in { "PaddingLeft", "PaddingRight", "PaddingBottom" } do
							expect(`{id} {side}: {padding[side].Offset}`):toBe(`{id} {side}: {inset}`)
						end
						expect(inset >= 3 and inset <= 4):toBe(true)
						local track = Nodes.as(rule(sheet, ".facet-segmented::UICorner"), "StyleRule")
							:GetProperties().CornerRadius.Offset
						local pill = Nodes.as(rule(sheet, ".facet-segment::UICorner"), "StyleRule")
						expect(`{id}: segment corner {tostring(pill ~= nil)}`):toBe(`{id}: segment corner true`)
						expect(pill:GetProperties().CornerRadius.Offset):toBe(math.max(0, track - inset))
						local height = ((package.metrics.controlSizes or {})[size] or neutralSizes[size]).height
						local picker = Nodes.as(find(w.screen, "P"), "ScrollingFrame")
						local recipe = package.chrome and package.chrome.control
						if recipe and recipe.kind ~= "native" and recipe.kind ~= "none" then
							local chrome: { left: number?, right: number?, top: number?, bottom: number? } = if recipe.contentInsets
								then recipe.contentInsets
								else {}
							local glyph =
								Nodes.as(find(assert(find(picker, "normal")), "Label"), "TextLabel").TextBounds.Y
							height = math.max(height, glyph + (chrome.top or 0) + (chrome.bottom or 0) + 2 * inset)
						end
						expect(`{id} {size}: track {picker.Size.Y.Scale} {picker.Size.Y.Offset}`):toBe(
							`{id} {size}: track 0 {height}`
						)
						expect(picker.AutomaticSize.Name):toBe("None")
						local segment = Nodes.as(find(picker, "normal"), "TextButton")
						expect((segment:HasTag("facet-segment-current"))):toBe(true)
						expect(`{id} {size}: segment {segment.Size.Y.Scale} {segment.Size.Y.Offset}`):toBe(
							`{id} {size}: segment 0 {height - 2 * inset}`
						)
						expect(segment.AutomaticSize.Name == "Y" or segment.AutomaticSize.Name == "XY"):toBe(false)
						local limit = assert(segment:FindFirstChildWhichIsA("UISizeConstraint"))
						local inner = height - 2 * inset
						expect(limit.MinSize.Y <= inner):toBe(true)
						local top, bottom = inset, inset + inner
						expect(top >= inset and bottom <= height - inset):toBe(true)
						w.stop()
					end
				end
			end
		)

		scenario("bounds segments in layout units under a scaled ancestor", function()
			local w = world(function(UI)
				return UI.Picker "P" {
					style = "segmented",
					label = "Mode",
					selected = Compose.cell("easy"),
					options = THREE,
				}
			end)
			local row = Nodes.as(find(w.screen, "P"), "Frame")
			w.engine.environment.poke(assert(find(row, "Unit")), "AbsoluteSize", w.V2.new(1.25, 1.25))
			w.engine.environment.poke(row, "AbsoluteSize", w.V2.new(375, 60))
			local options = Nodes.as(find(row, "Options"), "ScrollingFrame")
			local segment =
				assert(Nodes.as(find(options, "easy"), "TextButton"):FindFirstChildWhichIsA("UISizeConstraint"))
			expect(segment.MaxSize.X):toBe(300 - 6)
			expect(Nodes.as(options:FindFirstChild("TargetFloor"), "UISizeConstraint").MaxSize.X):toBe(300)
			w.stop()
		end)

		scenario("a caller's fixed 44 point track keeps the segments inside it", function()
			local w = world(function(UI, _, engine)
				return UI.Picker "P" {
					style = "segmented",
					selected = Compose.cell("easy"),
					options = THREE,
					Size = engine.types.UDim2.new(1, 0, 0, 44),
					AutomaticSize = engine.types.Enum.AutomaticSize.None,
				}
			end)
			local picker = Nodes.as(find(w.screen, "P"), "ScrollingFrame")
			expect(picker.Size.Y.Offset):toBe(44)
			for _, key in { "easy", "normal", "hard" } do
				local segment = Nodes.as(find(picker, key), "TextButton")
				expect(segment.Size.Y.Scale):toBe(0)
				expect(segment.Size.Y.Offset):toBe(38)
			end
			w.stop()
		end)
	end)

	verifyHarness:suite("native selection paint", function()
		verifyHarness:case("applies the selected state during the activation that causes it", {
			id = "native_control_polish::native selection paint::applies the selected state during the activation that causes it",
			run = function()
				local w = world(function(UI)
					local tabs: { Tab } = {
						{
							id = "one",
							label = "One",
							content = function(): Instance
								return UI.Text "OneBody" { text = "One" }
							end,
						},
						{
							id = "two",
							label = "Two",
							content = function(): Instance
								return UI.Text "TwoBody" { text = "Two" }
							end,
						},
					}
					return UI.VStack "Column" {
						UI.Picker "Segments" {
							style = "segmented",
							selected = Compose.cell("easy"),
							options = THREE,
						},
						UI.Toggle "Hat" { label = "Hat", value = Compose.cell(false) },
						UI.TabView "Tabs" {
							selection = Compose.cell("one"),
							indicator = "pill",
							placement = "topBar",
							tabs = tabs,
						},
					}
				end)
				local frames = 0
				local watch = w.engine.heartbeat:Connect(function()
					frames += 1
				end)
				local segment = Nodes.as(find(assert(find(w.screen, "Segments")), "hard"), "TextButton")
				Nodes.fire(segment.Activated)
				expect((segment:HasTag("facet-segment-current"))):toBe(true)
				expect((segment:HasTag("facet-selected"))):toBe(true)
				local toggle = Nodes.as(find(w.screen, "Hat"), "TextButton")
				Nodes.fire(toggle.Activated)
				expect((toggle:HasTag("facet-selected"))):toBe(true)
				expect((Nodes.as(find(toggle, "Indicator"), "Frame"):HasTag("facet-toggle-on"))):toBe(true)
				local tab = Nodes.as(find(assert(find(w.screen, "Tabs")), "two"), "TextButton")
				Nodes.fire(tab.Activated)
				expect((tab:HasTag("facet-tab-current"))):toBe(true)
				expect((tab:HasTag("facet-selected"))):toBe(true)
				expect(frames):toBe(0)
				watch:Disconnect()
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native chip shape", function()
		verifyHarness:case("keeps a chip pill-shaped at near and ten-foot distance", {
			id = "native_control_polish::native chip shape::keeps a chip pill-shaped at near and ten-foot distance",
			run = function()
				local function check(base: Facet.ReadOnlyThemePackage, distance: "near" | "ten-foot", scale: number)
					local package = themes.forResolution(themes.forDistance(base, distance), 1920 * scale, 1080 * scale)
					local regular = assert(package.metrics.controlSizes.regular)
					local w = world(function(UI)
						return UI.Chip "Pill" {
							label = "Global",
							selected = Compose.cell(true),
							onToggle = function(_: boolean) end,
						}
					end, { theme = package })
					local chip = Nodes.as(find(w.screen, "Pill"), "TextButton")
					local sheet = sheetFor(w, package)
					local left = offsetOf(sheet, chip, "PaddingLeft")
					local right = offsetOf(sheet, chip, "PaddingRight")
					local pill = math.floor(regular.height / 2 + 0.5)
					expect(`{distance} left {left}`):toBe(`{distance} left {pill}`)
					expect(`{distance} right {right}`):toBe(`{distance} right {pill}`)
					w.stop()
				end
				local definition: Facet.ThemeDefinition = { identity = { id = "chip-distance" } }
				local frozen, report = Nodes.invoke(themes.define, definition)
				assert(frozen ~= nil and report.ok)
				for _, base in { themes.neutralPackage(), frozen } do
					for _, scale in { 1, 2 } do
						check(base, "near", scale)
						check(base, "ten-foot", scale)
					end
				end
			end,
		})
	end)

	verifyHarness:suite("native navigation stack paint", function()
		local scenario = Cases.harness(verifyHarness, "native_control_polish::native navigation stack paint::")
		scenario("lets a fixed-width button's padding give way before its label vanishes", function()
			local w = world(function(UI, _, engine)
				return UI.Button "Key" {
					label = "W",
					Size = engine.types.UDim2.fromOffset(31, 44),
					AutomaticSize = engine.types.Enum.AutomaticSize.None,
				}
			end)
			local key = Nodes.as(find(w.screen, "Key"), "TextButton")
			local sheet: StyleSheet
			w.runtime.mount(function()
				sheet = themes.createStyleSheet(w.runtime, nil, { types = w.engine.types })
				return sheet
			end, w.engine.new("Folder"))
			local function inset(): number
				return offsetOf(sheet, key, "PaddingLeft")
			end
			expect((inset())):toBe(12)
			w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(31, 44))
			w.engine.environment.poke(key, "TextFits", false)
			expect((key:HasTag("facet-button-tight"))):toBe(true)
			expect((inset())):toBe(0)
			w.engine.environment.poke(key, "TextFits", true)
			expect((key:HasTag("facet-button-tight"))):toBe(true)
			w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(120, 44))
			expect((key:HasTag("facet-button-tight"))):toBe(false)
			w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(30, 44))
			w.engine.environment.poke(key, "TextFits", false)
			expect((key:HasTag("facet-button-tight"))):toBe(true)
			w.engine.environment.poke(key, "TextFits", true)
			local arrivals: { () -> () } = {
				function()
					key.TextSize = 18
				end,
				function()
					key.FontFace = w.engine.types.Font.fromName("Gotham")
				end,
				function()
					key.Text = "Q"
				end,
			}
			for _, arrive in arrivals do
				arrive()
				expect((key:HasTag("facet-button-tight"))):toBe(true)
				w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(120, 44))
				expect((key:HasTag("facet-button-tight"))):toBe(false)
				w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(30, 44))
				w.engine.environment.poke(key, "TextFits", false)
				expect((key:HasTag("facet-button-tight"))):toBe(true)
				w.engine.environment.poke(key, "TextFits", true)
			end
			w.engine.environment.poke(key, "TextFits", false)
			key.AutomaticSize = w.E.AutomaticSize.X
			expect((key:HasTag("facet-button-tight"))):toBe(false)
			w.engine.environment.poke(key, "TextFits", true)
			w.engine.environment.poke(key, "TextFits", false)
			expect((key:HasTag("facet-button-tight"))):toBe(false)
			w.stop()
		end)

		scenario("paints a caption and a rim hint outside the plate in content ink with a surface outline", function()
			local w = world(function(UI, _, engine)
				local boost = engine.new("InputAction")
				local action: InputAction = boost
				local binding = engine.new("InputBinding")
				binding.KeyCode = engine.types.Enum.KeyCode.E
				engine.environment.poke(boost, "PreferredBinding", binding)
				local plate = UI.HStack "Plate" { UI.ShortcutHint "Cap" { action = action } }
				plate:AddTag("facet-accent")
				return UI.HStack {
					UI.Button "Race" {
						icon = "flag",
						shape = "circle",
						appearance = "emphasis",
						caption = "Race",
						shortcutHint = boost,
					},
					UI.Button "Boost" { label = "Boost", appearance = "emphasis", shortcutHint = boost },
					UI.Button "Sell" { label = "Sell", role = "destructive", shortcutHint = boost },
					UI.Button "Ghost" { label = "Ghost", appearance = "inverse", shortcutHint = boost },
					plate,
				}
			end)
			local sheet: StyleSheet? = nil
			w.runtime.mount(function()
				local made = themes.createStyleSheet(w.runtime, nil, { types = w.engine.types })
				sheet = made
				return made
			end, w.engine.new("Folder"))
			local function paint(node: Instance, property: string, pseudo: string?): unknown
				return styleRules.resolve(assert(sheet), node, property, pseudo)
			end
			local race, boost =
				Nodes.as(find(w.screen, "Race"), "TextButton"), Nodes.as(find(w.screen, "Boost"), "TextButton")
			local caption, rim =
				Nodes.as(find(race, "Caption"), "TextLabel"),
				Nodes.as(find(assert(find(race, "ShortcutHint")), "Key"), "TextLabel")
			for _, text in { caption, rim } do
				expect(paint(text, "TextColor3")):toBe("$FacetColor_content")
				expect(paint(text, "ApplyStrokeMode", "UIStroke")):toBe(w.E.ApplyStrokeMode.Contextual)
				expect(paint(text, "Color", "UIStroke")):toBe("$FacetColor_surface")
				expect(paint(text, "Thickness", "UIStroke")):toBe(1.5)
			end
			expect(paint(assert(find(race, "LeadingIcon")), "ImageColor3")):toBe("$FacetColor_onAccent")
			local inside = Nodes.as(find(assert(find(boost, "ShortcutHint")), "Key"), "TextLabel")
			expect(paint(inside, "TextColor3")):toBe("$FacetColor_onAccent")
			expect(paint(inside, "Color", "UIStroke")):toBeNil()
			expect(paint(assert(find(boost, "Title")), "TextColor3")):toBe("$FacetColor_onAccent")
			for _, case in
				{
					{ hint = find(boost, "ShortcutHint"), ink = "$FacetColor_onAccent" },
					{ hint = find(race, "ShortcutHint"), ink = "$FacetColor_contentStrong" },
					{ hint = find(assert(find(w.screen, "Sell")), "ShortcutHint"), ink = "$FacetColor_onDanger" },
					{ hint = find(assert(find(w.screen, "Ghost")), "ShortcutHint"), ink = "$FacetColor_onInverse" },
					{ hint = find(w.screen, "Cap"), ink = "$FacetColor_contentStrong" },
				}
			do
				local glyph = w.engine.new("ImageLabel")
				glyph:AddTag("facet-shortcut-glyph")
				glyph.Parent = case.hint
				expect(paint(glyph, "ImageColor3")):toBe(case.ink)
				glyph:Destroy()
			end
			w.stop()
		end)

		verifyHarness:case("a skinned caption can reclaim padding when the native button reports a fit", {
			id = "native_control_polish::skinned-caption-fit",
			run = function()
				local package = assert((require("../examples/themes/pixel_quest").build(themes)))
				local selectedTheme = Compose.cell(package)
				local w = world(function(UI, _, engine)
					return UI.Button "Key" {
						label = "E",
						Size = engine.types.UDim2.fromOffset(31, 44),
						AutomaticSize = engine.types.Enum.AutomaticSize.None,
					}
				end, { theme = selectedTheme })
				local key = Nodes.as(find(w.screen, "Key"), "TextButton")
				local label = Nodes.as(find(key, "Label"), "TextLabel")
				w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(31, 44))
				w.engine.environment.poke(key, "TextFits", true)
				w.engine.environment.poke(label, "TextFits", false)
				expect(key:HasTag("facet-button-tight")):toBe(true)
				w.engine.environment.poke(label, "TextFits", true)
				w.engine.environment.poke(key, "AbsoluteSize", w.V2.new(120, 44))
				expect(key:HasTag("facet-button-tight")):toBe(false)
				w.stop()
			end,
		})

		scenario("decides the tight padding from the engine's live fit, not a fit report still in flight", function()
			local live: boolean? = nil
			local w = world(function(UI, _, engine)
				return UI.Button "Tab" {
					label = "Inputs",
					Size = engine.types.UDim2.fromOffset(94, 44),
					AutomaticSize = engine.types.Enum.AutomaticSize.None,
				}
			end, {
				textFits = function()
					return live
				end,
			})
			local tab = Nodes.as(find(w.screen, "Tab"), "TextButton")
			w.engine.environment.poke(tab, "AbsoluteSize", w.V2.new(44, 44))
			w.engine.environment.poke(tab, "TextFits", false)
			expect((tab:HasTag("facet-button-tight"))):toBe(true)
			live = true
			w.engine.environment.poke(tab, "AbsoluteSize", w.V2.new(94, 44))
			tab.TextSize = 18
			expect((tab:HasTag("facet-button-tight"))):toBe(false)
			live = nil
			w.engine.environment.poke(tab, "TextFits", true)
			w.engine.environment.poke(tab, "TextFits", false)
			expect((tab:HasTag("facet-button-tight"))):toBe(true)
			tab.FontFace = w.engine.types.Font.fromName("Gotham")
			expect((tab:HasTag("facet-button-tight"))):toBe(true)
			w.stop()
		end)
	end)
end
