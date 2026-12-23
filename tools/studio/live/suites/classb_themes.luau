--!strict
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type ThemeCell = typeof(require("@repo/tools/typecheck/aliases").ThemeCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
local GuiService = game:GetService("GuiService")

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local function themeNamed(t: LiveTest, name: string)
	for _, entry in t.themes do
		if entry.name == name then
			return entry.package
		end
	end
	error("missing theme " .. name)
end

local function color(value: { read r: number, read g: number, read b: number }): Color3
	return Color3.new(value.r, value.g, value.b)
end

local function sameColor(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) < 0.002 and math.abs(a.G - b.G) < 0.002 and math.abs(a.B - b.B) < 0.002
end

local function gradientOf(package: LiveTheme): unknown
	local extra = package.style.themes[1].extra
	local gradients = extra and extra.chromeGradient
	return gradients and gradients.panel
end

local function paletteOf(package: LiveTheme, name: string)
	for _, entry in package.style.themes do
		if entry.name == name then
			return entry
		end
	end
	error("missing palette " .. name)
end

add("authored-metric-native-stroke", {}, function(t)
	local themes = t.Facet.themes
	local definition = themes.neutralPackage()
	definition.metrics.strokes.outline = 3
	definition.rules = {
		{ selector = ".metric-outline", properties = { Thickness = { metric = "strokes.outline" } } },
	}
	local package = assert((themes.define(definition)))
	local selected: ThemeCell
	local distant: BooleanCell
	local stage = t.mount(function(_UI, Host: RobloxHost, Compose: ComposeModule, env)
		selected, distant = env.theme, Compose.cell(false)
		local sheet = themes.createStyleSheet(env.runtime, selected, { tenFoot = distant, transition = false })
		local stroke = Host.UIStroke "Outline" {}
		stroke:AddTag("metric-outline")
		return Host.Frame "Face" {
			Size = UDim2.fromOffset(140, 80),
			sheet,
			Host.StyleLink { StyleSheet = Compose.static(sheet) },
			stroke,
		}
	end, { theme = package, size = Vector2.new(400, 300) })
	local stroke = t.get(stage, "Outline", "UIStroke")
	t.near("native stroke resolves the near metric", stroke:GetStyled("Thickness"), 3, 0.01)
	distant:set(true)
	t.settle(6)
	t.near("native stroke resolves the far metric", stroke:GetStyled("Thickness"), 4.5, 0.01)
	definition.metrics.strokes.outline = 4
	selected:set(assert((themes.define(definition))))
	t.settle(6)
	t.near("native stroke follows a replacement theme", stroke:GetStyled("Thickness"), 6, 0.01)
end)

add("chip-pill-near-and-ten-foot", {}, function(t)
	local themes = t.Facet.themes
	local function check(distance: "near" | "ten-foot")
		local package = themes.forDistance(themes.neutralPackage(), distance)
		local stage = t.mount(function(UI: FacetControls, _Host: RobloxHost, Compose: ComposeModule)
			return UI.Chip "Global" {
				label = "Global",
				selected = Compose.cell(true),
				onToggle = function(_: boolean) end,
			}
		end, { theme = package :: never, size = Vector2.new(600, 300), frames = 6 })
		local chip = t.get(stage, "Global", "TextButton")
		local size = chip.AbsoluteSize
		local padding = chip:FindFirstChildOfClass("UIPadding")
		local pill = math.floor(assert(package.metrics.controlSizes.regular).height / 2 + 0.5)
		t.check(
			distance .. " the chip insets are half its control height",
			padding ~= nil and padding:GetStyled("PaddingLeft").Offset == pill,
			{ pill = pill }
		)
		t.check(distance .. " the selected chip reads as a pill", size.X >= size.Y * 1.5, size)
		t.note(distance, { size = size })
		t.cleanup()
	end
	check("near")
	check("ten-foot")
end)

add("button-leading-glyph-keeps-icon-size-inside-chrome", {}, function(t)
	local themes = t.Facet.themes
	local package = themes.neutralPackage()
	package.chrome = { control = { kind = "fill", contentInsets = { left = 7, right = 7 } } }
	local compact = assert(package.metrics.controlSizes.compact)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			UI.Button "Choice" {
				label = "Create",
				controlSize = "compact",
				glyph = function()
					return Host.ImageLabel "ChoiceGlyph" { BackgroundTransparency = 1 }
				end,
			},
			UI.Button "IconOnly" {
				name = "Close",
				icon = "close",
				controlSize = "compact",
				Position = UDim2.fromOffset(0, 60),
				Size = UDim2.fromOffset(64, 36),
				AutomaticSize = Enum.AutomaticSize.None,
			},
		}
	end, { theme = assert((themes.define(package))), size = Vector2.new(320, 200) })
	local glyph = t.get(stage, "ChoiceGlyph", "ImageLabel")
	local wrapper = t.get(stage, "LeadingGlyph", "Frame")
	t.near("the leading glyph keeps its metric width", glyph.AbsoluteSize.X, compact.iconSize, 0.01)
	t.near("the leading glyph keeps its metric height", glyph.AbsoluteSize.Y, compact.iconSize, 0.01)
	t.near("the leading glyph starts at its wrapper edge", glyph.AbsolutePosition.X, wrapper.AbsolutePosition.X, 0.01)
	local iconOnly = t.get(stage, "IconOnly", "TextButton")
	local padding = iconOnly:GetStyled("PaddingLeft", "::UIPadding")
	t.near("the icon-only button keeps its chrome inset", padding.Offset, 7, 0.01)
