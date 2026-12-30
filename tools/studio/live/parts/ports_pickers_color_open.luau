--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local visibleNamed = Kit.visibleNamed
local overlap = Kit.overlap
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
type ColorPickerMode = typeof(require("@repo/tools/typecheck/aliases").ColorPickerMode)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ColorCell = typeof(require("@repo/tools/typecheck/aliases").ColorCell)
type ColorPickerProps = typeof(require("@repo/tools/typecheck/aliases").ColorPickerProps)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local themeNamed = Fields.themeNamed
local cases: { Case } = {}

local add = Kit.add(cases)

add("picker-segmented-live", {}, function(t)
	for _, themeName in { "Neutral", "PixelQuest" } do
		local package = themeNamed(t, themeName)
		if not package then
			t.note(`{themeName}`, "theme package is not in ReplicatedStorage.FacetThemes; skipped")
			continue
		end
		local stage = t.openScenario("selection_controls", { size = Vector2.new(1280, 720), theme = package })
		local strip = t.maybe(t.find(stage, "Laps"), "GuiBase2d")
		local segments: { [string]: GuiObject? } = {}
		for _, key in { "3", "5", "10" } do
			segments[key] = t.maybe(strip and strip:FindFirstChild(key), "GuiObject")
		end
		if
			not found(
				t,
				`{themeName}: the lap strip and its three segments were found`,
				{ "strip", "three", "five", "ten" },
				{
					strip = strip,
					three = segments["3"],
					five = segments["5"],
					ten = segments["10"],
				}
			)
		then
			t.cleanup()
			continue
		end
		t.stable(strip)
		local list: { GuiObject } = { assert(segments["3"]), assert(segments["5"]), assert(segments["10"]) }
		for _, segment in list do
			t.check(
				`{themeName} segment {segment.Name} is shorter than 44 px`,
				t.as(segment, "GuiBase2d").AbsoluteSize.Y < 44,
				t.as(segment, "GuiBase2d").AbsoluteSize.Y
			)
			t.check(
				`{themeName} segment {segment.Name} is at least 44 px wide`,
				t.as(segment, "GuiBase2d").AbsoluteSize.X >= 43.5,
				t.as(segment, "GuiBase2d").AbsoluteSize.X
			)
		end
		for index = 1, 2 do
			t.check(
				`{themeName}: segments {list[index].Name} and {list[index + 1].Name} do not share a pixel`,
				not overlap(t.rect(list[index]), t.rect(list[index + 1])),
				{ t.rect(list[index]).r, t.rect(list[index + 1]).x }
			)
		end
		local sizes = package.metrics and package.metrics.controlSizes
		local compactSize = sizes and sizes.compact
		local compact = if compactSize then compactSize.height else 36
		local inset = list[1].AbsolutePosition.Y - assert(strip).AbsolutePosition.Y
		t.check(`{themeName}: the compact strip keeps its track inset`, inset >= 3 and inset <= 4, inset)
		local captionHeight = 0
		for _, segment in list do
			captionHeight = math.max(captionHeight, math.ceil(t.as(segment, "TextButton").TextBounds.Y))
			local label = partOf(segment, "Label") or segment
			local textNode: TextLabel | TextButton = if label:IsA("TextLabel") then label else t.as(label, "TextButton")
			t.check(
				`{themeName}: segment {segment.Name} caption fits`,
				t.fits(textNode),
				{ textNode.TextBounds, textNode.AbsoluteSize }
			)
			t.inside(`{themeName}: segment {segment.Name} stays inside the strip`, segment, assert(strip), 0.5)
			t.near(
				`{themeName}: segment {segment.Name} has the top inset`,
				t.as(segment, "GuiBase2d").AbsolutePosition.Y - assert(strip).AbsolutePosition.Y,
				inset,
				0.5
			)
			t.near(
				`{themeName}: segment {segment.Name} has the bottom inset`,
				assert(strip).AbsolutePosition.Y
					+ assert(strip).AbsoluteSize.Y
					- t.as(segment, "GuiBase2d").AbsolutePosition.Y
					- t.as(segment, "GuiBase2d").AbsoluteSize.Y,
				inset,
				0.5
			)
		end
		local recipe = package.chrome and package.chrome.control
		local height = compact
		if recipe and recipe.kind ~= "native" and recipe.kind ~= "none" then
			local contentInsets: { top: number?, bottom: number? } = recipe.contentInsets or {}
			local chromeHeight = math.max(0, contentInsets.top or 0) + math.max(0, contentInsets.bottom or 0)
			height = math.max(height, captionHeight + chromeHeight + 2 * inset)
		end
		t.near(
			`{themeName}: the compact strip matches its caption and chrome budget`,
			assert(strip).AbsoluteSize.Y,
			height,
			0.5
		)
		local corners = t.maybe(assert(assert(strip):FindFirstChild("Corners")), "UICorner")
		t.check(
			`{themeName}: the strip has pill ends`,
			corners ~= nil and corners.CornerRadius.Scale == 1,
			corners and corners.CornerRadius
		)
		t.check(
			`{themeName}: the strip is stroked`,
			assert(strip):HasTag("facet-segmented-stroke"),
			assert(strip):GetTags()
		)
		t.check(
			`{themeName}: the selected segment 5 is marked current`,
			assert(segments["5"]):HasTag("facet-segment-current"),
			assert(segments["5"]):GetTags()
		)
		local fill = assert(segments["5"]):FindFirstChildWhichIsA("UICorner")
		t.note(
			`{themeName} selected segment corner`,
			if fill then fill.CornerRadius else "no UICorner instance; read the StyleSheet rule"
		)
		t.cleanup()
	end
	t.note("not checked", "the hairline stroke weight and the fill silhouette are paint; confirm on a screen capture")
end)

