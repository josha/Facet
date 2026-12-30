--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local Panels = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_themes_panels)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type ThemeCell = typeof(require("@repo/tools/typecheck/aliases").ThemeCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Use = Panels.Use

local themeNamed = Panels.themeNamed
local sameColor = Panels.sameColor
local cases: { Case } = Kit.joined({ Panels.cases })

local add = Kit.add(cases)

local function color(value: { read r: number, read g: number, read b: number }): Color3
	return Color3.new(value.r, value.g, value.b)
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