end)

add("dialog-panel-art-fades-outside-content-clip", {}, function(t)
	local themes = t.Facet.themes
	local native = themes.neutralPackage()
	native.chrome = { panel = { kind = "native", shadow = "raised" } }
	local parchment = assert(themeNamed(t, "fantasy_parchment").assets)
	local definition: ThemeDefinition = {
		base = native,
		assets = { panel = parchment.parchment_panel },
		chrome = {
			panel = {
				kind = "nineSlice",
				asset = "panel",
				shadow = "raised",
				contentInsets = { left = 24, right = 24, top = 18, bottom = 18 },
			},
		},
		rules = {
			{ selector = ".facet-skin-art-panel", properties = { ImageTransparency = 0.25 } },
			{ selector = ".facet-skin-art-panel::UIGradient", properties = { Rotation = 37 } },
		},
	}
	local painted = assert((themes.define(definition)))
	local selected: ThemeCell
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		selected, open = env.theme, Compose.cell(true)
		return UI.Dialog {
			isPresented = open,
			onPresentedChange = function(value)
				open:set(value)
			end,
			closeButton = false,
			actions = { { id = "Confirm", label = "Confirm", onActivate = function() end } },
			content = function()
				return Host.Frame { Size = UDim2.fromOffset(120, 50), BackgroundTransparency = 1 }
			end,
		}
	end, { theme = native, size = Vector2.new(375, 600), motionLevel = "normal", frames = 24 })
	local panel = t.get(stage, "Panel", "Frame")
	local fade = t.get(panel, "Fade", "CanvasGroup")
	local room = t.get(panel, "Room", "ScrollingFrame")
	t.check("the native panel has no art group", panel:FindFirstChild("ArtFade", true) == nil)
	selected:set(painted)
	t.settle(12)
	local art = t.maybe(t.find(panel, "panel1"), "ImageLabel")
	local artFade = assert(art):FindFirstAncestorWhichIsA("CanvasGroup")
	local shadow = t.get(panel, "ChromeShadow", "UIShadow")
	local shadowRest = shadow.Transparency
	t.check("the panel owns the shadow outside the art fade", shadow.Parent == panel)
	t.check("content stays in its original fade group", room:IsDescendantOf(fade))
	t.check("art has a separate fade group outside the content clip", artFade ~= nil and artFade ~= fade)
	t.inside("art covers the full panel", panel, assert(artFade), 1)
	t.inside("the art fade stays within the full panel", assert(artFade), panel, 1)
	local body = t.get(room, "Body", "ScrollingFrame")
	local action = t.get(room, "Confirm", "TextButton")
	t.near(
		"body keeps its left content inset within the scroller",
		body.AbsolutePosition.X - room.AbsolutePosition.X,
		24,
		1
	)
	t.near(
		"body keeps its top content inset within the scroller",
		body.AbsolutePosition.Y - room.AbsolutePosition.Y,
		18,
		1
	)
	t.near(
		"action paint has left clearance from the scroller",
		action.AbsolutePosition.X - room.AbsolutePosition.X,
		24,
		1
	)
	t.near(
		"action paint has bottom clearance from the scroller",
		room.AbsolutePosition.Y + room.AbsoluteSize.Y - action.AbsolutePosition.Y - action.AbsoluteSize.Y,
		18,
		1
	)
	t.inside("content fade covers the scroller", room, fade, 1)
	open:set(false)
	local partial = false
	for _ = 1, 24 do
		t.settle(1)
		if assert(art).Parent and fade.GroupTransparency > 0 and fade.GroupTransparency < 1 then
			partial = true
			t.near("art and content fade together", assert(artFade).GroupTransparency, fade.GroupTransparency, 0.01)
			local seen = 1 - fade.GroupTransparency
			t.near(
				"the shadow trails the fade once",
				shadow.Transparency,
				1 - (1 - shadowRest) * seen * seen * seen,
				0.01
			)
			t.near("authored image opacity remains in effect", art:GetStyled("ImageTransparency"), 0.25, 0.01)
			t.near("authored gradient remains in effect", art:GetStyled("Rotation", "::UIGradient"), 37, 0.01)
			break
		end
	end
	t.check("the exit exercises a partial fade", partial)
	t.settle(24)
	t.check("the panel detaches after exit", panel.Parent == nil)
	t.cleanup()
	t.check("the skin art is disposed with the app", assert(art).Parent == nil)