local ALL_MODES: { ColorPickerMode } = { "swatches", "spectrum", "sliders", "brick" }

type ColorExtra = {
	read value: Color3?,
	read alpha: boolean?,
	read modes: index<ColorPickerProps, "modes">,
	read isPresented: index<ColorPickerProps, "isPresented">,
	read label: index<ColorPickerProps, "label">,
	read style: index<ColorPickerProps, "style">,
	read draft: index<ColorPickerProps, "draft">,
	read LayoutOrder: number?,
}

local function colorSpec(Compose: ComposeModule, extra: ColorExtra): (ColorPickerProps, ColorCell)
	local initial: Color3 = extra.value or Color3.fromRGB(46, 125, 255)
	local value: ColorCell = Compose.cell(initial)
	local spec: ColorPickerProps = {
		value = value,
		onChange = function(next: Color3)
			value:set(next)
		end,
		modes = extra.modes,
		isPresented = extra.isPresented,
		label = extra.label,
		style = extra.style,
		draft = extra.draft,
		LayoutOrder = extra.LayoutOrder,
	}
	if extra.alpha then
		local alpha: NumberCell = Compose.cell(1)
		spec.alpha = alpha
		spec.onAlphaChange = function(next: number)
			alpha:set(next)
		end
	end
	return spec, value
end

local function openPanel(t: LiveTest, layer: Instance?)
	t.settle(12)
	local modal = visibleNamed(t, assert(layer), "ColorPickerModal")
	local panel = if modal then visibleNamed(t, modal, "Panel") else nil
	if panel then
		t.stable(panel)
	end
	return panel
end

