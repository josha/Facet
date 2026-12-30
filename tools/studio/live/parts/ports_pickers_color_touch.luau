--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local visibleNamed = Kit.visibleNamed
local overlap = Kit.overlap
local sameColor = Kit.sameColor
local partOf = Kit.partOf
local found = Kit.found
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_fields)
local ColorOpen = require(game:GetService("ReplicatedStorage").FacetLive.parts.ports_pickers_color_open)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ColorCell = typeof(require("@repo/tools/typecheck/aliases").ColorCell)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local sameRect = Fields.sameRect
local styled = Fields.styled
local layerOf = Fields.layerOf
local openLater = Fields.openLater
local openNow = Fields.openNow
local ALL_MODES = ColorOpen.ALL_MODES
local colorSpec = ColorOpen.colorSpec
local openPanel = ColorOpen.openPanel
local cases: { Case } = {}

local add = Kit.add(cases)

local function fieldLabel(node: GuiObject): boolean
	return node.Name == "Label"
		and node:IsA("TextButton")
		and not node.Selectable
		and node:FindFirstChild("Title") ~= nil
end

local function strokeOf(node: Instance): UIStroke?
	for _, child in node:GetChildren() do
		if child:IsA("UIStroke") then
			return child
		end
	end
	return nil
end

add("color-plane-layers-and-ring", {}, function(t)
	local value: ColorCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local spec
		spec, value =
			colorSpec(Compose, { label = "Accent", style = "inline" :: "inline", modes = { "spectrum" }, alpha = true })
		return Host.Frame "Box" {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(40, 40),
			Size = UDim2.fromOffset(360, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			UI.ColorPicker "Accent"(spec),
		}
	end, { frames = 20 })
	local root = assert(t.find(stage, "Accent"))
	local plane = partOf(root, "Plane")
	local fieldNode = t.maybe(plane and plane:FindFirstChild("Field"), "Frame")
	local hue = t.maybe(fieldNode and fieldNode:FindFirstChild("Hue"), "Frame")
	local shade = t.maybe(fieldNode and fieldNode:FindFirstChild("Value"), "Frame")
	local surface = t.maybe(plane and plane:FindFirstChild("Surface"), "Frame")
	local ring = t.maybe(plane and plane:FindFirstChild("Ring"), "Frame")
	if
		not found(t, "the plane layers, Surface and Ring were found", { "plane", "hue", "shade", "surface", "ring" }, {
			plane = plane,
			hue = hue,
			shade = shade,
			surface = surface,
			ring = ring,
		})
	then
		return
	end
	t.stable(plane)
	local across = assert(hue):FindFirstChildWhichIsA("UIGradient")
	local down = assert(shade):FindFirstChildWhichIsA("UIGradient")
	local h = assert(value):peek():ToHSV()
	local pure = Color3.fromHSV(h, 1, 1)
	if across and down then
		local keys = across.Color.Keypoints
		t.check(
			"the across layer runs white to the hue",
			sameColor(keys[1].Value, Color3.new(1, 1, 1)) and sameColor(keys[#keys].Value, pure),
			{
				tostring(keys[1].Value),
				tostring(keys[#keys].Value),
				tostring(pure),
			}
		)
		t.check(
			"the across layer is horizontal with two stops",
			across.Rotation == 0 and #keys == 2,
			{ across.Rotation, #keys }
		)
		local fade = down.Transparency.Keypoints
		t.check(
			"the down layer is black fading from transparent at the top to opaque at the bottom",
			down.Rotation == 90
				and sameColor(assert(shade).BackgroundColor3, Color3.new(0, 0, 0))
				and fade[1].Value == 1
				and fade[#fade].Value == 0,
			{ down.Rotation, tostring(assert(shade).BackgroundColor3), fade[1].Value, fade[#fade].Value }
		)
	else
		t.check("both plane layers carry a UIGradient", false)
	end
	t.check(
		"the drag Surface covers the painted plane exactly",
		sameRect(t.rect(assert(surface)), t.rect(assert(plane))),
		{
			surface = t.rect(assert(surface)),
			plane = t.rect(assert(plane)),
		}
	)
	for _, case in
		{
			{ name = "46,125,255", color = Color3.fromRGB(46, 125, 255) },
			{ name = "white", color = Color3.new(1, 1, 1) },
			{ name = "pure red", color = Color3.new(1, 0, 0) },
			{ name = "black", color = Color3.new(0, 0, 0) },
		}
	do
		value:set(case.color)
		t.settle(6)
		local p = t.rect(assert(plane))
		local _, s, v = case.color:ToHSV()
		local cx = assert(assert(ring).AbsolutePosition).X + assert(ring.AbsoluteSize).X / 2
		local cy = assert(ring.AbsolutePosition).Y + assert(ring.AbsoluteSize).Y / 2
		t.check(`{case.name}: the ring shows`, assert(ring).Visible, assert(ring).Visible)
		t.inside(`{case.name}: the whole ring stays on the plane`, assert(ring), assert(plane), 0.5)
		t.near(
			`{case.name}: the ring sits over the colour's brightness`,
			cy,
			p.y + math.clamp((1 - v) * p.h, 10, p.h - 10),
			1
		)
		if case.name ~= "black" then
			t.near(
				`{case.name}: the ring sits over the colour's saturation`,
				cx,
				p.x + math.clamp(s * p.w, 10, p.w - 10),
				1
			)
		end
	end
	local rings = t.all(root, "Ring")
	t.check("the plane, hue strip and opacity strip each carry a ring", #rings >= 3, #rings)
	for index, node in rings do
		local outer = strokeOf(node)
		local band = node:FindFirstChild("Band")
		local middle = if band then strokeOf(band) else nil
		local inner = t.maybe(band and band:FindFirstChild("Inner"), "Frame")
		local hairline = if inner then strokeOf(inner) else nil
		local ok = outer ~= nil
			and middle ~= nil
			and hairline ~= nil
			and sameColor(styled(outer, "Color"), Color3.new(0, 0, 0))
			and styled(outer, "Thickness") == 1
			and sameColor(styled(middle, "Color"), Color3.new(1, 1, 1))
			and styled(middle, "Thickness") == 3
			and sameColor(styled(hairline, "Color"), Color3.new(0, 0, 0))
			and styled(hairline, "Thickness") == 1
		t.check(
			`ring {index} ({node.Parent and node.Parent.Name}) is black hairline, white 3 px band, black hairline`,
			ok,
			{
				outer = outer and { tostring(styled(outer, "Color")), styled(outer, "Thickness") },
				middle = middle and { tostring(styled(middle, "Color")), styled(middle, "Thickness") },
				inner = hairline and { tostring(styled(hairline, "Color")), styled(hairline, "Thickness") },
			}
		)
	end
	t.note(
		"not checked",
		"banding and ring legibility are pixels; a screen capture must confirm them. Drag tracking needs a pointer drag."
	)
end)

add("color-touch-bubble-room", {}, function(t)
	t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, orientation = Enum.ScreenOrientation.Portrait })
	t.note("preferred input", tostring(game:GetService("UserInputService").PreferredInput))
	local inlineValue: ColorCell?
	local sheetValue: ColorCell?
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local inlineSpec, sheetSpec
		inlineSpec, inlineValue =
			colorSpec(Compose, { style = "inline" :: "inline", modes = { "spectrum" }, alpha = true })
		sheetSpec, sheetValue =
			colorSpec(Compose, { modes = { "spectrum" }, alpha = true, isPresented = openLater(Compose) })
		return Host.Frame "Column" {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(16, 16),
			Size = UDim2.new(1, -32, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Host.UIListLayout { Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder },
			Host.Frame "SheetBox" {
				LayoutOrder = 1,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(44, 44),
				UI.ColorPicker "Sheet"(sheetSpec),
			},
			UI.ColorPicker "Inline"(inlineSpec),
		}
	end, { frames = 20 })
	openNow(t)
	local layer = layerOf(stage)
	assert(inlineValue):set(Color3.new(1, 1, 1))
	assert(sheetValue):set(Color3.new(1, 1, 1))
	t.settle(8)
	local sheetModal = visibleNamed(t, assert(layer), "ColorPickerModal")
	local inlineRoot = t.find(stage, "Inline")
	for _, entry in
		{
			{ name = "inline", root = inlineRoot, panel = partOf(inlineRoot, "Panel") },
			{ name = "sheet", root = sheetModal, panel = if sheetModal then partOf(sheetModal, "Panel") else nil },
		}
	do
		if
			not found(t, `{entry.name}: panel found`, { "root", "panel" }, { root = entry.root, panel = entry.panel })
		then
			continue
		end
		t.stable(entry.panel)
		local bubbles = t.all(assert(entry.panel), "Bubble")
		local owners = {}
		for _, bubble in bubbles do
			table.insert(owners, if bubble.Parent then bubble.Parent.Name else "?")
		end
		t.check(`{entry.name}: the hue and opacity bubbles exist`, #bubbles >= 2, owners)
		t.check(
			`{entry.name}: no plane bubble is built in the panel before a drag`,
			table.find(owners, "Plane") == nil,
			owners
		)
		for _, bubble in bubbles do
			local owner = if bubble.Parent then bubble.Parent.Name else "?"
			local b = t.rect(t.as(bubble, "Frame"))
			local seen = t.clipped(t.as(bubble, "Frame"))
			t.inside(
				`{entry.name} {owner} bubble at the top edge stays inside the panel`,
				t.as(bubble, "Frame"),
				assert(entry.panel),
				1
			)
			t.inside(`{entry.name} {owner} bubble stays on screen`, t.as(bubble, "Frame"), assert(layer), 1)
			t.check(
				`{entry.name} {owner} bubble is not clipped by the panel body`,
				seen ~= nil and math.abs(seen.w - b.w) <= 0.5 and math.abs(seen.h - b.h) <= 0.5,
				{ bubble = b, seen = seen }
			)
		end
	end
	t.note(
		"measured without a drag",
		"bubbles are laid out while hidden; their Visible needs a touch drag, which the input tools cannot send"
	)
	t.note(
		"not checked",
		"the plane bubble is built in the overlay layer only during a touch drag, which the input tools cannot send"
	)
end)

add("color-phone-sheet-apply-on-screen", {}, function(t)
	for _, turn in
		{
			{ name = "portrait", orientation = Enum.ScreenOrientation.Portrait },
			{ name = "landscape", orientation = Enum.ScreenOrientation.LandscapeRight },
		}
	do
		t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, orientation = turn.orientation })
		local opens: { [string | number]: BooleanCell } = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local children: { Child } = {
				Host.UIListLayout {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 16),
					SortOrder = Enum.SortOrder.LayoutOrder,
				},
			}
			for index, mode in ALL_MODES do
				opens[mode] = Compose.cell(false)
				table.insert(
					children,
					UI.ColorPicker((colorSpec(Compose, {
						LayoutOrder = index,
						modes = { mode },
						draft = true,
						isPresented = opens[mode],
					})), `Well{index}`)
				)
			end
			return Host.Frame "Wells" {
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.new(1, -32, 0, 44),
				table.unpack(children),
			}
		end, { frames = 20 })
		local layer = layerOf(stage)
		for index, mode in ALL_MODES do
			local where = `{turn.name} {mode}`
			local root = t.get(stage, `Well{index}`, "Frame")
			local well = partOf(root, "Well")
			opens[mode]:set(true)
			local panel = openPanel(t, layer)
			local apply = if panel then visibleNamed(t, panel, "Apply") else nil
			local readout = if panel then partOf(panel, "Readout") else nil
			if
				found(
					t,
					`{where}: panel, Apply and Readout were found`,
					{ "panel", "apply", "readout", "well" },
					{ panel = panel, apply = apply, readout = readout, well = well }
				)
			then
				local placement = root:GetAttribute("placement")
				t.note(`{where} placement`, placement)
				t.note(`{where} layer and input`, {
					assert(layer).AbsoluteSize,
					game:GetService("UserInputService").PreferredInput,
				})
				t.inside(`{where}: the panel stays inside the screen`, assert(panel), assert(layer), 1)
				if turn.name == "portrait" then
					t.check(`{where}: the panel is a sheet`, placement == "sheet", placement)
					local nodes: { GuiObject } = { assert(apply), assert(readout) }
					for _, node in nodes do
						local seen = t.clipped(node)
						t.check(
							`{where}: {node.Name} is fully on screen`,
							seen ~= nil and math.abs(seen.h - node.AbsoluteSize.Y) <= 0.5,
							seen
						)
						t.inside(`{where}: {node.Name} inside the screen`, node, assert(layer), 1)
					end
					local small = {}
					for _, node in assert(panel):GetDescendants() do
						if
							node:IsA("GuiObject")
							and t.visible(node)
							and t.clipped(node) ~= nil
							and (node:IsA("GuiButton") or node.Name == "Track" or node.Name == "Input" or node.Name == "Surface")
							and not fieldLabel(node)
							and (node.AbsoluteSize.X < 43.5 or node.AbsoluteSize.Y < 43.5)
						then
							table.insert(small, { node.Name, node.AbsoluteSize })
						end
					end
					t.check(`{where}: every target is at least 44x44`, #small == 0, small)
				else
					t.check(
						`{where}: the anchored panel does not cover the well`,
						not overlap(t.rect(assert(panel)), t.rect(assert(well))),
						{
							panel = t.rect(assert(panel)),
							well = t.rect(assert(well)),
						}
					)
					local seen = t.clipped(assert(apply))
					t.check(
						`{where}: Apply is at least 44 px tall`,
						assert(apply).AbsoluteSize.Y >= 43.5,
						assert(apply).AbsoluteSize
					)
					t.check(
						`{where}: Apply is fully on screen`,
						seen ~= nil and math.abs(seen.h - assert(apply).AbsoluteSize.Y) <= 0.5,
						seen
					)
					t.inside(`{where}: Apply inside the screen`, assert(apply), assert(layer), 1)
					local small = {}
					for _, node in assert(panel):GetDescendants() do
						if
							node:IsA("GuiObject")
							and t.visible(node)
							and t.clipped(node) ~= nil
							and (node:IsA("GuiButton") or node.Name == "Track" or node.Name == "Input" or node.Name == "Surface")
							and not fieldLabel(node)
							and (node.AbsoluteSize.X < 43.5 or node.AbsoluteSize.Y < 43.5)
						then
							table.insert(small, { node.Name, node.AbsoluteSize })
						end
					end
					t.check(`{where}: every target is at least 44x44`, #small == 0, small)
				end
			end
			opens[mode]:set(false)
			t.settle(8)
		end
		t.cleanup()
	end
end)

return { cases = cases }