end)

add("dialog-default-action-uses-dark-on-accent-selected-art", {}, function(t)
	local themes = t.Facet.themes
	local base = themes.neutralPackage()
	local palette = base.style.themes[1]
	local accent = { r = 249 / 255, g = 123 / 255, b = 75 / 255 }
	local ink = { r = 15 / 255, g = 39 / 255, b = 39 / 255 }
	palette.colors.accent = accent
	palette.colors.onAccent = ink
	local extra = assert(palette.extra)
	extra.controlSelected = accent
	extra.onSelected = ink
	base.style.themes[2].colors.accent = ink
	base.style.themes[2].colors.onAccent = { r = 1, g = 1, b = 1 }
	local ticket = "rbxassetid://89947611687983"
	local action = "rbxassetid://121348733499485"
	local function define(package: LiveTheme): LiveTheme
		local definition: ThemeDefinition = {
			base = package,
			style = { themes = package.style.themes :: never },
			assets = {
				ticket = { contentId = ticket },
				action = { contentId = action, sliceCenter = { x0 = 4, y0 = 4, x1 = 16, y1 = 16 }, sliceScale = 0.5 },
			},
			chrome = {
				control = {
					kind = "fill",
					asset = {
						default = "ticket",
						selected = { asset = "action", rotation = 180, tint = { r = 1, g = 0.75, b = 0.5 } },
					},
				},
			},
		}
		return assert((themes.define(definition)))
	end
	local theme = define(base)
	local inverse = themes.neutralPackage()
	for _, entry in inverse.style.themes do
		entry.colors.accent = ink
		entry.colors.onAccent = { r = 1, g = 1, b = 1 }
	end
	local selected: ThemeCell
	local activePalette: StringCell
	local enabled: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _: RobloxHost, Compose: ComposeModule, env)
		selected, activePalette, enabled = env.theme, env.palette, Compose.cell(true)
		return UI.Dialog {
			isPresented = Compose.cell(true),
			onPresentedChange = function() end,
			title = "Set sail?",
			actions = {
				{ id = "Cancel", role = "cancel", label = "Cancel", onActivate = function() end },
				{
					id = "SetSail",
					role = "default",
					label = "Set sail",
					enabled = enabled,
					onActivate = function() end,
				},
			},
		}
	end, { theme = theme, size = Vector2.new(480, 320), frames = 12 })
	local primary, cancel = t.get(stage, "SetSail", "TextButton"), assert(t.find(stage, "Cancel"))
	local primaryArt, cancelArt = t.get(primary, "control1", "ImageLabel"), t.get(cancel, "control1", "ImageLabel")
	t.check(
		"stock default action is skinned emphasis",
		primary:HasTag("facet-accent") and primary:HasTag("facet-skinned")
	)
	t.check("cancel still uses the ticket", cancelArt:GetStyled("Image") == ticket, cancelArt:GetStyled("Image"))
	t.check(
		"the default action uses selected artwork",
		primaryArt:GetStyled("Image") == action,
		primaryArt:GetStyled("Image")
	)
	t.check("emphasis leaves semantic selection clear", not primary:HasTag("facet-selected"))
	t.check("the selected asset keeps its rotation", primaryArt:GetStyled("Rotation") == 180)
	t.check(
		"the selected asset keeps its tint",
		sameColor(primaryArt:GetStyled("ImageColor3"), Color3.new(1, 0.75, 0.5))
	)
	t.check("the selected asset keeps its own slicing", primaryArt.SliceCenter == Rect.new(4, 4, 16, 16))
	activePalette:set(base.style.themes[2].name)
	t.settle(3)
	t.check("emphasis uses selected art in every palette of the package", primaryArt:GetStyled("Image") == action)
	local inverseTheme = define(inverse)
	selected:set(inverseTheme)
	t.settle(3)
	t.check("a package without dark-on-accent returns to default art", primaryArt:GetStyled("Image") == ticket, {
		image = primaryArt.Image,
		styled = primaryArt:GetStyled("Image"),
		current = t.get(primary, "control1", "ImageLabel").Image,
	})
	selected:set(theme)
	t.settle(3)
	t.check("restoring dark-on-accent updates the same art instance", t.find(primary, "control1") == primaryArt)
	t.check("restored theme uses selected artwork again", primaryArt:GetStyled("Image") == action)
	enabled:set(false)
	t.settle(3)
	t.check("disabled still removes interaction and focus", not primary.Interactable and not primary.Selectable)
	t.check("disabling does not change the emphasis artwork", primaryArt:GetStyled("Image") == action)
