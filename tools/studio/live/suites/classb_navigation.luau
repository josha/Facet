--!strict
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type VectorCell = typeof(require("@repo/tools/typecheck/aliases").VectorCell)
type PathCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ NavigationEntry }>>({}))
type StringListCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ string }>>({}))
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type Destination = typeof(require("@repo/tools/typecheck/aliases").Destination)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type NavigationStackSpec = typeof(require("@repo/tools/typecheck/aliases").NavigationStackSpec)
type ProgressViewProps = typeof(require("@repo/tools/typecheck/aliases").ProgressViewProps)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

type Case = typeof(require("@repo/tools/typecheck/live").Case)
type MountSize = typeof(require("@repo/tools/typecheck/live").MountOptions.size)
type Pager = { pageNodes: { [string]: GuiObject }, selection: StringCell }
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local function interactive<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () }
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps })
end

local function tagged(root: Instance, tag: string): { Instance }
	local out: { Instance } = {}
	for _, node in root:GetDescendants() do
		if node:HasTag(tag) then
			table.insert(out, node)
		end
	end
	return out
end

local function sheetRule(stage: Instance, selector: string): { [string]: unknown }?
	local gui = stage:FindFirstAncestorWhichIsA("ScreenGui")
	local link: StyleLink? = if gui then gui:FindFirstChildWhichIsA("StyleLink") :: StyleLink? else nil
	local sheet: Instance? = if link and link.StyleSheet
		then link.StyleSheet
		elseif gui then gui:FindFirstChildWhichIsA("StyleSheet")
		else nil
	if not sheet then
		return nil
	end
	local found: { [string]: unknown }? = nil
	for _, node in sheet:GetDescendants() do
		local matches = false
		if node:IsA("StyleRule") then
			for part in string.gmatch(node.Selector, "[^,]+") do
				matches = matches or string.match(part, "^%s*(.-)%s*$") == selector
			end
		end
		if node:IsA("StyleRule") and matches then
			local properties: { [string]: unknown } = {}
			found = properties
			for key, value in node:GetProperties() do
				local token = if type(value) == "string" and string.sub(value, 1, 1) == "$"
					then sheet:GetAttribute(string.sub(value, 2))
					else nil
				properties[key] = if token ~= nil then token else value
			end
		end
	end
	return found
end

local function shown(node: Instance): boolean
	local at: Instance? = node
	while at and at:IsA("GuiObject") do
		if at:GetStyled("Visible") == false then
			return false
		end
		at = at.Parent
	end
	return true
end

local function themed(t: LiveTest, name: string): LiveTheme?
	for _, entry in t.themes do
		if entry.name == name then
			return entry.package
		end
	end
	return nil
end

add("billboard-nameplate", {}, function(t)
	local Facet = t.Facet
	local Compose: ComposeModule = Facet.Compose
	local camera = workspace.CurrentCamera
	local part = Instance.new("Part")
	part.Name = "ClassbNameplateAnchor"
	part.Anchored = true
	part.CanCollide = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = camera.CFrame * CFrame.new(0, 0, -12)
	part.Parent = workspace
	local runtime: ComposeRuntime = Facet.Roblox.createRuntime()
	local Host = (runtime.constructors :: unknown) :: RobloxHost
	local UI = Facet.controls(runtime)
	local health = Compose.cell("100")
	local billboard: BillboardGui
	local stop = runtime.mount(function()
		local sheet = Facet.themes.createStyleSheet(runtime)
		billboard = Host.BillboardGui "Nameplate" {
			Adornee = part,
			AlwaysOnTop = true,
			Size = UDim2.fromOffset(300, 96),
			ResetOnSpawn = false,
			sheet,
			Host.StyleLink { StyleSheet = Compose.static(sheet) },
			UI.VStack "Plate" {
				padding = 8,
				gap = 4,
				width = "fill" :: "fill",
				height = "fill" :: "fill",
				UI.Text "Name" { text = "Razz Raccoon", TextSize = 18 },
				UI.Text "Health" { text = health, TextSize = 14 },
			},
		}
		return billboard
	end, Players.LocalPlayer:WaitForChild("PlayerGui"))
	t.settle(10)
	local plate = billboard:FindFirstChild("Plate")
	local name = (plate and plate:FindFirstChild("Name")) :: TextLabel?
	local label = (plate and plate:FindFirstChild("Health")) :: TextLabel?
	t.check("the nameplate mounts in a BillboardGui", name ~= nil and label ~= nil)
	if name and label then
		local origin = billboard.AbsolutePosition
		t.near("the billboard canvas is 300 wide", billboard.AbsoluteSize.X, 300, 0.5)
		t.near("the billboard canvas is 96 tall", billboard.AbsoluteSize.Y, 96, 0.5)
		t.near("the name sits 8 px from the leading edge", name.AbsolutePosition.X - origin.X, 8, 0.5)
		t.near("the name sits 8 px from the top edge", name.AbsolutePosition.Y - origin.Y, 8, 0.5)
		t.check(
			"the name fits in 300 - 16 px",
			name.AbsoluteSize.X <= 284.5 and t.fits(name),
			{ name.AbsoluteSize, name.TextBounds }
		)
		t.near(
			"the health line follows 4 px below the name",
			label.AbsolutePosition.Y - (name.AbsolutePosition.Y + name.AbsoluteSize.Y),
			4,
			0.5
		)
		local before = #billboard:GetDescendants()
		local created = 0
		local connection = billboard.DescendantAdded:Connect(function()
			created += 1
		end)
		health:set("87")
		t.settle(4)
		connection:Disconnect()
		t.check("the health update writes the text", label.ContentText == "87", label.ContentText)
		t.check("the same label instance shows the new value", (plate :: Instance):FindFirstChild("Health") == label)
		t.check(
			"the update creates no instance",
			created == 0 and #billboard:GetDescendants() == before,
			{ created, before, #billboard:GetDescendants() }
		)
		t.near(
			"the name keeps its place after the update",
			name.AbsolutePosition.X - billboard.AbsolutePosition.X,
			8,
			0.5
		)
	end
	stop()
	runtime:dispose()
	part:Destroy()
end)

local function strip(t: LiveTest, control: number, corners: ("pill" | "square")?): (Frame, Instance?)
	local Facet = t.Facet
	local definition: ThemeDefinition = {
		identity = { id = `classb-radius-{control}` },
		metrics = { radii = { control = control, panel = 12, pill = 999 } },
	}
	local package = assert((Facet.themes.define(definition)))
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local props: StringPickerSpec = {
			selected = Compose.cell("a"),
			style = "segmented" :: "segmented",
			corners = corners,
			Size = UDim2.fromOffset(360, 44),
			options = {
				{ value = "a", label = "One" } :: PickerOption,
				{ value = "b", label = "Two" } :: PickerOption,
				{ value = "c", label = "Tri" } :: PickerOption,
			},
		}
		return UI.Picker "View"(props)
	end, { size = Vector2.new(600, 300), theme = package, frames = 12 })
	return stage, tagged(stage, "facet-segmented")[1]
