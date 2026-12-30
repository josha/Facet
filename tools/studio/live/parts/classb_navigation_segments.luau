--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Players = game:GetService("Players")
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type PathCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ NavigationEntry }>>({}))
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type PickerOption = typeof(require("@repo/tools/typecheck/aliases").PickerOption)
type Destination = typeof(require("@repo/tools/typecheck/aliases").Destination)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)

local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

export type Use = <T>(ReadOnlyValue<T>) -> T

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

return { cases = cases, sheetRule = sheetRule, tagged = tagged }