add("color-open-readiness", {}, function(t)
	t.device({ device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	local present: ((boolean) -> ())? = nil
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local opened = Compose.cell(false)
		present = function(value: boolean)
			opened:set(value)
		end
		return Host.Frame "WellHost" {
			Size = UDim2.new(1, -32, 0, 44),
			Position = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 1,
			UI.ColorPicker {
				label = "Accent",
				value = Compose.cell(Color3.fromRGB(60, 94, 246)),
				isPresented = opened,
			},
		}
	end, { size = Vector2.new(390, 844), environment = { preferredInput = "Touch" } })
	for attempt = 1, 3 do
		local started = os.clock()
		assert(present)(true)
		local constructed = (os.clock() - started) * 1000
		local panel = assert(stage:FindFirstChild("Panel", true)) :: Frame
		local swatches = assert(panel:FindFirstChild("Swatches", true))
		local original: { Instance } = swatches:GetChildren()
		local ready = 0
		for frame = 1, 12 do
			t.settle(1)
			if panel:FindFirstChild("Fade") == nil then
				ready = frame
				break
			end
		end
		local visibleMs = (os.clock() - started) * 1000
		t.check("picker reveals without the readiness timeout", ready > 0 and ready <= 8, ready)
		t.note(`open {attempt}`, { constructMs = constructed, visibleMs = visibleMs, frames = ready })
		local stablePosition, stableSize = panel.AbsolutePosition, panel.AbsoluteSize
		for _ = 1, 6 do
			t.settle(1)
			t.check(
				"revealed panel does not move",
				panel.AbsolutePosition == stablePosition and panel.AbsoluteSize == stableSize
			)
		end
		for _, child in original do
			if child:IsA("TextButton") then
				t.check("initial phone swatches survive layout", child.Parent == swatches, child.Name)
			end
		end
		assert(present)(false)
		t.settle(3)
		t.check("close releases the panel", stage:FindFirstChild("Panel", true) == nil)
	end
end)

add("color-first-visit", {}, function(t)
	t.device({ device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait })
	type Virtual = {
		SendMousePosition: (Virtual, Vector2) -> (),
		SendMouseButton: (Virtual, Vector2, Enum.UserInputType, boolean) -> (),
	}
	local input = game:GetService("UserInputService")
	local service = (input) :: { CreateVirtualInput: (UserInputService) -> Virtual }
	local virtual = service.CreateVirtualInput(input)
	local inset = GuiService:GetGuiInset()
	local seen: Vector2? = nil
	local connection = input.InputBegan:Connect(function(event)
		seen = Vector2.new(event.Position.X, event.Position.Y)
	end)
	local probe = Vector2.new(8, 160)
	virtual:SendMousePosition(probe)
	virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
	t.settle(2)
	virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
	t.settle(2)
	connection:Disconnect()
	if seen then
		inset = probe - seen
	end
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame {
			Size = UDim2.new(1, -32, 0, 44),
			Position = UDim2.fromOffset(16, 16),
			UI.ColorPicker { label = "Accent", value = Compose.cell(Color3.fromRGB(60, 94, 246)), isPresented = true },
		}
	end, { size = Vector2.new(390, 844), environment = { preferredInput = "Touch" } })
	local panel = assert(stage:FindFirstChild("Panel", true)) :: Frame
	t.stable(panel)
	local position, size = panel.AbsolutePosition, panel.AbsoluteSize
	local swatches = panel:FindFirstChild("Swatches", true)
	local rgb = panel:FindFirstChild("FieldR", true)
	for _, visit in
		{
			{ "Modes", "spectrum", "ShowSpectrum" },
			{ "Modes", "sliders", "ShowSliders" },
			{ "Modes", "swatches", "ShowSwatches" },
			{ "Format", "hsv", "FieldsHSV" },
			{ "Format", "hex", "FieldsHex" },
			{ "Format", "rgb", "FieldsRGB" },
		}
	do
		local picker = assert(panel:FindFirstChild(visit[1], true))
		local button = assert(visibleNamed(t, picker, visit[2]), `visible {visit[2]} option was not found`) :: GuiButton
		local activated = false
		local activation = button.Activated:Connect(function()
			activated = true
		end)
		local point = button.AbsolutePosition + button.AbsoluteSize / 2 + inset
		point = Vector2.new(math.floor(point.X + 0.5), math.floor(point.Y + 0.5))
		virtual:SendMousePosition(point)
		virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
		t.settle(1)
		local started = os.clock()
		virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
		local ready = 0
		for frame = 1, 12 do
			t.settle(1)
			local content = panel:FindFirstChild(visit[3], true) :: GuiObject?
			if
				content
				and #content:GetChildren() > 0
				and content.AbsoluteSize.Y > 0
				and (if content:IsA("CanvasGroup") then content.GroupTransparency == 0 else content.Visible)
			then
				ready = frame
				break
			end
		end
		activation:Disconnect()
		t.check(`{visit[2]} receives native activation`, activated)
		t.note(visit[2], { visibleMs = (os.clock() - started) * 1000, frames = ready })
		t.check(`{visit[2]} appears after native input`, ready > 0 and ready <= 8, ready)
		t.settle(6)
		t.check(`{visit[2]} keeps the panel steady`, panel.AbsolutePosition == position and panel.AbsoluteSize == size)
	end
	t.check("returning retains the swatches", panel:FindFirstChild("Swatches", true) == swatches)
	t.check("returning retains the RGB fields", panel:FindFirstChild("FieldR", true) == rgb)
end)

return { ALL_MODES = ALL_MODES, cases = cases, colorSpec = colorSpec, openPanel = openPanel }