end

interactive("segment-fill-follows-track", {}, function(t)
	local value = {}
	local stage, track = strip(t, 8, "pill")
	value.stage, value.track = stage, track
	t.check("the pill strip mounts", track ~= nil)
	if track then
		t.stable(t.as(track, "ScrollingFrame"))
		local current = tagged(track, "facet-segment-current")[1]
		value.current = current
		t.check("one segment is current", current ~= nil)
		if current then
			local a, b = t.rect(t.as(current, "GuiObject")), t.rect(t.as(track, "GuiObject"))
			t.near("the fill is inset 3 px from the track top", a.y - b.y, 3, 0.5)
			t.near("the fill is inset 3 px from the track bottom", b.b - a.b, 3, 0.5)
			t.near("the fill is inset 3 px from the track leading edge", a.x - b.x, 3, 0.5)
			local corner = t.maybe(track:FindFirstChild("Corners"), "UICorner")
			t.check(
				"the track wears the pill corner",
				corner ~= nil and corner.CornerRadius.Scale == 1,
				corner and corner.CornerRadius
			)
			t.check("the strip carries the pill tag", track:HasTag("facet-segmented-pill"), track:GetTags())
			local rule = sheetRule(stage, ".facet-segmented-pill >> .facet-segment::UICorner")
			t.check(
				"the segments inside a pill strip resolve a capsule corner",
				rule ~= nil and rule.CornerRadius == UDim.new(1, 0),
				rule and rule.CornerRadius
			)
			t.note("track rect", { b.x, b.y, b.w, b.h })
			t.note("fill rect", { a.x, a.y, a.w, a.h })
		end
	end
	return value
end, {
	capture = function(t, value)
		t.check("the strip is still mounted for the capture", value.track ~= nil and value.track.Parent ~= nil)
	end,
})

add("segment-corner-concentric", {}, function(t)
	for _, control in { 0, 8, 999 } do
		local stage, track = strip(t, control, nil)
		local current = track and tagged(track, "facet-segment-current")[1]
		local outer = sheetRule(stage, ".facet-segmented::UICorner")
		local inner = sheetRule(stage, ".facet-segment::UICorner")
		t.check(`control {control}: the strip and its fill mount`, track ~= nil and current ~= nil)
		if track and current and outer and inner then
			local trackRadius = if control > 0 then control + 2 else 0
			t.check(
				`control {control}: the track keeps the theme's corner`,
				outer.CornerRadius == UDim.new(0, trackRadius),
				outer.CornerRadius
			)
			t.check(
				`control {control}: the fill corner is the track corner less the 3 px inset`,
				inner.CornerRadius == UDim.new(0, math.max(0, trackRadius - 3)),
				inner.CornerRadius
			)
			local a, b = t.rect(t.as(current, "GuiObject")), t.rect(t.as(track, "GuiObject"))
			t.near(`control {control}: the fill floats 3 px inside the track`, a.y - b.y, 3, 0.5)
			if control == 999 then
				local corner = inner.CornerRadius
				assert(typeof(corner) == "UDim")
				t.check("a fully round track keeps a capsule fill", corner.Offset >= a.h / 2, { corner.Offset, a.h })
			end
			t.check(`control {control}: the strip names no container tag`, not track:HasTag("facet-segmented-pill"))
		end
		t.cleanup()
	end
	local stage, track = strip(t, 8, "square")
	local rule = sheetRule(stage, ".facet-segmented-square >> .facet-segment::UICorner")
	t.check("a square strip carries the square tag", track ~= nil and track:HasTag("facet-segmented-square"))
	t.check(
		"the segments inside a square strip resolve a square corner",
		rule ~= nil and rule.CornerRadius == UDim.new(0, 0),
		rule and rule.CornerRadius
	)
end)

add("collapsible-safe-edges", {}, function(t)
	local sizes: { Vector2 | false } = { Vector2.new(320, 300), Vector2.new(390, 844), Vector2.new(1280, 720), false }
	for _, entry in sizes do
		local size: Vector2? = if typeof(entry) == "Vector2" then entry else nil
		local where = if size then `{size.X}x{size.Y}` else "native viewport"
		local expanded: BooleanCell
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			expanded = Compose.cell(false)
			return UI.Screen "S" {
				UI.CollapsibleView "View" {
					label = "Settings",
					expanded = expanded,
					Size = UDim2.new(1, 0, 0, 44),
					content = function(): Instance
						return UI.Text {
							text = string.rep("Course details ", 30),
							TextWrapped = true,
							Size = UDim2.new(1, 0, 0, 0),
							AutomaticSize = Enum.AutomaticSize.Y,
						}
					end,
				},
			}
		end, { size = if size then size else nil, frames = 10 })
		expanded:set(true)
		t.settle(20)
		local gui = stage:FindFirstAncestorWhichIsA("ScreenGui")
		local presentation = t.find(stage, "Expanded") or (gui and t.find(gui, "Expanded"))
		t.check(where .. " the expanded view presents", presentation ~= nil)
		if presentation then
			t.stable(t.as(presentation, "Frame"))
			t.inside(where .. " the expanded view stays inside the screen", t.as(presentation, "Frame"), stage, 1)
			local safe = t.as(if size then stage:FindFirstChild("Screen") else gui, "GuiBase2d")
			t.inside(
				where .. " the expanded view stays inside the screen safe area",
				t.as(presentation, "Frame"),
				safe,
				1
			)
			local box, screen = t.rect(t.as(presentation, "Frame")), t.rect(stage)
			local margin = t.themes[1].package.metrics.space.s
			t.check(
				where .. " the expanded view keeps the theme's small space as its side margin",
				box.x - screen.x >= margin - 0.5 and screen.r - box.r >= margin - 0.5,
				{ box.x - screen.x, screen.r - box.r, box.w, margin }
			)
			local found = t.offenders(presentation, stage)
			t.check(
				where .. " nothing in the expanded view crosses a screen edge",
				#found.lateral + #found.vertical == 0,
				found
			)
		end
		t.cleanup()
	end