end)

add("skeleton-circle-round-sweep", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Holder" {
			Size = UDim2.fromOffset(300, 300),
			BackgroundTransparency = 1,
			UI.Skeleton "Circle" { form = "circle" :: "circle" },
		}
	end, { size = Vector2.new(400, 400), motionLevel = "normal" })
	local plate = t.as(t.get(stage, "Circle", "Frame"):FindFirstChild("Placeholder1"), "Frame")
	local size = plate.AbsoluteSize
	t.near("the circle placeholder is square", size.X, size.Y, 0.01)
	t.check("the circle placeholder has a size", size.X >= 20, size)
	local corner = plate:FindFirstChildOfClass("UICorner")
	t.check("the circle owns a full UICorner", corner ~= nil and corner.CornerRadius == UDim.new(1, 0))
	local sweep = t.maybe(plate:FindFirstChildOfClass("UIGradient"), "UIGradient")
	t.check("the sweep is a gradient on the rounded plate", sweep ~= nil and sweep.Parent == plate)
	t.check("the sweep runs with motion on", sweep ~= nil and sweep.Enabled == true)
	local first = assert(sweep).Offset.X
	t.settle(20)
	t.check("the sweep moves", assert(sweep).Offset.X ~= first, { first, assert(sweep).Offset.X })
	t.note("circle", { size = size })
end)

