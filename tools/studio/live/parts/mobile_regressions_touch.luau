--!strict
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type RadialMenuBuilder = typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder)
type StringRadialSpec = typeof(require("@repo/tools/typecheck/aliases").StringRadialSpec)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local function register(case: Case)
	table.insert(cases, case)
end

local function pointer(t: LiveTest)
	local virtual = UserInputService:CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	local inset = GuiService:GetGuiInset()
	local seen
	local connection = UserInputService.InputBegan:Connect(function(input)
		seen = Vector2.new(input.Position.X, input.Position.Y)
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
	return virtual, inset
end

local function painted(node: GuiObject): boolean
	local current: Instance? = node
	while current do
		if current:IsA("GuiObject") and not current.Visible then
			return false
		end
		if current:IsA("CanvasGroup") and current.GroupTransparency >= 0.999 then
			return false
		end
		local fade = current:FindFirstChild("FadePaint")
		if fade and fade:IsA("UIGradient") and fade.Transparency.Keypoints[1].Value >= 0.999 then
			return false
		end
		current = current.Parent
	end
	return true
end

local function sample(t: LiveTest, root: Instance, name: string)
	local frames: { { [TextButton | TextLabel]: { Vector2 } } } = {}
	for _ = 1, 40 do
		RunService.RenderStepped:Wait()
		local frame: { [TextButton | TextLabel]: { Vector2 } } = {}
		for _, node in root:GetDescendants() do
			if (node:IsA("TextButton") or node:IsA("TextLabel")) and node.Text ~= "" and painted(node) then
				frame[node] = { node.AbsolutePosition, node.AbsoluteSize, node.TextBounds }
			end
		end
		table.insert(frames, frame)
	end
	if name == "Motion picker" or name == "Colour picker" then
		local notes = {}
		for index, frame in frames do
			local paintedText = {}
			for node, bounds in frame do
				table.insert(paintedText, {
					path = node:GetFullName(),
					text = node.Text,
					position = bounds[1],
					size = bounds[2],
					textBounds = bounds[3],
				})
			end
			table.insert(notes, { frame = index, text = paintedText })
		end
		t.note(if name == "Motion picker" then "segmented opening frames" else "colour opening frames", notes)
	end
	local last = frames[#frames]
	local largest, measured = 0, 0
	for _, frame in frames do
		for node, before in frame do
			local after = last[node]
			if after then
				measured += 1
				for index = 1, 3 do
					largest = math.max(largest, (before[index] - after[index]).Magnitude)
				end
			end
		end
	end
	t.check(name .. " sampled visible text", measured > 0, measured)
	t.check(name .. " visible text stays in its final layout", largest <= 1, largest)
end

register({
	id = "search-accessory-layout",
	run = function(t: LiveTest)
		for _, theme in t.themes do
			local stage = t.mount(function(UI: FacetControls, _, C: ComposeModule)
				return UI.TextInput "Search" {
					value = C.cell("Mint"),
					presentation = "search",
				}
			end, { theme = theme.package, size = Vector2.new(390, 740), environment = { preferredInput = "Touch" } })
			local field, icon, clear =
				t.get(stage, "Field", "TextBox"),
				t.get(stage, "SearchIcon", "ImageLabel"),
				t.get(stage, "Clear", "TextButton")
			local f, i, c = t.rect(field), t.rect(icon), t.rect(clear)
			t.check(theme.name .. " editor clears search icon", f.x >= i.r, { editor = f, icon = i })
			t.check(theme.name .. " editor clears clear button", f.r <= c.x, { editor = f, clear = c })
			t.check(theme.name .. " editor has usable width", f.w >= 180, f.w)
			t.cleanup()
		end
	end,
})

register({
	id = "segmented-opening-layout",
	run = function(t: LiveTest)
		local stage = t.mount(function(UI: FacetControls, _, C: ComposeModule)
			return UI.Picker "Motion" {
				label = "Motion",
				style = "segmented",
				selected = C.cell("device"),
				options = {
					{ value = "device", label = "Device" },
					{ value = "normal", label = "Normal" },
					{ value = "limited", label = "Limited" },
					{ value = "none", label = "None" },
				},
			}
		end, { size = Vector2.new(350, 740), frames = 0 })
		sample(t, stage, "Motion picker")
	end,
})

register({
	id = "colour-opening-layout",
	run = function(t: LiveTest)
		local open: BooleanCell
		local stage = t.mount(function(UI: FacetControls, _, C: ComposeModule)
			open = C.cell(false)
			return UI.ColorPicker "Colour" {
				value = C.cell(Color3.new(1, 0, 0)),
				onChange = function() end,
				isPresented = open,
				onPresentedChange = function(value: boolean)
					open:set(value)
				end,
			}
		end, { size = Vector2.new(390, 740), environment = { preferredInput = "Touch" } })
		open:set(true)
		sample(t, assert(t.find(stage, "ColorPickerModal")), "Colour picker")
		t.check("scrim has no native border", t.get(stage, "Scrim", "ScrollingFrame").BorderSizePixel == 0)
	end,
})

register({
	id = "files-auxiliary-panes",
	run = function(t: LiveTest)
		for _, theme in t.themes do
			if theme.name ~= "Neutral" and theme.name ~= "pixel_quest" then
				continue
			end
			local model: { linked: BooleanCell, transfers: BooleanCell, editingEnabled: BooleanCell }
			local size = t.Facet.Compose.cell(Vector2.new(390, 740))
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
				local built = t.scenario("collection_workbench").build(t.context(UI, Host, C, env))
				model = built.model
				return built.screen()
			end, { theme = theme.package, size = size, environment = { preferredInput = "Touch" } })
			model.linked:set(true)
			model.transfers:set(true)
			t.settle(20)
			t.check(
				theme.name .. " enabling views keeps Files visible",
				t.visible(assert(t.find(stage, "PrimaryView")))
			)
			t.check(
				theme.name .. " empty Inbox does not replace Files",
				not t.visible(assert(t.find(stage, "InboxView")))
			)
			model.transfers:set(false)
			size:set(Vector2.new(844, 390))
			t.settle(20)
			local linked = assert(t.find(stage, "LinkedView"))
			t.check(theme.name .. " landscape linked view is visible", t.visible(linked))
			local header = t.get(linked, "Header", "ScrollingFrame")
			local name = t.as(header:FindFirstChild("name"), "Frame")
			t.check(theme.name .. " file column keeps its minimum", name.AbsoluteSize.X >= 259, name.AbsoluteSize)
			local details = t.get(linked, "Details", "TextButton")
			t.check(
				theme.name .. " field details have a distinct name",
				details:GetAttribute("label") == "Show details"
			)
			local actions = t.get(linked, "CellActions", "TextButton")
			local host = actions.Parent
			model.editingEnabled:set(false)
			t.settle(10)
			t.check(theme.name .. " read-only rows hide editing actions", actions.Parent == nil or not actions.Visible)
			t.near(
				theme.name .. " read-only rows reclaim action space",
				t.as(t.as(host, "Frame"):FindFirstChild("Content"), "Frame").AbsoluteSize.X,
				t.as(host, "Frame").AbsoluteSize.X
			)
			t.check(theme.name .. " read-only rows retain information", t.visible(details))
			model.editingEnabled:set(true)
			t.settle(10)
			t.check(theme.name .. " editable rows restore actions", actions.Visible and actions.AbsoluteSize.X >= 44)
			t.cleanup()
		end
	end,
})

register({
	id = "radial-touch-origin",
	run = function(t: LiveTest)
		local stage = t.mount(function(UI: FacetControls)
			local spec: StringRadialSpec = {
				label = "Quick actions",
				Position = UDim2.fromOffset(24, 240),
				items = {
					{ id = "gear", label = "Gear" },
					{ id = "edit", label = "Edit" },
					{ id = "flag", label = "Flag" },
					{ id = "trash", label = "Trash" },
				},
			}
			local build: RadialMenuBuilder = UI.RadialMenu
			return build<<string>>(spec, "Quick")
		end, { size = Vector2.new(390, 740), motionLevel = "normal", environment = { preferredInput = "Touch" } })
		local launcher = t.get(stage, "Launcher", "TextButton")
		local virtual, inset = pointer(t)
		local point = launcher.AbsolutePosition + launcher.AbsoluteSize / 2 + inset
		virtual:SendMousePosition(point)
		t.settle(2)
		virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
		local frames = {}
		local samples = {}
		for index = 1, 40 do
			RunService.RenderStepped:Wait()
			local center = t.maybe(t.find(stage, "Center"), "TextButton")
			if center and t.visible(center) then
				local at = center.AbsolutePosition + center.AbsoluteSize / 2
				table.insert(frames, at)
				local gear = t.maybe(t.find(stage, "gear"), "TextButton")
				table.insert(samples, {
					frame = index,
					center = { at.X, at.Y },
					form = if gear and gear.Size.X.Scale == 1 then "list" else "ring",
				})
			end
			if index == 5 then
				virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
			end
		end
		t.check("real pointer press opened the radial menu", #frames >= 30, #frames)
		local shift = 0
		for _, at in frames do
			shift = math.max(shift, (at - frames[#frames]).Magnitude)
		end
		t.note("radial center frames", samples)
		t.check("center stays fixed through press and release", shift <= 1, shift)
	end,
})

return { cases = cases, pointer = pointer }