end)

add("navigation-gameplay-lifetime", {}, function(t)
	for _, initiallyEnabled in { true, false } do
		local gameplay = Instance.new("InputContext")
		gameplay.Name = "NavigationGameplayLifetime"
		gameplay.Enabled = initiallyEnabled
		gameplay.Parent = Players.LocalPlayer.PlayerGui
		local acquired, released = 0, 0
		local disposed: { [string]: boolean } = {}
		local path: PathCell
		t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			path = Compose.cell({} :: { NavigationEntry })
			local hasPage = Compose.formula(function(use: Use): boolean
				return #use(path) > 0
			end)
			Compose.watch(function(use: Use)
				if use(hasPage) then
					local previous = gameplay.Enabled
					gameplay.Enabled = false
					acquired += 1
					Compose.cleanup(function()
						gameplay.Enabled = previous
						released += 1
					end)
				end
			end)
			local function destination(name: string): Destination
				return {
					content = function(): Instance
						Compose.cleanup(function()
							disposed[name] = true
						end)
						return UI.Button { label = name }
					end,
				}
			end
			return UI.NavigationStack {
				path = path,
				chrome = "hidden",
				root = {
					content = function(): Instance
						return UI.Button { label = "Gameplay" }
					end,
				},
				destinations = { first = destination("first"), second = destination("second") },
			}
		end, { size = Vector2.new(800, 600), frames = 10, motionLevel = "normal" })
		path:set({ { id = "first" } })
		t.settle(60)
		t.check("opening a page suspends native gameplay input", not gameplay.Enabled)
		path:set({ { id = "second" } })
		t.check("the replaced page remains owned during departure", disposed.first == nil)
		local deadline = os.clock() + 3
		while not disposed.first and os.clock() < deadline do
			t.settle(1)
		end
		t.check("departure releases the replaced page", disposed.first == true)
		t.check(
			"replacement keeps one uninterrupted input suspension",
			not gameplay.Enabled and acquired == 1 and released == 0
		)
		path:set({})
		t.check(
			"returning to root restores the prior input state",
			gameplay.Enabled == initiallyEnabled and released == 1
		)
		deadline = os.clock() + 3
		while not disposed.second and os.clock() < deadline do
			t.settle(1)
		end
		t.check("the last page releases after departure", disposed.second == true)
		path:set({ { id = "first" } })
		t.check("reopening acquires a new input suspension", not gameplay.Enabled and acquired == 2)
		t.cleanup()
		t.check("unmount restores the prior input state", gameplay.Enabled == initiallyEnabled and released == 2)
		gameplay:Destroy()
	end
end)

interactive("navigation-back-pointer", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.path = Compose.cell({ { id = "step", value = 1 } } :: { NavigationEntry })
		local props: NavigationStackSpec = {
			path = value.path,
			root = {
				title = "Start",
				content = function(): Instance
					return UI.Text { text = "Root" }
				end,
			},
			destinations = {
				step = {
					title = "Step",
					content = function(): Instance
						return UI.Button "Other" { label = "Other" }
					end,
				} :: Destination,
			},
			backLabel = "Back",
			transition = false :: false,
		}
		return UI.NavigationStack "Nav"(props)
	end, { size = Vector2.new(800, 600), frames = 20 })
	local back: GuiButton?
	for _, node: Instance in stage:GetDescendants() do
		if node.Name == "Back" and node:IsA("GuiButton") and t.visible(node) then
			back = node
		end
	end
	value.back = back
	t.check("the Back chrome shows on the pushed page", back ~= nil)
	if back then
		t.check("Back is at least 44 px wide", back.AbsoluteSize.X >= 43.5, back.AbsoluteSize)
		t.check("Back is at least 44 px tall", back.AbsoluteSize.Y >= 43.5, back.AbsoluteSize)
		t.check("Back starts idle", back.GuiState == Enum.GuiState.Idle, back.GuiState)
		t.note("back path", back:GetFullName())
	end
	return value
end, {
	hovered = function(t, value)
		t.check(
			"the pointer over Back puts it in the Hover state",
			value.back.GuiState == Enum.GuiState.Hover,
			value.back.GuiState
		)
	end,
	clicked = function(t, value)
		local path: { unknown } = value.path:peek()
		t.check("a click on Back pops the page", #path == 0, #path)
	end,
})

local function pager(t: LiveTest, size: MountSize, reduced: boolean): (Frame, Pager)
	local value: Pager = { pageNodes = {}, selection = t.Facet.Compose.cell("one") }
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local pages: { Tab } = {}
		for _, id in { "one", "two", "three" } do
			local page = Host.Frame(id)({
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Button "Play" { label = "Play " .. id },
			})
			value.pageNodes[id] = page
			table.insert(pages, {
				id = id,
				label = id,
				content = page,
			})
		end
		return UI.PageView "Pager" { selection = value.selection, pages = pages }
	end, { size = size, motionLevel = if reduced then "none" else "normal", frames = 12 })
	return stage, value