add("skeleton-band-contained", {}, function(t)
	local width: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width = Compose.cell(0.5)
		return Host.Frame "Offer" {
			Size = UDim2.fromOffset(500, 200),
			BackgroundTransparency = 1,
			UI.Skeleton "A" {
				form = "box" :: "box",
				Size = function(use: Use)
					return UDim2.new(use(width), 0, 0, 0)
				end,
			},
		}
	end, { size = Vector2.new(600, 400), motionLevel = "normal" })
	local offer = t.get(stage, "Offer", "Frame")
	local root = t.get(stage, "A", "Frame")
	local plate = t.as(root:FindFirstChild("Placeholder1"), "Frame")
	local sweep = assert(plate:FindFirstChildOfClass("UIGradient"))
	for _, px in { 390, 101, 43.5, 0.5 } do
		width:set(px / 500)
		t.settle(4)
		local low: number, high: number = math.huge, -math.huge
		local within, filled = true, true
		for _ = 1, 90 do
			t.settle(1)
			local x = sweep.Offset.X
			low = math.min(low, x)
			high = math.max(high, x)
			within = within and x >= -1 and x <= 1 and sweep.Offset.Y == 0
			filled = filled
				and math.abs(plate.AbsoluteSize.X - root.AbsoluteSize.X) < 0.01
				and math.abs(plate.AbsolutePosition.X - root.AbsolutePosition.X) < 0.01
		end
		t.near(px .. "px root width is the fractional offer", root.AbsoluteSize.X, px, 0.01)
		t.check(px .. "px the band offset stays inside the placeholder span", within, { low, high })
		t.check(px .. "px the band crosses the whole placeholder", low < -0.8 and high > 0.8, { low, high })
		t.check(px .. "px the placeholder fills the root on every frame", filled)
		t.check(px .. "px the sweep is paint on the placeholder, not a moving object", #plate:GetChildren() == 1)
		local found = t.offenders(root, t.rect(offer))
		t.check(px .. "px nothing paints outside the offer", #found.lateral == 0, found.lateral)
	end
end)

add("skeleton-parent-alignment", {}, function(t)
	for _, align in { "center", "end", "start" } do
		local stage = t.mount(function(UI: FacetControls)
			return UI.VStack "Col" {
				width = "fill" :: "fill",
				align = align :: "center" | "end" | "start" | "stretch",
				UI.Skeleton "One" { form = "line" :: "line", Size = UDim2.fromOffset(120, 0) },
				UI.Skeleton "Many" { form = "line" :: "line", lines = 3, Size = UDim2.fromOffset(120, 0) },
			}
		end, { size = Vector2.new(500, 400) })
		local col = t.get(stage, "Col", "Frame")
		local one, many = t.get(stage, "One", "Frame"), t.get(stage, "Many", "Frame")
		local left = col.AbsolutePosition.X
		local expected = if align == "center"
			then left + (col.AbsoluteSize.X - 120) / 2
			elseif align == "end" then left + col.AbsoluteSize.X - 120
			else left
		t.near(align .. " one-line skeleton x", one.AbsolutePosition.X, expected, 0.5)
		t.near(align .. " paragraph skeleton x", many.AbsolutePosition.X, expected, 0.5)
		t.near(align .. " both forms share x", one.AbsolutePosition.X, many.AbsolutePosition.X, 0.01)
		t.near(align .. " one-line width", one.AbsoluteSize.X, 120, 0.01)
		local first, last =
			t.as(many:FindFirstChild("Placeholder1"), "Frame"), t.as(many:FindFirstChild("Placeholder3"), "Frame")
		t.near(align .. " paragraph first line x", first.AbsolutePosition.X, many.AbsolutePosition.X, 0.01)
		t.near(align .. " paragraph first line width", first.AbsoluteSize.X, 120, 0.01)
		t.near(align .. " paragraph last line width is sixty percent", last.AbsoluteSize.X, 72, 0.5)
		t.inside(align .. " paragraph last line stays in the paragraph", last, many)
		t.cleanup()
	end
end)

add("stage-not-selectable", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Form" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
			Host.Frame "OnlyStage" {
				Size = UDim2.fromOffset(260, 200),
				BackgroundTransparency = 1,
				LayoutOrder = 1,
				UI.Stage "Scene" {},
			},
			UI.Button "After" { label = "After", LayoutOrder = 2 },
		}
	end, { size = Vector2.new(600, 500) })
	local scene = t.get(stage, "Scene", "ViewportFrame")
	t.check("the stage is a ViewportFrame", scene:IsA("ViewportFrame"))
	t.check("the stage is not selectable", scene.Selectable == false)
	t.check("the stage is not active", scene.Active == false)
	GuiService.SelectedObject = nil
	GuiService:Select(assert(t.find(stage, "OnlyStage")))
	t.settle(2)
	t.check(
		"engine selection finds nothing in a container that holds only a stage",
		GuiService.SelectedObject == nil,
		GuiService.SelectedObject
	)
	GuiService:Select(assert(t.find(stage, "Form")))
	t.settle(2)
	local chosen = GuiService.SelectedObject
	t.check(
		"engine selection passes over the stage to the button",
		chosen ~= nil and chosen:IsDescendantOf(assert(t.find(stage, "After"))) or chosen == t.find(stage, "After"),
		chosen
	)
	GuiService.SelectedObject = nil
end)