end

add("pageview-resize-during-travel", {}, function(t)
	local size = t.Facet.Compose.cell(Vector2.new(600, 400))
	local stage, value = pager(t, size, false)
	local pages = t.get(stage, "Pages", "ScrollingFrame")
	local three = value.pageNodes.three
	local before = pages.CanvasPosition.X
	value.selection:set("three")
	t.settle(2)
	local travel = pages.CanvasPosition.X
	t.check(
		"the pager animates page travel",
		travel > before + 0.5 and travel < pages.AbsoluteWindowSize.X * 2 - 0.5,
		{ before = before, travel = travel, target = pages.AbsoluteWindowSize.X * 2 }
	)
	size:set(Vector2.new(400, 600))
	t.settle(90)
	t.check("the requested page survives the resize", value.selection:peek() == "three", value.selection:peek())
	t.near("the layout rests on the requested page", pages.CanvasPosition.X, pages.AbsoluteWindowSize.X * 2, 0.5)
	t.check("the page is the same instance", three:IsDescendantOf(pages))
	t.near("the page fills the new width", three.AbsoluteSize.X, 400, 0.5)
	t.near("the requested page is on screen", three.AbsolutePosition.X, pages.AbsolutePosition.X, 0.5)
	size:set(Vector2.new(900, 500))
	value.selection:set("two")
	t.settle(3)
	size:set(Vector2.new(500, 700))
	t.settle(90)
	local two = value.pageNodes.two
	t.check(
		"a second travel keeps its page through a class flip",
		value.selection:peek() == "two" and math.abs(pages.CanvasPosition.X - pages.AbsoluteWindowSize.X) <= 0.5,
		{ selection = value.selection:peek(), canvas = pages.CanvasPosition }
	)
	t.near("the second page is on screen", two.AbsolutePosition.X, pages.AbsolutePosition.X, 0.5)
	t.near("the second page fills the portrait width", two.AbsoluteSize.X, 500, 0.5)
end)

add("pageview-fixed-in-scroller", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.ScrollView "Outer" {
			width = "fill" :: "fill",
			height = "fill" :: "fill",
			UI.PageView "Pager" {
				selection = Compose.cell("one"),
				Size = UDim2.new(1, 0, 0, 360),
				pages = {
					{
						id = "one",
						title = "One",
						content = function(): Instance
							return UI.Text { text = "Course details" }
						end,
					} :: Tab,
				},
			},
		}
	end, { size = Vector2.new(600, 400), frames = 12 })
	local outer = t.get(stage, "Outer", "ScrollingFrame")
	local pagerNode = t.get(stage, "Pager", "Frame")
	local pages = t.get(pagerNode, "Pages", "ScrollingFrame")
	local one = t.get(pages, "one", "Frame")
	t.near("the pager keeps its fixed 360 px height", pagerNode.AbsoluteSize.Y, 360, 0.5)
	t.check(
		"the page viewport is bounded and positive",
		pages.AbsoluteSize.Y > 0 and pages.AbsoluteSize.Y <= 360,
		pages.AbsoluteSize
	)
	t.near("the page fills the page viewport", one.AbsoluteSize.Y, pages.AbsoluteSize.Y, 0.5)
	t.inside("the page viewport stays inside the pager", pages, pagerNode, 0.5)
	t.check(
		"the outer canvas holds the pager and no more",
		outer.AbsoluteCanvasSize.Y >= 359.5 and outer.AbsoluteCanvasSize.Y <= 360 + 64,
		outer.AbsoluteCanvasSize
	)
end)

local function selectedArt(package: LiveTheme): boolean
	local chrome = package.chrome
	local plate = chrome and chrome.control
	if not plate then
		return false
	end
	for _, layer in if plate.kind == "layered" then plate.layers or {} else { plate } do
		if type(layer.asset) == "table" and layer.asset.selected ~= nil then
			return true
		end
	end
	return false
end

add("segment-accent-plate-image-themes", {}, function(t)
	for _, entry in t.themes do
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			local props: StringPickerSpec = {
				selected = Compose.cell("full"),
				style = "segmented" :: "segmented",
				Size = UDim2.fromOffset(360, 44),
				options = {
					{ value = "full", label = "Full" } :: PickerOption,
					{ value = "reduced", label = "Reduced" } :: PickerOption,
				},
			}
			return UI.Picker "Motion"(props)
		end, { size = Vector2.new(600, 200), theme = entry.package, motionLevel = "normal", frames = 10 })
		local current = tagged(stage, "facet-segment-current")
		local plate = sheetRule(stage, ".facet-segment-current")
		local ink = sheetRule(stage, ".facet-segment-current >> .facet-button-caption")
		local selectedInk = sheetRule(stage, ".facet-skinned.facet-selected >> .facet-button-caption")
		local art = selectedArt(entry.package)
		t.check(`{entry.name}: one segment is current`, #current == 1, #current)
		local captioned = current[1] ~= nil and tagged(current[1], "facet-button-caption")[1] ~= nil
		if current[1] and plate and (ink or not captioned) then
			local segment = t.as(current[1], "TextButton")
			local fill = t.maybe(t.find(stage, "SelectionFill"), "Frame")
			local covering = {}
			for _, node in segment:GetDescendants() do
				if
					node:IsA("ImageLabel")
					and shown(node)
					and node:GetStyled("ImageTransparency") < 1
					and node.AbsoluteSize.X >= segment.AbsoluteSize.X - 1
				then
					table.insert(covering, node.Name)
				end
			end
			local caption = tagged(segment, "facet-button-caption")[1]
			local reader = caption or segment
			if art then
				t.check(
					`{entry.name}: the selected art replaces the sliding fill`,
					fill == nil or not (fill.Visible and shown(fill)),
					fill and { fill.Visible, fill:GetStyled("Visible") }
				)
				t.check(`{entry.name}: the current segment keeps its selected art`, #covering > 0, covering)
				t.check(
					`{entry.name}: the current segment paints no flat plate under the art`,
					segment:GetStyled("BackgroundTransparency") == 1,
					segment:GetStyled("BackgroundTransparency")
				)
				local expected = if caption and selectedInk then selectedInk.TextColor3 else nil
				t.check(
					`{entry.name}: the label reads onSelected on the art`,
					expected ~= nil and reader:GetStyled("TextColor3") == expected,
					{ tostring(reader:GetStyled("TextColor3")), tostring(expected) }
				)
			else
				t.check(
					`{entry.name}: the selection fill shows`,
					fill ~= nil and fill.Visible and shown(fill),
					fill and { fill.Visible, fill:GetStyled("Visible") }
				)
				if fill then
					t.check(
						`{entry.name}: the selection fill paints an opaque plate`,
						fill:GetStyled("BackgroundTransparency") == 0,
						fill:GetStyled("BackgroundTransparency")
					)
					t.check(
						`{entry.name}: the plate is the accent`,
						fill:GetStyled("BackgroundColor3") == plate.BackgroundColor3,
						{ tostring(fill:GetStyled("BackgroundColor3")), tostring(plate.BackgroundColor3) }
					)
					local f, c = t.rect(fill), t.rect(segment)
					t.check(
						`{entry.name}: the plate lies under the current segment`,
						math.abs(f.x - c.x) <= 1
							and math.abs(f.y - c.y) <= 1
							and math.abs(f.w - c.w) <= 1
							and math.abs(f.h - c.h) <= 1,
						{ fill = { f.x, f.y, f.w, f.h }, segment = { c.x, c.y, c.w, c.h } }
					)
				end
				t.check(
					`{entry.name}: the current segment leaves its plate to the fill`,
					segment:GetStyled("BackgroundTransparency") == 1,
					segment:GetStyled("BackgroundTransparency")
				)
				local expected = if caption then assert(ink).TextColor3 else plate.TextColor3
				t.check(
					`{entry.name}: the label reads onAccent on the plate`,
					reader:GetStyled("TextColor3") == expected,
					{ tostring(reader:GetStyled("TextColor3")), tostring(expected) }
				)
				t.check(`{entry.name}: no art covers the plate`, #covering == 0, covering)
			end
			local other: Instance?
			for _, node: Instance in tagged(stage, "facet-segment") do
				if not node:HasTag("facet-segment-current") then
					other = node
				end
			end
			t.check(
				`{entry.name}: the neighbour paints no plate`,
				other ~= nil and other:GetStyled("BackgroundTransparency") == 1,
				other and other:GetStyled("BackgroundTransparency")
			)
		else
			t.check(`{entry.name}: the plate rules compile`, false, { plate ~= nil, ink ~= nil, captioned })
		end
		t.cleanup()
	end
end)

add("underline-follows-rehomed-strip", {}, function(t)
	local atTop: BooleanCell
	local selected: StringCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		atTop = Compose.cell(true)
		selected = Compose.cell("a")
		local function strip()
			local props: StringPickerSpec = {
				selected = selected,
				style = "inline" :: "inline",
				indicator = "underline" :: "underline",
				axis = "x" :: "x",
				options = {
					{ value = "a", label = "Alpha" } :: PickerOption,
					{ value = "b", label = "Beta" } :: PickerOption,
				},
			}
			return UI.Picker "Tabs"(props)
		end
		return UI.VStack "Page" {
			gap = 0,
			width = "fill" :: "fill",
			Compose.show(atTop, strip),
			UI.VStack "Body" { Size = UDim2.new(1, 0, 0, 100) },
			Compose.show(function(use: Use)
				return not use(atTop)
			end, strip),
		}
	end, { size = Vector2.new(600, 400), frames = 12 })
	local function bar(): Instance?
		for _, node in stage:GetDescendants() do
			if node.Name == "SelectionIndicator" and t.visible(node) then
				return node
			end
		end
		return nil
	end
	local function check(label: string, id: string)
		local line = t.maybe(bar(), "Frame")
		t.check(label .. ": one underline shows", line ~= nil)
		if line then
			local button = t.as(line.Parent, "TextButton")
			t.check(label .. ": the underline is inside the chosen option", button.Name == id, button.Name)
			local a, b = t.rect(line), t.rect(button)
			local pad = button:FindFirstChildWhichIsA("UIPadding")
			local leftInset = if pad
				then pad:GetStyled("PaddingLeft")
				else button:GetStyled("PaddingLeft", "::UIPadding")
			local rightInset = if pad
				then pad:GetStyled("PaddingRight")
				else button:GetStyled("PaddingRight", "::UIPadding")
			local left = leftInset.Scale * b.w + leftInset.Offset
			local right = rightInset.Scale * b.w + rightInset.Offset
			t.near(label .. ": the underline starts at the option's content edge", a.x, b.x + left, 0.5)
			t.near(label .. ": the underline spans the option's content box", a.w, b.w - left - right, 0.5)
			t.near(label .. ": the underline sits on the option's bottom edge", a.b, b.b, 0.5)
		end
		return line
	end
	local first = t.maybe(check("top home", "a"), "Frame")
	local topY = first and first.AbsolutePosition.Y
	atTop:set(false)
	t.settle(10)
	local moved = t.maybe(check("bottom home", "a"), "Frame")
	t.check(
		"the underline moved down with the strip",
		moved ~= nil and topY ~= nil and moved.AbsolutePosition.Y > topY + 99,
		{ topY, moved and moved.AbsolutePosition.Y }
	)
	selected:set("b")
	t.settle(10)
	check("bottom home after a new selection", "b")
end)

add("tab-reorder-keeps-page-geometry", {}, function(t)
	local order: StringListCell
	local builds = 0
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		order = Compose.cell({ "home", "feed", "me" })
		return UI.TabView "TabsFixture" {
			selection = Compose.cell("home"),
			style = "sidebarAdaptable" :: "sidebarAdaptable",
			placement = "bottomBar" :: "bottomBar",
			customization = function(use: Use): { order: { string }?, hidden: { string }? }
				return { order = use(order) }
			end,
			tabs = {
				{
					id = "home",
					label = "Home",
					content = function(): Instance
						builds += 1
						return UI.VStack "HomeBody" {
							width = "fill" :: "fill",
							UI.Button "First" { label = "First" },
							UI.Button "Second" { label = "Second" },
						}
					end,
				} :: Tab,
				{
					id = "feed",
					label = "Feed",
					content = function(): Instance
						return UI.Text { text = "Feed" }
					end,
				} :: Tab,
				{
					id = "me",
					label = "Me",
					content = function(): Instance
						return UI.Text { text = "Me" }
					end,
				} :: Tab,
			},
		}
	end, { size = Vector2.new(390, 700), frames = 15 })
	local strip = t.as(t.get(stage, "TabsFixture", "Frame"):FindFirstChild("Strip", true), "Frame")
	local body = t.get(stage, "HomeBody", "Frame")
	local content = t.get(stage, "Content", "Frame")
	local buttons = {
		home = assert(strip:FindFirstChild("home")),
		feed = assert(strip:FindFirstChild("feed")),
		me = assert(strip:FindFirstChild("me")),
	}
	local function snapshot(): { [string]: LiveRect }
		local out: { [string]: LiveRect } = {}
		for _, node in body:GetDescendants() do
			if node:IsA("GuiObject") then
				out[node:GetFullName()] = t.rect(node)
			end
		end
		out.content = t.rect(content)
		out.body = t.rect(body)
		return out
	end
	local before = snapshot()
	local xs = {
		home = t.as(buttons.home, "TextButton").AbsolutePosition.X,
		me = t.as(buttons.me, "TextButton").AbsolutePosition.X,
	}
	order:set({ "me", "feed", "home" })
	t.settle(10)
	t.check(
		"the strip keeps the same tab buttons",
		strip:FindFirstChild("home") == buttons.home and strip:FindFirstChild("me") == buttons.me
	)
	t.check(
		"the reordered strip puts Me first",
		t.as(buttons.me, "TextButton").AbsolutePosition.X < t.as(buttons.feed, "TextButton").AbsolutePosition.X
			and t.as(buttons.feed, "TextButton").AbsolutePosition.X
				< t.as(buttons.home, "TextButton").AbsolutePosition.X,
		{
			t.as(buttons.me, "TextButton").AbsolutePosition.X,
			t.as(buttons.feed, "TextButton").AbsolutePosition.X,
			t.as(buttons.home, "TextButton").AbsolutePosition.X,
		}
	)
	t.near("Me takes the leading slot", t.as(buttons.me, "TextButton").AbsolutePosition.X, xs.home, 0.5)
	t.near("Home takes the trailing slot", t.as(buttons.home, "TextButton").AbsolutePosition.X, xs.me, 0.5)
	t.check("the page was built once", builds == 1, builds)
	local after = snapshot()
	local moved = {}
	for key, rect in before do
		local now = after[key]
		if
			not now
			or math.abs(now.x - rect.x) > 0.5
			or math.abs(now.y - rect.y) > 0.5
			or math.abs(now.w - rect.w) > 0.5
			or math.abs(now.h - rect.h) > 0.5
		then
			table.insert(moved, key)
		end
	end
	t.check("no page geometry changes outside the strip", #moved == 0, moved)
	t.inside("the strip stays inside the TabView", strip, t.get(stage, "Tabs", "ScrollingFrame"), 0.5)
end)

add("tab-content-stretches-page", {}, function(t)
	for _, size in { Vector2.new(390, 844), Vector2.new(1280, 720) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.TabView "TabsFixture" {
				selection = Compose.cell("home"),
				style = "sidebarAdaptable" :: "sidebarAdaptable",
				tabs = {
					{
						id = "home",
						label = "Home",
						content = function(): Instance
							return UI.HStack "HomeBody" {
								UI.Text { text = "a considerably wider body than a phone offers" },
								UI.Text { text = "and a second one after it, for good measure" },
							}
						end,
					} :: Tab,
					{
						id = "feed",
						label = "Feed",
						content = function(): Instance
							return UI.Text { text = "Feed" }
						end,
					} :: Tab,
				},
			}
		end, { size = size, frames = 15 })
		local root = t.get(stage, "TabsFixture", "Frame")
		local content = t.maybe(root:FindFirstChild("Content"), "Frame")
		local layer = content and content:FindFirstChild("home")
		t.check(where .. " the page layer mounts", layer ~= nil)
		if content and layer then
			local c, l = t.rect(content), t.rect(t.as(layer, "Frame"))
			t.near(where .. " the page layer is as wide as the content region", l.w, c.w, 0.5)
			t.near(where .. " the page layer is as tall as the content region", l.h, c.h, 0.5)
			t.near(where .. " the page layer starts at the region", l.x, c.x, 0.5)
			t.inside(where .. " the content region stays inside the TabView", content, root, 0.5)
			t.check(where .. " the region clips a wider page", content.ClipsDescendants == true)
			local body = t.get(layer, "HomeBody", "Frame")
			local seen = t.clipped(body)
			t.check(
				where .. " the visible part of the page stays inside the region",
				seen ~= nil and seen.x >= c.x - 0.5 and seen.r <= c.r + 0.5,
				seen
			)
			local strip = t.maybe(root:FindFirstChild("Tabs", true), "ScrollingFrame")
			t.check(
				where .. " the page does not cover the strip",
				strip ~= nil
					and (
						strip.AbsolutePosition.Y >= c.b - 0.5
						or strip.AbsolutePosition.X + strip.AbsoluteSize.X <= c.x + 0.5
						or strip.AbsolutePosition.Y + strip.AbsoluteSize.Y <= c.y + 0.5
					),
				{ t.rect(assert(strip)), c }
			)
		end
		t.cleanup()
	end
end)

add("progress-track-centring", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.VStack "Column" {
			width = "fill" :: "fill",
			gap = 16,
			UI.ProgressView "Down" { label = "Download", value = Compose.cell(0.35), showValue = true },
			UI.Text "Cap" { text = "Save changes", AutomaticSize = Enum.AutomaticSize.XY },
		}
	end, { size = Vector2.new(400, 400), frames = 12 })
	local root = t.get(stage, "Down", "Frame")
	local track = tagged(root, "facet-track")[1]
	local header = t.find(root, "Header")
	local value = t.maybe(t.find(root, "Value"), "TextLabel")
	t.check("the bar has a track and a header", track ~= nil and header ~= nil and value ~= nil)
	if track and header and value then
		local r, tr = t.rect(root), t.rect(t.as(track, "Frame"))
		t.near("the track starts at the row's leading edge", tr.x, r.x, 0.5)
		t.near("the track ends at the row's trailing edge", tr.r, r.r, 0.5)
		t.check("the track lies on whole pixels", tr.y % 1 == 0 and tr.h % 1 == 0, { tr.y, tr.h })
		local title: TextLabel?
		for _, node in header:GetChildren() do
			if node:IsA("TextLabel") and node ~= value then
				title = node
			end
		end
		if title then
			local a, b = t.rect(title), t.rect(value)
			t.near("the value centres on the label's midline", b.y + b.h / 2, a.y + a.h / 2, 0.5)
		end
	end
	local cap = t.get(stage, "Cap", "TextLabel")
	local box = t.rect(cap)
	local bounds = cap.TextBounds
	t.check("the label title has glyphs", bounds.X > 0)
	local lead = if cap:GetStyled("TextXAlignment") == Enum.TextXAlignment.Center then (box.w - bounds.X) / 2 else 0
	t.near("the title's glyphs are centred in its own box", lead, (box.w - bounds.X) / 2, 0.5)
end)