add("stage-panel-paint", {}, function(t)
	local env: { read theme: ThemeCell, read palette: StringCell }
	local stage = t.mount(function(UI: FacetControls, _, _, e)
		env = e
		return UI.Stage "Scene" {}
	end, { size = Vector2.new(400, 300) })
	local scene = t.get(stage, "Scene", "ViewportFrame")
	local package = env.theme:peek()
	t.check("the stage carries the panel style tag", scene:HasTag("facet-panel"))
	local seen: { Color3 } = {}
	for _, entry in package.style.themes do
		env.palette:set(entry.name)
		t.settle(4)
		local want = color(paletteOf(package, entry.name).colors.surfaceStrong)
		local got = scene:GetStyled("BackgroundColor3")
		t.check(entry.name .. " stage background is the palette panel color", sameColor(got, want), { got, want })
		t.check(entry.name .. " stage background is opaque", scene:GetStyled("BackgroundTransparency") == 0)
		table.insert(seen, got)
	end
	t.check("two palettes paint two stage colors", #seen >= 2 and not sameColor(seen[1], seen[2]))
end)

add("explicit-gradient-wins-across-swap", {}, function(t)
	local glossy, scifi = themeNamed(t, "glossy_mobile"), themeNamed(t, "scifi_hud")
	local env: { read theme: ThemeCell, read palette: StringCell }
	local viewColor = ColorSequence.new(Color3.fromRGB(255, 0, 0), Color3.fromRGB(0, 0, 255))
	local viewAlpha = NumberSequence.new(0.1, 0.3)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, _, e)
		env = e
		return Host.Frame "Pair" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
			UI.Stage "Card" {
				LayoutOrder = 1,
				Host.UIGradient "ViewGradient" { Color = viewColor, Rotation = 45, Transparency = viewAlpha },
			},
			UI.Stage "Plain" { LayoutOrder = 2 },
		}
	end, { size = Vector2.new(600, 500), theme = glossy })
	local card = t.get(stage, "Card", "ViewportFrame")
	local gradient = t.as(card:FindFirstChild("ViewGradient"), "UIGradient")
	local function verify(label: string)
		local count = 0
		for _, child in card:GetChildren() do
			if child:IsA("UIGradient") then
				count += 1
			end
		end
		t.check(label .. " the card has exactly one real gradient child", count == 1, count)
		t.check(label .. " the view gradient is the same instance", card:FindFirstChild("ViewGradient") == gradient)
		t.check(
			label .. " the view rotation wins",
			gradient:GetStyled("Rotation") == 45,
			gradient:GetStyled("Rotation")
		)
		t.check(label .. " the view colors win", gradient:GetStyled("Color") == viewColor, gradient:GetStyled("Color"))
		t.check(
			label .. " the view transparency wins",
			gradient:GetStyled("Transparency") == viewAlpha,
			gradient:GetStyled("Transparency")
		)
		t.check(
			label .. " the plain sibling has no real gradient",
			t.get(stage, "Plain", "ViewportFrame"):FindFirstChildOfClass("UIGradient") == nil
		)
	end
	t.check("glossy declares a panel gradient", gradientOf(glossy) ~= nil)
	t.check("scifi declares a panel gradient", gradientOf(scifi) ~= nil)
	verify("glossy")
	env.palette:set(scifi.style.defaultTheme)
	env.theme:set(scifi)
	t.settle(8)
	verify("after swap to scifi")
	env.palette:set(glossy.style.defaultTheme)
	env.theme:set(glossy)
	t.settle(8)
	verify("after swap back to glossy")
end)