add("progress-track-beside-trailing-copy", {}, function(t)
	local package = themed(t, "fantasy_ornate") or t.themes[1].package
	for _, width in { 280, 200 } do
		for
			_,
			spec: {
			key: string,
			value: number?,
			segments: number?,
			showValue: boolean?,
			endLabel: string,
			label: string?,
		}
		in
			{
				{ key = "segmented", value = 0.4, segments = 5, showValue = true, endLabel = "2 of 5" },
				{ key = "ordinary", value = 0.4, showValue = true, endLabel = "Waiting for the next checkpoint" },
				{ key = "busy", endLabel = "Waiting for the next checkpoint" },
				{
					key = "labelled",
					label = "Loading",
					value = 0.4,
					showValue = true,
					endLabel = "Waiting for the next checkpoint",
				},
			} :: {
				{
					key: string,
					value: number?,
					segments: number?,
					showValue: boolean?,
					endLabel: string,
					label: string?,
				}
			}
		do
			if spec.key == "labelled" and width < 280 then
				continue
			end
			local where = `{width} {spec.key}`
			local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
				local props: ProgressViewProps = {
					value = if spec.value ~= nil then Compose.cell(spec.value) else nil,
					label = spec.label,
					segments = spec.segments,
					showValue = spec.showValue,
					endLabel = spec.endLabel,
				}
				return UI.VStack "Column" { width = "fill" :: "fill", UI.ProgressView "Progress"(props) }
			end, { size = Vector2.new(width, 500), theme = package, frames = 12 })
			local root = assert(t.find(stage, "Progress"))
			local track = tagged(root, "facet-track")[1]
			local fill = t.maybe(t.find(root, "Fill1"), "Frame")
			local ending = t.maybe(t.find(root, "EndLabel"), "TextLabel")
			t.check(
				where .. " the track is visible and at least 4 px wide",
				track ~= nil and t.visible(track) and t.as(track, "Frame").AbsoluteSize.X >= 4,
				track and t.as(track, "Frame").AbsoluteSize
			)
			local samples = if spec.value == nil then 10 else 1
			local blank = {}
			for sample = 1, samples do
				local seen = fill and t.clipped(fill)
				if seen == nil or seen.w <= 0 then
					table.insert(blank, sample)
				end
				if samples > 1 then
					t.settle(8)
				end
			end
			t.check(where .. " the fill shows inside the track at every sample", #blank == 0, blank)
			t.check(
				where .. " the end copy shows its words",
				ending ~= nil and ending.ContentText == spec.endLabel,
				ending and ending.ContentText
			)
			if ending then
				t.inside(where .. " the end copy stays on screen", ending, stage, 0.5)
				t.check(
					where .. " the end copy is not clipped",
					t.fits(ending) or ending:GetStyled("TextTruncate") ~= Enum.TextTruncate.None,
					{ ending.TextBounds, ending.AbsoluteSize }
				)
			end
			if spec.segments then
				local first = t.maybe(t.find(root, "Fill1"), "Frame")
				t.check(
					where .. " the first segment has width",
					first ~= nil and first.AbsoluteSize.X > 0,
					first and first.AbsoluteSize
				)
			end
			t.cleanup()
		end
	end
end)