add("skinned-selection-hugs-art", {}, function(t)
	local ornate = themeNamed(t, "fantasy_ornate")
	local stage = t.mount(function(UI: FacetControls)
		return UI.VStack "Col" {
			UI.Button "Skinned" { label = "Ornate" },
		}
	end, { size = Vector2.new(500, 400), theme = ornate, frames = 20 })
	local button = t.maybe(t.find(stage, "Skinned"), "TextButton")
	local skin = t.maybe(assert(assert(button):FindFirstChild("Skin", true)), "Frame")
	t.check("the skinned button has theme art", skin ~= nil)
	local art = {}
	if skin then
		for _, node in skin:GetDescendants() do
			if node:IsA("ImageLabel") and t.visible(node) then
				table.insert(art, node)
			end
		end
	end
	t.check("the skin paints image layers", #art > 0, #art)
	local plate
	for _, node in art do
		if
			math.abs(node.AbsoluteSize.X - assert(button).AbsoluteSize.X) < 0.5
			and math.abs(node.AbsoluteSize.Y - assert(button).AbsoluteSize.Y) < 0.5
		then
			plate = node
			break
		end
	end
	t.check("a full-bleed art plate exists", plate ~= nil)
	if plate then
		t.near(
			"the plate left edge is the button left edge",
			plate.AbsolutePosition.X,
			assert(button).AbsolutePosition.X,
			0.5
		)
		t.near(
			"the plate top edge is the button top edge",
			plate.AbsolutePosition.Y,
			assert(button).AbsolutePosition.Y,
			0.5
		)
	end
	local before = #assert(button):GetDescendants()
	local rect = t.rect(assert(button))
	GuiService.SelectedObject = t.as(button, "TextButton")
	t.settle(4)
	t.check("the engine selects the control itself", GuiService.SelectedObject == button, GuiService.SelectedObject)
	t.check(
		"selection adds no ring or glow instance",
		#assert(button):GetDescendants() == before,
		{ before, #assert(button):GetDescendants() }
	)
	local after = t.rect(assert(button))
	t.check(
		"selection does not move or resize the hit area",
		after.x == rect.x and after.y == rect.y and after.w == rect.w and after.h == rect.h
	)
	local hits = (game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(
		rect.x + rect.w / 2,
		rect.y + rect.h / 2
	)
	local hitButton = false
	for _, node in hits do
		if node == button then
			hitButton = true
		end
	end
	t.check("the hit area at the art center is the button", hitButton)
	t.note("button", { rect = { rect.x, rect.y, rect.w, rect.h }, art = #art })
	GuiService.SelectedObject = nil
end)

add("selection-corners-follow-control", {}, function(t)
	local env: { read theme: ThemeCell, read palette: StringCell }
	local neutral = t.themes[1].package
	local ornate = themeNamed(t, "fantasy_ornate")
	local stage = t.mount(function(UI: FacetControls, _, _, e)
		env = e
		return UI.VStack "Col" {
			UI.Button "Target" { label = "Target" },
		}
	end, { size = Vector2.new(500, 400), theme = neutral, frames = 20 })
	local button = t.get(stage, "Target", "TextButton")
	GuiService.SelectedObject = t.as(button, "TextButton")
	t.settle(4)
	t.check("the engine highlight targets the control", GuiService.SelectedObject == button)
	t.note("neutral tags", button:GetTags())
	env.palette:set(ornate.style.defaultTheme)
	env.theme:set(ornate)
	t.settle(10)
	t.check("the highlight stays on the control across a theme swap", GuiService.SelectedObject == button)
	t.note("ornate tags", button:GetTags())
	GuiService.SelectedObject = nil
end)

add("status-count-authored-height", {}, function(t)
	for _, cutout in { false, true } do
		for _, height in { UDim.new(0.5, 0), UDim.new(0, 20), UDim.new(0, 30) } do
			local label = `{if cutout then "cutout" else "plain"} {height.Scale}+{height.Offset}`
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame "Offer" {
					Size = UDim2.fromOffset(100, 100),
					BackgroundTransparency = 1,
					UI.StatusIndicator "Mark" {
						count = 7,
						cutout = cutout,
						Size = UDim2.new(UDim.new(0, 40), height),
					},
				}
			end, { size = Vector2.new(300, 300) })
			local mark = t.get(stage, "Mark", "TextLabel")
			local want = if height.Scale > 0 then 50 else height.Offset
			t.near(label .. " height is the authored height", mark.AbsoluteSize.Y, want, 0.01)
			t.check(
				label .. " the pill is never narrower than tall",
				mark.AbsoluteSize.X >= mark.AbsoluteSize.Y - 0.01,
				mark.AbsoluteSize
			)
			local stroke = t.maybe(mark:FindFirstChild("Cutout"), "UIStroke")
			t.check(label .. " the cutout is present only when asked", (stroke ~= nil) == cutout)
			local inset = if stroke then stroke.Thickness else 0
			if stroke then
				t.check(
					label .. " the cutout draws inside the box",
					stroke.BorderStrokePosition == Enum.BorderStrokePosition.Inner
				)
			end
			local bounds = mark.TextBounds
			t.check(label .. " the count text is 7", mark.ContentText == "7")
			t.check(
				label .. " the count text fits inside the cutout inset",
				bounds.Y <= mark.AbsoluteSize.Y - 2 * inset + 0.5 and bounds.X <= mark.AbsoluteSize.X - 2 * inset + 0.5,
				{ bounds, mark.AbsoluteSize, inset }
			)
			t.cleanup()
		end
	end
end)

local OFFERS = {
	{ 10, 16 },
	{ 16, 10 },
	{ 16.49, 10.49 },
	{ 16.5, 10.5 },
	{ 16.99, 10.99 },
	{ 10.49, 16.49 },
	{ 10.5, 16.5 },
	{ 10.99, 16.99 },
	{ 10.49, 10.99 },
	{ 10.99, 10.49 },
	{ 0.99, 0.49 },
}

add("status-round-containment", {}, function(t)
	for _, cutout in { false, true } do
		for _, offer in OFFERS do
			local label = `{if cutout then "cutout" else "plain"} {offer[1]}x{offer[2]}`
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame "Box" {
					Size = UDim2.fromOffset(100, 100),
					BackgroundTransparency = 1,
					Host.Frame "Offer" {
						Size = UDim2.fromScale(offer[1] / 100, offer[2] / 100),
						BackgroundTransparency = 1,
						UI.StatusIndicator "Mark" {
							form = "ring" :: "ring",
							cutout = cutout,
							Size = UDim2.fromScale(1, 1),
						},
					},
				}
			end, { size = Vector2.new(300, 300), frames = 6 })
			local box, mark = t.get(stage, "Offer", "GuiObject"), t.get(stage, "Mark", "GuiObject")
			local side = math.min(box.AbsoluteSize.X, box.AbsoluteSize.Y)
			t.near(label .. " the mark is square", mark.AbsoluteSize.X, mark.AbsoluteSize.Y, 0.01)
			t.near(label .. " the mark takes the shorter offered axis", mark.AbsoluteSize.X, side, 0.01)
			t.inside(label .. " the mark stays inside the offer", mark, box, 0.01)
			local corner = mark:FindFirstChildOfClass("UICorner")
			t.check(label .. " the mark is round", corner ~= nil and corner.CornerRadius == UDim.new(1, 0))
			t.cleanup()
		end
	end
	local width: NumberCell
	local height: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width, height = Compose.cell(200), Compose.cell(100)
		return Host.Frame "Offer" {
			Size = function(use: Use)
				return UDim2.fromOffset(use(width), use(height))
			end,
			BackgroundTransparency = 1,
			UI.StatusIndicator "Dot" { form = "dot" :: "dot", Size = UDim2.fromScale(0.5, 0.5) },
			UI.StatusIndicator "Dash" {
				form = "dash" :: "dash",
				Size = UDim2.fromScale(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
			},
		}
	end, { size = Vector2.new(400, 400) })
	for _, dims in { { 200, 100 }, { 60, 200 }, { 200, 100 } } do
		width:set(dims[1])
		height:set(dims[2])
		t.settle(4)
		local offer = t.get(stage, "Offer", "Frame")
		local dot, dash = t.get(stage, "Dot", "TextLabel"), t.get(stage, "Dash", "TextLabel")
		local label = `{dims[1]}x{dims[2]}`
		local side = math.min(dims[1], dims[2]) / 2
		t.near(label .. " dot width refits", dot.AbsoluteSize.X, side, 0.01)
		t.near(label .. " dot height refits", dot.AbsoluteSize.Y, side, 0.01)
		local dashWidth = math.min(dims[1] / 2, dims[2] / 2 * 3)
		t.near(label .. " dash width refits", dash.AbsoluteSize.X, dashWidth, 0.01)
		t.near(label .. " dash keeps three to one", dash.AbsoluteSize.X, dash.AbsoluteSize.Y * 3, 0.02)
		t.inside(label .. " dot inside the offer", dot, offer, 0.01)
		t.inside(label .. " dash inside the offer", dash, offer, 0.01)
	end
end)

add("status-cutout-hairline", {}, function(t)
	local pixel = themeNamed(t, "pixel_quest")
	local env: { read theme: ThemeCell, read palette: StringCell }
	for _, size in { 8, 10, 11, 13, 16, 40 } do
		for _, form in { "dot", "ring", "square", "dash" } :: { "dash" | "dot" | "ring" | "square" } do
			local label = `{form} {size}`
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, _, e)
				env = e
				return Host.Frame "Offer" {
					Size = UDim2.fromOffset(size * 3, size),
					BackgroundTransparency = 1,
					Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal },
					UI.StatusIndicator "Mark" {
						form = form :: "dash" | "dot" | "ring" | "square",
						diameter = size,
						cutout = true,
					},
					UI.StatusIndicator "Bare" {
						form = form :: "dash" | "dot" | "ring" | "square",
						diameter = size,
					},
				}
			end, { size = Vector2.new(200, 200), theme = pixel, frames = 6 })
			local mark = t.get(stage, "Mark", "TextLabel")
			local bare = t.get(stage, "Bare", "TextLabel")
			local stroke = t.maybe(mark:FindFirstChild("Cutout"), "UIStroke")
			local height = mark.AbsoluteSize.Y
			t.near(label .. " the cutout keeps the footprint width", mark.AbsoluteSize.X, bare.AbsoluteSize.X, 0.01)
			t.near(label .. " the cutout keeps the footprint height", mark.AbsoluteSize.Y, bare.AbsoluteSize.Y, 0.01)
			if form ~= "dash" then
				t.near(label .. " the footprint is the diameter", mark.AbsoluteSize.X, size, 0.01)
			end
			t.check(
				label .. " the cutout is an inner stroke",
				stroke ~= nil and stroke.BorderStrokePosition == Enum.BorderStrokePosition.Inner
			)
			t.check(label .. " the cutout is a one pixel hairline", stroke ~= nil and stroke.Thickness == 1)
			local surface = color(paletteOf(pixel, env.palette:peek()).colors.surface)
			t.check(
				label .. " the cutout paints the surface color",
				stroke ~= nil and sameColor(stroke:GetStyled("Color"), surface)
			)
			local ring = t.maybe(mark:FindFirstChild("Ring"), "UIStroke")
			local used = 1 + (if ring then ring.Thickness else 0)
			t.check(label .. " the mark keeps a visible center", used * 2 < math.min(size, height), { used, size })
			t.cleanup()
		end
	end
end)

return cases