add("icon-inside-content-box", {}, function(t)
	for _, entry in t.themes do
		for
			_,
			case: {
			key: string,
			size: typeof(UDim2.fromOffset(52, 44))
				| typeof(UDim2.fromOffset(220, 60))
				| typeof(UDim2.fromOffset(20, 20)),
			label: string?,
		}
		in
			{
				{ key = "tight", size = UDim2.fromOffset(52, 44), label = "Go" },
				{ key = "room", size = UDim2.fromOffset(220, 60), label = "Continue" },
				{ key = "icon-only", size = UDim2.fromOffset(20, 20) },
			} :: {
				{
					key: string,
					size: typeof(UDim2.fromOffset(52, 44))
						| typeof(UDim2.fromOffset(220, 60))
						| typeof(UDim2.fromOffset(20, 20)),
					label: string?,
				}
			}
		do
			local where = `{entry.name} {case.key}`
			local stage = t.mount(function(UI: FacetControls)
				return UI.Button "Back" {
					icon = "chevron.leading",
					label = case.label,
					Size = case.size,
					AutomaticSize = Enum.AutomaticSize.None,
				}
			end, { size = Vector2.new(400, 200), theme = entry.package, frames = 8 })
			local button = t.get(stage, "Back", "TextButton")
			local icon = t.maybe(t.find(button, "LeadingIcon"), "ImageLabel")
			if icon then
				local ib = t.rect(icon)
				t.check(where .. " the picture is never zero", ib.w >= 1 and ib.h >= 1, { ib.w, ib.h })
				if case.key == "icon-only" then
					t.note(where .. " icon in a 20 px button", { ib.x, ib.y, ib.w, ib.h })
				else
					local pad = t.maybe(button:FindFirstChildWhichIsA("UIPadding"), "UIPadding")
					local box = t.rect(button)
					local left = if pad then pad:GetStyled("PaddingLeft").Offset else 0
					local right = if pad then pad:GetStyled("PaddingRight").Offset else 0
					local top = if pad then pad:GetStyled("PaddingTop").Offset else 0
					local bottom = if pad then pad:GetStyled("PaddingBottom").Offset else 0
					t.inside(where .. " the picture stays inside the button's content box", icon, {
						x = box.x + left,
						y = box.y + top,
						w = box.w - left - right,
						h = box.h - top - bottom,
						r = box.r - right,
						b = box.b - bottom,
					}, 0.5)
				end
				if case.key == "room" then
					local metric = entry.package.metrics.controls
					local regular = metric and metric.regular
					local rung = if regular then regular.iconSize else nil
					t.note(where .. " icon", { ib.w, ib.h, rung })
					if rung then
						t.near(where .. " a button with room draws the rung untouched", ib.w, rung, 0.5)
					end
				end
			else
				t.check(where .. " the icon mounts", false)
			end
			t.cleanup()
		end
	end
end)

interactive("path-clipped-in-scroll", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local rows: { Frame } = {}
		for index = 1, 6 do
			table.insert(
				rows,
				UI.HStack("Row" .. index)({
					Size = UDim2.new(1, 0, 0, 60),
					UI.ProgressView "Ring" {
						presentation = "circular" :: "circular",
						value = Compose.cell(0.75),
						diameter = 56,
						thickness = 8,
					},
				})
			)
		end
		return UI.ScrollView "List" {
			Size = UDim2.fromOffset(300, 150),
			gap = 0,
			table.unpack(rows),
		}
	end, { size = Vector2.new(600, 400), frames = 15 })
	value.list = t.find(stage, "List")
	local function report(label: string)
		local shown = {}
		for index = 1, 6 do
			local ring = t.maybe(t.find(assert(t.find(assert(value.list), "Row" .. index)), "RingFill"), "Path2D")
			local seen = ring and t.clipped(t.as(ring.Parent, "Frame"))
			shown[index] = if seen == nil
				then "none"
				elseif seen.h >= t.as(assert(ring).Parent, "Frame").AbsoluteSize.Y - 0.5 then "whole"
				else "part"
		end
		t.note(label, shown)
		return shown
	end
	local shown = report("at rest")
	t.check("rows 1 and 2 are whole in the viewport", shown[1] == "whole" and shown[2] == "whole", shown)
	t.check("row 3 crosses the viewport edge", shown[3] == "part", shown)
	t.check("rows 4 to 6 are outside the viewport", shown[4] == "none" and shown[6] == "none", shown)
	t.check("the viewport clips its descendants", t.as(value.list, "ScrollingFrame"):IsA("ScrollingFrame"))
	return value
end, {
	scrolled = function(t, value)
		t.as(value.list, "ScrollingFrame").CanvasPosition = Vector2.new(0, 120)
		t.settle(4)
		local shown = {}
		for index = 1, 6 do
			local ring = t.maybe(t.find(assert(t.find(value.list, "Row" .. index)), "RingFill"), "Path2D")
			local seen = ring and t.clipped(t.as(ring.Parent, "Frame"))
			shown[index] = if seen == nil
				then "none"
				elseif seen.h >= t.as(assert(ring).Parent, "Frame").AbsoluteSize.Y - 0.5 then "whole"
				else "part"
		end
		t.note("after scroll", shown)
		t.check("after a scroll rows 1 and 2 leave the viewport", shown[1] == "none" and shown[2] == "none", shown)
		t.check("after a scroll rows 3 and 4 are whole", shown[3] == "whole" and shown[4] == "whole", shown)
	end,
})

add("pageview-fractional-window-keeps-keyboard-routes", {}, function(t)
	local buttons: { GuiObject } = {}
	local selected: (() -> string)? = nil
	local stage = t.mount(function(UI: FacetControls, _: RobloxHost, Compose: ComposeModule)
		local selection = Compose.cell("one")
		selected = function(): string
			return selection:peek()
		end
		local pages: { Tab } = {}
		for index, id in { "one", "two", "three" } do
			local button = UI.Button(id)({ label = id })
			buttons[index] = button
			pages[index] = { id = id, content = button }
		end
		return UI.PageView {
			selection = selection,
			pages = pages,
			Size = UDim2.fromScale(0.8, 1),
		}
	end, { size = Vector2.new(389, 360) })
	local pages = assert(stage:FindFirstChild("Pages", true)) :: ScrollingFrame
	local live = (require :: (ModuleScript) -> { press: ({ string }, number?) -> string })(
		game:GetService("ReplicatedStorage").FacetLive :: ModuleScript
	)
	GuiService.SelectedObject = buttons[1]
	for index, id in { "two", "three", "two", "one" } do
		live.press({ if index <= 2 then "Right" else "Left" })
		t.settle(30)
		local expected = if id == "one" then 1 elseif id == "two" then 2 else 3
		t.check(`fractional page {index} updates the model`, assert(selected)() == id)
		t.check(`fractional page {index} retains native selection`, GuiService.SelectedObject == buttons[expected])
		if id == "three" then
			t.near(
				"the last fractional page reaches the native canvas end",
				pages.CanvasPosition.X,
				pages.AbsoluteCanvasSize.X - pages.AbsoluteWindowSize.X,
				0.5
			)
		end
	end
	t.cleanup()
end)

return cases
