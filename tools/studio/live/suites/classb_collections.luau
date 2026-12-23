--!strict
type RacerValue = typeof(require("@repo/tools/typecheck/live").RacerValue)
type Racer = typeof(require("@repo/tools/typecheck/live").Racer)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type RacerTableSpec = typeof(require("@repo/tools/typecheck/live").RacerTableSpec)
type RacerColumn = typeof(require("@repo/tools/typecheck/live").RacerColumn)
type SelectionCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ [string]: boolean }>>({}))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FrameNativeProps = typeof(require("@repo/tools/typecheck/aliases").FrameNativeProps)
type SideCell = typeof(require("@repo/tools/typecheck/aliases").SideCell)
type SortCell = typeof(require("@repo/tools/typecheck/aliases").SortCell)
type RowActionsShape = typeof(require("@repo/tools/typecheck/aliases").RowActionsShape)
type RowAction = typeof(require("@repo/tools/typecheck/aliases").RowAction)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type NumberMapCell = typeof(require("@repo/tools/typecheck/aliases").NumberMapCell)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local VerifyRoblox = (require :: (Instance) -> typeof(require("@verify/src/roblox")))(
	game:GetService("ReplicatedStorage"):WaitForChild("FacetVerify"):WaitForChild("roblox")
)

type Case = typeof(require("@repo/tools/typecheck/live").Case)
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

local function rows(count: number): { Racer }
	local out: { Racer } = {}
	for index = 1, count do
		out[index] = { id = "r" .. index, name = "Row " .. index, artist = "Artist " .. index, laps = index }
	end
	return out
end

local function racers(UI: FacetControls, name: string?, spec: RacerTableSpec): Frame
	return if name then UI.Table(name)(spec) else UI.Table(spec)
end

local function rowOf(root: Instance, key: string)
	local items = root:FindFirstChild("Items", true)
	return if items then items:FindFirstChild(key) else nil
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function selectedRow(): string
	local node: Instance? = GuiService.SelectedObject
	while node do
		if node.Parent and node.Parent.Name == "Items" then
			return node.Name
		end
		node = node.Parent
	end
	return "nil"
end

local function watchSelection(): ({ Instance }, RBXScriptConnection)
	local visited: { Instance } = {}
	return visited,
		GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			local node: Instance? = GuiService.SelectedObject
			if node then
				table.insert(visited, node)
			end
		end)
end

local function hitOrder(at: Vector2): { GuiObject }
	return (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(at.X, at.Y)
end

local function theme(t: LiveTest, pattern: string): ThemeEntry?
	for _, entry in t.themes do
		if string.find(string.lower(entry.name), pattern, 1, true) then
			return entry
		end
	end
	return nil
end

add("retained-grid-fits-after-ancestor-scale-change", {}, function(t)
	local resize: ((number) -> ())? = nil
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local scale = Compose.cell(1)
		resize = function(value: number)
			scale:set(value)
		end
		return Host.Frame "ScaledCollection" {
			Size = function(use: Use)
				return UDim2.fromOffset(688 / use(scale), 360 / use(scale))
			end,
			BackgroundTransparency = 1,
			Host.UIScale { Scale = scale },
			UI.ScrollView "Reading" {
				width = "fill",
				height = "fill",
				UI.VirtualGrid "RetainedGrid" {
					from = rows(20),
					key = "id",
					columns = 2,
					itemSize = 100,
					gap = 16,
					mode = "all",
					hug = true,
					measure = true,
					render = function(current)
						return UI.Card {
							title = function(use: Use)
								return (use(current) :: { name: string }).name
							end,
							caption = "Requirement 8 | Workshop | Four bars and one thread",
						}
					end,
				},
			},
		}
	end, { size = Vector2.new(800, 600), motionLevel = "none" })
	local grid = assert(stage:FindFirstChild("RetainedGrid", true)) :: ScrollingFrame
	local reading = assert(stage:FindFirstChild("Reading", true)) :: ScrollingFrame
	local held = assert(rowOf(grid, "r10")) :: GuiObject
	reading.CanvasPosition = Vector2.new(0, 400)
	t.settle(12)
	for _, scale in { 1.25, 1, 0.8, 1.25 } do
		assert(resize)(scale)
		t.settle(195)
		t.check("retains the keyed row at scale " .. scale, rowOf(grid, "r10") == held)
		t.check(
			"fits the second column at scale " .. scale,
			held.AbsolutePosition.X + held.AbsoluteSize.X <= grid.AbsolutePosition.X + grid.AbsoluteWindowSize.X + 1,
			{ row = held.AbsoluteSize.X, window = grid.AbsoluteWindowSize.X }
		)
	end
end)

type PurchaseConfig = {
	name: string,
	motion: "normal" | "none",
	width: number,
	height: number,
	wrapped: boolean?,
	measure: boolean?,
}

add("purchase-card-keeps-its-paint-inside-the-row", {}, function(t)
	local configs: { PurchaseConfig } = {
		{ name = "desktop/normal", motion = "normal" :: "normal", width = 600, height = 400 },
		{ name = "desktop/none", motion = "none" :: "none", width = 600, height = 400 },
		{ name = "portrait/normal", motion = "normal" :: "normal", width = 320, height = 600 },
		{ name = "portrait/none", motion = "none" :: "none", width = 320, height = 600 },
		{ name = "wrapped/estimated", motion = "normal" :: "normal", width = 600, height = 900, wrapped = true },
		{
			name = "wrapped/measured",
			motion = "normal" :: "normal",
			width = 600,
			height = 900,
			wrapped = true,
			measure = true,
		},
	}
	for _, config in configs do
		local motion = config.name
		local owned: BooleanCell? = nil
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			local state = Compose.cell(false)
			owned = state
			return Host.Frame "Purchase" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				UI.VirtualGrid "Parts" {
					from = { { id = "purchase" } },
					key = "id",
					columns = 1,
					itemSize = 132,
					gap = 12,
					crossGap = 12,
					contentOverflow = "visible",
					measure = config.measure,
					Size = UDim2.fromOffset(math.min(320, config.width - 80), math.max(280, config.height - 80)),
					Position = UDim2.fromOffset(40, 40),
					selectable = function(): boolean
						return false
					end,
					render = function(): GuiObject
						return UI.Card "PurchaseCard" {
							title = if config.wrapped then string.rep("Upgrade specification ", 30) else "Upgrade",
							reveal = "always",
							caption = function(use: Use): string
								return if use(state) then "Owned · 350 Coins" else "350 Coins"
							end,
							primaryAction = {
								label = function(use: Use): string
									return if use(state) then "Owned" else "Buy"
								end,
								enabled = function(use: Use): boolean
									return not use(state)
								end,
								onActivate = function()
									state:set(true)
								end,
							},
						}
					end,
				},
			}
		end, { size = Vector2.new(config.width, config.height), motionLevel = config.motion, frames = 0 })
		local card = assert(stage:FindFirstChild("PurchaseCard", true)) :: GuiObject
		local primary = assert(card:FindFirstChild("Primary", true)) :: TextButton
		local paint = assert(card:FindFirstAncestor("Content")) :: CanvasGroup
		local paintedFrames = 0
		for frame = 1, 30 do
			t.settle(1)
			if paint.GroupTransparency == 0 then
				paintedFrames += 1
				local ready = true
				for _, node in card:GetDescendants() do
					if (node:IsA("TextLabel") or node:IsA("TextButton")) and node.Text ~= "" then
						ready = ready
							and node.AbsoluteSize.X > 0
							and node.AbsoluteSize.Y > 0
							and node.TextBounds.X > 0
							and node.TextBounds.Y > 0
					end
				end
				t.check(motion .. " frame " .. frame .. " reveals only prepared text", ready)
			end
		end
		t.check(motion .. " produces painted frames", paintedFrames > 0)
		local row = assert(assert(stage:FindFirstChild("Items", true)):FindFirstChild("purchase")) :: GuiObject
		local rowPosition, rowSize = row.AbsolutePosition, row.AbsoluteSize
		local function sample(phase: string)
			local geometry: { { [string]: unknown } } = {}
			local clippingGroups = 0
			local nodes = card:GetDescendants()
			table.insert(nodes, card)
			for _, node in nodes do
				if
					not node:IsA("GuiObject")
					or (node ~= card and node.Name ~= "Title" and node.Name ~= "Caption" and node.Name ~= "Primary")
				then
					continue
				end
				local clips: { { [string]: unknown } } = {}
				local ancestor = node.Parent
				while ancestor and ancestor ~= stage.Parent do
					if ancestor:IsA("GuiObject") and (ancestor:IsA("CanvasGroup") or ancestor.ClipsDescendants) then
						if node == card and ancestor:IsA("CanvasGroup") then
							clippingGroups += 1
							local minimum = ancestor.AbsolutePosition
							local maximum = minimum + ancestor.AbsoluteSize
							local ending = node.AbsolutePosition + node.AbsoluteSize
							t.check(
								motion .. "/" .. phase .. " keeps the whole card inside " .. ancestor.Name,
								node.AbsolutePosition.X >= minimum.X - 0.5
									and node.AbsolutePosition.Y >= minimum.Y - 0.5
									and ending.X <= maximum.X + 0.5
									and ending.Y <= maximum.Y + 0.5,
								{ card = t.rect(node), clip = t.rect(ancestor) }
							)
						end
						local clip: { [string]: unknown } = {
							name = ancestor.Name,
							class = ancestor.ClassName,
							position = { ancestor.AbsolutePosition.X, ancestor.AbsolutePosition.Y },
							size = { ancestor.AbsoluteSize.X, ancestor.AbsoluteSize.Y },
						}
						table.insert(clips, clip)
					end
					ancestor = ancestor.Parent
				end
				local entry: { [string]: unknown } = {
					name = node.Name,
					position = { node.AbsolutePosition.X, node.AbsolutePosition.Y },
					size = { node.AbsoluteSize.X, node.AbsoluteSize.Y },
					clips = clips,
				}
				if node:IsA("TextLabel") or node:IsA("TextButton") then
					entry.text = node.Text
					entry.bounds = { node.TextBounds.X, node.TextBounds.Y }
					entry.alignment = { node.TextXAlignment.Name, node.TextYAlignment.Name }
					local padding = node:FindFirstChildWhichIsA("UIPadding")
					if padding then
						entry.padding = {
							padding:GetStyled("PaddingLeft"),
							padding:GetStyled("PaddingRight"),
							padding:GetStyled("PaddingTop"),
							padding:GetStyled("PaddingBottom"),
						}
					end
				end
				table.insert(geometry, entry)
			end
			local audit = VerifyRoblox.uiAudit.analyze(VerifyRoblox.uiAudit.collect { roots = { stage }, game = game })
			t.check(motion .. "/" .. phase .. " samples the atomic row paint boundary", clippingGroups > 0)
			t.check(motion .. "/" .. phase .. " paints the prepared card", t.visible(card))
			t.check(motion .. "/" .. phase .. " publishes the atomic paint group", paint.GroupTransparency == 0)
			local clipped = 0
			for _, violation in audit.violations do
				if violation.rule == "text-clipped" then
					clipped += 1
				end
			end
			t.check(
				motion .. "/" .. phase .. " keeps visible text inside clipping ancestors",
				clipped == 0,
				audit.violations
			)
			t.note(motion .. "/" .. phase, {
				geometry = geometry,
				findings = audit.violations,
				engaged = card:GetAttribute("FacetEngaged"),
				hovered = card:GetAttribute("FacetHovered"),
				focus = card:GetAttribute("FacetFocusWithin"),
				pressing = card:GetAttribute("FacetPressing"),
			})
			t.near(motion .. "/" .. phase .. " keeps row x", row.AbsolutePosition.X, rowPosition.X, 0.5)
			t.near(motion .. "/" .. phase .. " keeps row y", row.AbsolutePosition.Y, rowPosition.Y, 0.5)
			t.near(motion .. "/" .. phase .. " keeps row width", row.AbsoluteSize.X, rowSize.X, 0.5)
			t.near(motion .. "/" .. phase .. " keeps row height", row.AbsoluteSize.Y, rowSize.Y, 0.5)
		end
		sample("rest")
		GuiService.SelectedObject = primary
		t.settle(45)
		t.check(motion .. " keeps the selected primary", GuiService.SelectedObject == primary)
		sample("selected")
		assert(owned):set(true)
		t.settle(45)
		t.check(motion .. " purchase changes the primary label", primary.Text == "Owned", primary.Text)
		sample("owned")
		GuiService.SelectedObject = nil
		t.cleanup()
	end
end)

add("cross-axis-fills-the-window", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Panes" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.Frame "Rail" {
				Size = UDim2.fromOffset(600, 200),
				BackgroundTransparency = 1,
				UI.VirtualList "Horizontal" {
					from = rows(40),
					key = "id",
					itemSize = 120,
					direction = "horizontal" :: "horizontal",
					render = function(current)
						return UI.Text { text = current:peek().name }
					end,
				},
			},
			Host.Frame "Column" {
				Position = UDim2.fromOffset(640, 0),
				Size = UDim2.fromOffset(320, 400),
				BackgroundTransparency = 1,
				UI.VirtualList "Vertical" {
					from = rows(40),
					key = "id",
					itemSize = 48,
					render = function(current)
						return UI.Text { text = current:peek().name }
					end,
				},
			},
		}
	end, { size = Vector2.new(1000, 500), frames = 20 })
	local horizontal = t.get(stage, "Horizontal", "ScrollingFrame")
	local vertical = t.get(stage, "Vertical", "ScrollingFrame")
	local card = t.maybe(rowOf(horizontal, "r2"), "Frame")
	local line = t.maybe(rowOf(vertical, "r2"), "Frame")
	t.check("the horizontal list mounted r2", card ~= nil)
	t.check("the vertical list mounted r2", line ~= nil)
	if not card or not line then
		return
	end
	t.note("horizontal window", horizontal.AbsoluteWindowSize)
	t.note("vertical window", vertical.AbsoluteWindowSize)
	t.near("a horizontal item is as tall as the list window", card.AbsoluteSize.Y, horizontal.AbsoluteWindowSize.Y, 0.5)
	t.check(
		"the horizontal window is the 200 px pane less at most a scroll bar",
		horizontal.AbsoluteWindowSize.Y >= 190
	)
	t.near("a horizontal item keeps its main extent", card.AbsoluteSize.X, 120, 0.5)
	t.near("a vertical row is as wide as the list window", line.AbsoluteSize.X, vertical.AbsoluteWindowSize.X, 0.5)
	t.check("the vertical window is the 320 px pane less at most a scroll bar", vertical.AbsoluteWindowSize.X >= 310)
	t.near("a vertical row keeps its main extent", line.AbsoluteSize.Y, 48, 0.5)
	local label = card:FindFirstChildWhichIsA("TextLabel", true)
	t.check("the content fills the item cross axis", label ~= nil and label.Parent ~= nil)
end)

add("fill-column-floors-and-hit-order", {}, function(t)
	local function mount(width: number, columns: { RacerColumn }, widths: NumberMapCell?)
		t.cleanup()
		return t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return racers(UI, "Racers", {
				from = rows(6),
				key = "id",
				selectionMode = "single" :: "single",
				widths = widths or Compose.cell({}),
				columns = columns,
			})
		end, { size = Vector2.new(width, 400), frames = 20 })
	end
	local function width(stage: Frame, id: string): number
		local header = t.find(stage, "Header")
		local node = header and header:FindFirstChild(id)
		return if node then t.as(node, "Frame").AbsoluteSize.X else -1
	end
	local narrow = mount(300, {
		{ id = "name", label = "Name", minWidth = 120, priority = "always" },
		{ id = "artist", label = "Artist", minWidth = 100, priority = "always" },
		{ id = "laps", label = "Laps", width = 96, priority = "always" },
	})
	t.note("narrow widths", { width(narrow, "name"), width(narrow, "artist"), width(narrow, "laps") })
	t.near("at 300 px the name floor binds at 120", width(narrow, "name"), 120, 0.5)
	t.near("at 300 px the artist floor binds at 100", width(narrow, "artist"), 100, 0.5)
	t.near("the fixed column keeps 96", width(narrow, "laps"), 96, 0.5)
	local mixed = mount(300, {
		{ id = "name", label = "Name", priority = "always" },
		{ id = "artist", label = "Artist", minWidth = 200, priority = "always" },
	})
	local header = t.get(mixed, "Header", "ScrollingFrame")
	t.note("mixed widths", { width(mixed, "name"), width(mixed, "artist"), header.AbsoluteSize.X })
	t.check("the floored fill never goes below its floor", width(mixed, "artist") >= 199.5, width(mixed, "artist"))
	t.near(
		"the two fills take the whole header between them",
		width(mixed, "name") + width(mixed, "artist"),
		header.AbsoluteSize.X,
		0.5
	)
	local primaryFloor = 48
	local textInsets = t.maybe(t.find(mixed, "CellTextInsets"), "TextLabel")
	t.check("the primary column has its native inset probe", textInsets ~= nil)
	local firstRow = nil
	for _, node in t.get(mixed, "Body", "ScrollingFrame"):GetDescendants() do
		if node.Name == "Row" and node:IsA("GuiObject") and t.visible(node) then
			local cell = node:FindFirstChild("name", true)
			local natural = cell and cell:FindFirstChild("Undisclosed", true)
			local value = cell and cell:FindFirstChild("Value", true)
			if natural and value then
				local padding = value:FindFirstChildWhichIsA("UIPadding")
				local inset = if padding
					then padding:GetStyled("PaddingLeft").Offset + padding:GetStyled("PaddingRight").Offset
					else math.max(16, if textInsets then textInsets.AbsoluteSize.X else 0)
				primaryFloor = math.max(primaryFloor, math.ceil(t.as(natural, "TextLabel").TextBounds.X) + inset)
				t.check("primary row text fits before the remaining width is shared", t.as(value, "TextLabel").TextFits)
				firstRow = node
			end
		end
	end
	t.note("measured primary floor", primaryFloor)
	t.check("the primary column has measured row text", firstRow ~= nil)
	t.near(
		"the fills share growth after reserving primary text",
		width(mixed, "artist") - width(mixed, "name"),
		200 - primaryFloor,
		1
	)
	local wide = mount(900, {
		{ id = "name", label = "Name", minWidth = 120, priority = "always" },
		{ id = "artist", label = "Artist", minWidth = 100, priority = "always" },
		{ id = "laps", label = "Laps", width = 96, priority = "always" },
	})
	header = t.get(wide, "Header", "ScrollingFrame")
	t.note("wide widths", { width(wide, "name"), width(wide, "artist"), header.AbsoluteSize.X })
	t.near(
		"wide, the fills and the fixed column fill the header",
		width(wide, "name") + width(wide, "artist") + width(wide, "laps"),
		header.AbsoluteSize.X,
		0.5
	)
	t.near("wide, the fills grow equally from their floors", width(wide, "name") - width(wide, "artist"), 20, 1)
	t.check("wide, both fills are above their floors", width(wide, "artist") > 150, width(wide, "artist"))
	local widths: NumberMapCell
	local sorted = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns430: { RacerColumn } = {
			{ id = "name", label = "Name" },
			{ id = "laps", label = "Laps", width = 96 },
		}
		widths = Compose.cell({})
		return racers(UI, "Hits", {
			from = rows(6),
			key = "id",
			selectionMode = "single" :: "single",
			widths = widths,
			columns = columns430,
		})
	end, { size = Vector2.new(600, 400), frames = 20 })
	widths:set({ name = 220 })
	t.settle(8)
	for _, key in { "r1", "r2", "r3" } do
		local row = rowOf(sorted, key)
		local value = row and row:FindFirstChild("name", true)
		value = value and value:FindFirstChild("Value")
		local hit = row and row:FindFirstChild("RowHit", true)
		t.check(`{key} has a value and a hit`, value ~= nil and hit ~= nil)
		if value and hit then
			t.near(
				`{key} resized name column is 220`,
				t.as(t.as(value, "GuiObject").Parent, "GuiObject").AbsoluteSize.X,
				220,
				0.5
			)
			local center = t.as(value, "TextLabel").AbsolutePosition + t.as(value, "TextLabel").AbsoluteSize / 2
			local order = hitOrder(center)
			local valueAt, hitAt =
				table.find(order, t.as(value, "GuiObject")), table.find(order, t.as(hit, "GuiObject"))
			t.check(
				`{key} the cell value is above the row hit`,
				valueAt ~= nil and hitAt ~= nil and valueAt < hitAt,
				{ valueAt, hitAt }
			)
		end
	end
end)

add("cell-insets-and-header-contrast", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		local columns465: { RacerColumn } = {
			{ id = "name", label = "Name" },
			{ id = "laps", label = "Laps", width = 120 },
		}
		return racers(UI, "Racers", {
			from = rows(4),
			key = "id",
			columns = columns465,
		})
	end, { size = Vector2.new(600, 400), frames = 20 })
	local header = t.get(stage, "Header", "ScrollingFrame")
	local nameHeader = t.as(header:FindFirstChild("name"), "Frame")
	local row = rowOf(stage, "r1")
	local cell = row and row:FindFirstChild("name", true)
	local value = cell and cell:FindFirstChild("Value")
	local sort = nameHeader:FindFirstChild("Sort")
	t.check("the cell and header title exist", value ~= nil and sort ~= nil)
	if not value or not sort then
		return
	end
	local gui = stage:FindFirstAncestorWhichIsA("ScreenGui")
	local link: StyleLink? = if gui then gui:FindFirstChildWhichIsA("StyleLink") :: StyleLink? else nil
	local sheet: Instance? = if link and link.StyleSheet
		then link.StyleSheet
		elseif gui then gui:FindFirstChildWhichIsA("StyleSheet")
		else nil
	local function rulePadding(node: Instance): UDim?
		local found: UDim? = nil
		for _, rule in if sheet then (sheet :: Instance):GetChildren() else {} do
			if rule:IsA("StyleRule") then
				for selector in string.gmatch(rule.Selector, "[^,]+") do
					local tag = string.match(selector, "^%s*%.([%w%-]+)::UIPadding%s*$")
					local padding = if tag and node:HasTag(tag) then rule:GetProperty("PaddingLeft") else nil
					if typeof(padding) == "UDim" then
						found = padding
					end
				end
			end
		end
		return found
	end
	local function textLeft(node: Instance): number
		assert(node:IsA("GuiObject"))
		local left = node.AbsolutePosition.X
		local component = node:FindFirstChildWhichIsA("UIPadding")
		local padding = if component then component:GetStyled("PaddingLeft") else rulePadding(node)
		if padding then
			left += padding.Offset + padding.Scale * node.AbsoluteSize.X
		end
		return left
	end
	local caption = nil
	for _, node in sort:GetDescendants() do
		if node:IsA("TextLabel") and node.ContentText ~= "" then
			caption = node
		end
	end
	local titleNode = caption or sort
	t.note("value", {
		x = t.as(value, "TextLabel").AbsolutePosition.X,
		w = t.as(value, "TextLabel").AbsoluteSize.X,
		padded = textLeft(value),
	})
	t.check(
		"the cell value takes its inset from a UIPadding component or a UIPadding style rule",
		value:FindFirstChildWhichIsA("UIPadding") ~= nil or rulePadding(value) ~= nil,
		value:GetTags()
	)
	t.note("cell", {
		x = t.as(cell, "Frame").AbsolutePosition.X,
		y = t.as(cell, "Frame").AbsolutePosition.Y,
		h = t.as(cell, "Frame").AbsoluteSize.Y,
	})
	t.note("title", { x = titleNode.AbsolutePosition.X, padded = textLeft(titleNode), name = titleNode.Name })
	t.note(
		"sort children",
		(function()
			local names = {}
			for _, child in sort:GetChildren() do
				table.insert(names, child.ClassName .. ":" .. child.Name)
			end
			return names
		end)()
	)
	local inset = textLeft(value) - t.as(cell, "Frame").AbsolutePosition.X
	t.check("cell text is inset from the cell left edge", inset >= 8, inset)
	t.near(
		"cell text starts where the header title starts",
		textLeft(value) - t.as(cell, "Frame").AbsolutePosition.X,
		textLeft(titleNode) - nameHeader.AbsolutePosition.X,
		0.5
	)
	local top = t.as(value, "TextLabel").AbsolutePosition.Y
		+ (t.as(value, "TextLabel").AbsoluteSize.Y - t.as(value, "TextLabel").TextBounds.Y) / 2
	local bottom = t.as(cell, "Frame").AbsolutePosition.Y
		+ t.as(cell, "Frame").AbsoluteSize.Y
		- (top + t.as(value, "TextLabel").TextBounds.Y)
	t.near("cell text is centred vertically", top - t.as(cell, "Frame").AbsolutePosition.Y, bottom, 1)
	local content = value:GetStyled("TextColor3")
	local title = titleNode:GetStyled("TextColor3")
	t.note("colors", { value = tostring(content), title = tostring(title) })
	t.check(
		"the header title uses the full content color of the cells",
		title == content,
		{ tostring(title), tostring(content) }
	)
end)

add("page-scroll-moves-the-table-body", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local columns566: { RacerColumn } = { { id = "name", label = "Name" } }
		return Host.ScrollingFrame "Page" {
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, 1600),
			BackgroundTransparency = 1,
			Host.Frame "Spacer" { Size = UDim2.fromOffset(10, 200), BackgroundTransparency = 1 },
			Host.Frame "Holder" {
				Position = UDim2.fromOffset(0, 200),
				Size = UDim2.fromOffset(500, 600),
				BackgroundTransparency = 1,
				racers(UI, "Racers", {
					from = rows(12),
					key = "id",
					scrolls = false,
					reorderable = true,
					editing = Compose.cell(true),
					onReorder = function() end,
					columns = columns566,
				}),
			},
		}
	end, { size = Vector2.new(600, 500), frames = 20 })
	local page = t.get(stage, "Page", "ScrollingFrame")
	local body = t.maybe(t.find(stage, "Body"), "ScrollingFrame")
	local handle = rowOf(assert(body), "r1")
		and assert(t.as(rowOf(assert(body), "r1"), "Frame"):FindFirstChild("Move", true))
	t.check("the body and a handle mounted", body ~= nil and handle ~= nil)
	if not body or not handle then
		return
	end
	local before, handleBefore = body.AbsolutePosition, t.as(handle, "TextButton").AbsolutePosition
	page.CanvasPosition = Vector2.new(0, 120)
	t.settle(4)
	t.near("the page scrolled 120", page.CanvasPosition.Y, 120, 0.01)
	t.near("the body moved up by exactly the page scroll", body.AbsolutePosition.Y, before.Y - 120, 0.01)
	t.near(
		"the handle moved up by exactly the page scroll",
		t.as(handle, "TextButton").AbsolutePosition.Y,
		handleBefore.Y - 120,
		0.01
	)
	t.near("the body kept its canvas offset", body.CanvasPosition.Y, 0, 0.01)
end)

local function clampCase(t: LiveTest, direction: "horizontal" | "vertical", kind: string)
	local stage = t.mount(function(UI: FacetControls)
		local spec = {
			from = rows(200),
			key = "id",
			itemSize = 40,
			measure = false,
			direction = direction,
			render = function(current)
				return UI.Text { Name = "Text", text = current:peek().name, Size = UDim2.fromScale(1, 1) }
			end,
			Size = if direction == "horizontal" then UDim2.fromOffset(470, 300) else UDim2.fromOffset(300, 190),
		}
		if kind == "grid" then
			spec.columns = 4
			spec.itemSize = 100
			spec.Size = if direction == "horizontal" then UDim2.fromOffset(450, 400) else UDim2.fromOffset(400, 250)
			return UI.VirtualGrid(spec)
		end
		return UI.VirtualList(spec)
	end, { size = Vector2.new(800, 600), frames = 20 })
	local root = assert(stage:FindFirstChildWhichIsA("ScrollingFrame", true))
	local horizontal = direction == "horizontal"
	local where = `{kind} {direction}`
	t.note(where .. " window", root.AbsoluteWindowSize)
	local window = t.rect(root)
	local extent = if kind == "grid" then 100 else 40
	local window_main = if horizontal then root.AbsoluteWindowSize.X else root.AbsoluteWindowSize.Y
	local lastIndex = math.floor(window_main / extent) + 1
	local partialKey = if kind == "grid" then "r" .. ((lastIndex - 1) * 4 + 1) else "r" .. lastIndex
	local partial = t.maybe(rowOf(root, partialKey), "Frame")
	t.check(where .. " the partial line is mounted", partial ~= nil, partialKey)
	if partial then
		local seen = t.clipped(partial)
		local expected = window_main - (lastIndex - 1) * extent
		t.check(where .. " the partial line is visible", seen ~= nil)
		if seen then
			t.near(
				where .. " the partial line is cropped at the window edge",
				if horizontal then seen.w else seen.h,
				expected,
				0.5
			)
			t.inside(where .. " the visible part lies inside the window", seen, {
				x = window.x,
				y = window.y,
				r = window.x + root.AbsoluteWindowSize.X,
				b = window.y + root.AbsoluteWindowSize.Y,
				w = 0,
				h = 0,
			})
		end
	end
	root.CanvasPosition = if horizontal then Vector2.new(-300, 0) else Vector2.new(0, -300)
	t.settle(4)
	t.near(
		where .. " the engine clamps a negative offset to 0",
		if horizontal then root.CanvasPosition.X else root.CanvasPosition.Y,
		0,
		0.01
	)
	t.check(where .. " the first line stays mounted", rowOf(root, "r1") ~= nil)
	local first = t.maybe(rowOf(root, "r1"), "Frame")
	if first then
		t.near(
			where .. " the first line sits at the window start",
			if horizontal then first.AbsolutePosition.X else first.AbsolutePosition.Y,
			if horizontal then window.x else window.y,
			0.5
		)
	end
	root.CanvasPosition = if horizontal then Vector2.new(1e6, 0) else Vector2.new(0, 1e6)
	t.settle(6)
	local max = if horizontal
		then root.AbsoluteCanvasSize.X - root.AbsoluteWindowSize.X
		else root.AbsoluteCanvasSize.Y - root.AbsoluteWindowSize.Y
	t.near(
		where .. " the engine clamps a huge offset to the canvas end",
		if horizontal then root.CanvasPosition.X else root.CanvasPosition.Y,
		max,
		0.5
	)
	t.check(where .. " the last item is mounted at the end", rowOf(root, "r200") ~= nil)
end

add("partial-lines-crop-and-offsets-clamp", {}, function(t)
	clampCase(t, "vertical", "list")
	t.cleanup()
	clampCase(t, "vertical", "grid")
	t.cleanup()
	clampCase(t, "horizontal", "grid")
	t.cleanup()
	clampCase(t, "horizontal", "list")
end)

add("tray-actions-meet-the-touch-floor", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local trailingActions: { RowAction } = {
			{ id = "flag", label = "Flag" },
			{ id = "delete", label = "Delete", role = "destructive" },
		}
		return UI.RowActions "Row" {
			open = Compose.cell("trailing" :: "leading" | "trailing" | nil),
			Size = UDim2.new(0, 400, 0, 44),
			content = UI.Text { text = "Row" },
			trailing = trailingActions,
		}
	end, { size = Vector2.new(600, 300), frames = 30 })
	local row = t.find(stage, "Row")
	local tray = row and row:FindFirstChild("trailing")
	t.check("the tray is open", tray ~= nil and t.as(tray, "Frame").Visible and t.as(tray, "Frame").AbsoluteSize.X > 0)
	if not tray then
		return
	end
	for _, id in { "flag", "delete" } do
		local button = t.maybe(tray:FindFirstChild(id), "TextButton")
		t.check(`{id} is a selectable button`, button ~= nil and button:IsA("GuiButton") and button.Selectable)
		if button then
			t.check(`{id} is at least 44 px tall`, button.AbsoluteSize.Y >= 43.5, button.AbsoluteSize)
			t.check(`{id} label fits`, t.fits(button) or (function()
				for _, node in button:GetDescendants() do
					if node:IsA("TextLabel") and node.ContentText ~= "" then
						return t.fits(node)
					end
				end
				return false
			end)())
		end
	end
	local delete, flag =
		t.maybe(tray:FindFirstChild("delete"), "TextButton"), t.maybe(tray:FindFirstChild("flag"), "TextButton")
	if delete and flag then
		local danger, plain = delete:GetStyled("BackgroundColor3"), flag:GetStyled("BackgroundColor3")
		t.note("plates", {
			delete = { tostring(danger), delete:GetTags(), delete.BackgroundTransparency },
			flag = { tostring(plain), flag:GetTags(), flag.BackgroundTransparency },
		})
		t.check(
			"the destructive plate paints differently from the default plate",
			danger ~= plain,
			{ tostring(danger), tostring(plain) }
		)
	end
end)

local function departureCase(t: LiveTest, entry: ThemeEntry, edge: string, scroll: boolean)
	local fired = 0
	local departing: GuiObject? = nil
	local actionSize: UDim2? = nil
	local actionVisible: boolean? = nil
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local action: RowAction = {
			id = "delete",
			label = "Delete",
			role = "destructive" :: "destructive",
			onActivate = function()
				fired += 1
				if departing then
					actionSize = t.as(departing, "Frame").Size
					local content = departing:FindFirstChild("Content")
					if content and content:IsA("GuiObject") then
						actionVisible = content.Visible
					end
				end
			end,
		}
		local list: FrameNativeProps = {
			Name = "Rows",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder },
			Host.UIPadding {
				PaddingLeft = UDim.new(0, 17),
				PaddingRight = UDim.new(0, 17),
				PaddingTop = UDim.new(0, 17),
			},
			UI.RowActions "Row" {
				LayoutOrder = 1,
				Size = UDim2.new(1, 0, 0, 70),
				leading = if edge == "leading" then { action } else nil,
				trailing = if edge == "trailing" then { action } else nil,
				content = UI.Button { Name = "Body", label = "Body", Size = UDim2.fromScale(1, 1) },
			},
			Host.Frame "Next" { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1 },
		}
		local host = if scroll
			then Host.ScrollingFrame "Scroll" {
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.new(1, -32, 0, 300),
				CanvasSize = UDim2.fromOffset(0, 600),
				BackgroundTransparency = 1,
				Host.Frame(list),
			}
			else Host.Frame "Scroll" {
				Position = UDim2.fromOffset(16, 16),
				Size = UDim2.new(1, -32, 0, 300),
				BackgroundTransparency = 1,
				Host.Frame(list),
			}
		return host
	end, { size = Vector2.new(900, 400), theme = entry.package, motionLevel = "normal", frames = 30 })
	local where = `{entry.name} {edge} scroll={scroll}`
	local row = t.maybe(t.find(stage, "Row"), "Frame")
	departing = row
	local nextFrame = t.maybe(t.find(stage, "Next"), "Frame")
	local body = t.maybe(t.find(stage, "Body"), "TextButton")
	local content = row and row:FindFirstChild("Content")
	t.check(where .. " the row mounted", row ~= nil and nextFrame ~= nil and body ~= nil and content ~= nil)
	if not row or not nextFrame or not body or not content then
		return
	end
	t.stable(row)
	local restY = nextFrame.AbsolutePosition.Y
	GuiService.SelectedObject = body
	t.settle(2)
	local inputAction = nil
	for _, node in t.inputContexts() do
		if node.Name == "FacetRowActionsDelete" and node.Enabled then
			inputAction = node:FindFirstChild("RowActionsDelete")
		end
	end
	t.check(where .. " the delete action exists", inputAction ~= nil)
	if not inputAction then
		GuiService.SelectedObject = nil
		return
	end
	t.as(inputAction, "InputAction"):Fire(true)
	t.as(inputAction, "InputAction"):Fire(false)
	GuiService.SelectedObject = nil
	local collapsedFrames, leaks, frames = 0, {}, 0
	for _ = 1, 120 do
		RunService.RenderStepped:Wait()
		frames += 1
		if row.Parent == nil or fired > 0 then
			break
		end
		if nextFrame.AbsolutePosition.Y < restY - 1 then
			collapsedFrames += 1
			for _, node in content:GetDescendants() do
				if node:IsA("GuiObject") and t.visible(node) and node.AbsoluteSize.X > 0.5 then
					local seen = t.clipped(node)
					if seen then
						table.insert(leaks, { node.Name, seen.x, seen.w, nextFrame.AbsolutePosition.Y })
					end
				end
			end
			local seen = t.clipped(t.as(content, "Frame"))
			if seen then
				table.insert(leaks, { "Content", seen.x, seen.w })
			end
		end
	end
	t.note(where .. " frames", { frames = frames, collapsed = collapsedFrames })
	t.check(
		where .. " the row finished collapsing before the action ran",
		actionSize ~= nil and actionSize.Y.Scale == 0 and actionSize.Y.Offset <= 0.5,
		actionSize
	)
	t.check(where .. " the departing content is hidden when the action runs", actionVisible == false, actionVisible)
	t.check(where .. " nothing of the departing row paints while the next row rises", #leaks == 0, leaks)
	t.settle(10)
	t.check(where .. " the action ran exactly once", fired == 1, fired)
end

add("departure-clears-before-reflow", {}, function(t)
	local list = { t.themes[1] }
	local ornate = theme(t, "ornate") or theme(t, "fantasy")
	if ornate then
		table.insert(list, ornate)
	end
	t.note(
		"themes",
		(function()
			local names = {}
			for _, entry in list do
				table.insert(names, entry.name)
			end
			return names
		end)()
	)
	t.check("an ornate package is available", ornate ~= nil)
	for _, entry in list do
		for _, scroll in { true, false } do
			for _, edge in { "leading", "trailing" } :: { "leading" | "trailing" } do
				departureCase(t, entry, edge, scroll)
				t.cleanup()
			end
		end
	end
end)

add("plate-decoration-stays-inside-the-band", {}, function(t)
	local list = { t.themes[1] }
	local ornate = theme(t, "ornate") or theme(t, "fantasy")
	if ornate then
		table.insert(list, ornate)
	end
	for _, entry in list do
		local open: SideCell
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			open = (function(value: ("leading" | "trailing")?): SideCell
				return Compose.cell(value)
			end)(nil)
			local trailingActions: { RowAction } = {
				{ id = "flag", label = "Flag" },
				{ id = "delete", label = "Delete", role = "destructive" },
			}
			return UI.RowActions "Row" {
				open = open,
				Size = UDim2.new(0, 500, 0, 56),
				content = UI.Button { label = "Row", Size = UDim2.fromScale(1, 1) },
				trailing = trailingActions,
			}
		end, { size = Vector2.new(700, 300), theme = entry.package, motionLevel = "normal", frames = 20 })
		local row = t.get(stage, "Row", "Frame")
		local worst, narrowest, sampled, overhang, plateWidth = 0, math.huge, 0, 0, math.huge
		local function sample()
			local found = t.maybe(row:FindFirstChild("trailing"), "Frame")
			if not found or not found.Visible or found.AbsoluteSize.X < 0.5 then
				return
			end
			local band = t.rect(found)
			for _, id in { "flag", "delete" } do
				local plate = t.maybe(found:FindFirstChild(id), "TextButton")
				if plate and plate.AbsoluteSize.X > 0 then
					sampled += 1
					narrowest = math.min(narrowest, band.w)
					plateWidth = math.min(plateWidth, plate.AbsoluteSize.X)
					local paint = plate:GetDescendants()
					table.insert(paint, plate)
					for _, node in paint do
						if node:IsA("GuiObject") and t.visible(node) and node.AbsoluteSize.X > 0.5 then
							local raw = t.rect(node)
							overhang = math.max(overhang, band.x - raw.x, raw.r - band.r)
							local seen = t.clipped(node)
							if seen then
								worst =
									math.max(worst, band.x - seen.x, seen.r - band.r, band.y - seen.y, seen.b - band.b)
							end
						end
					end
				end
			end
		end
		open:set("trailing")
		for _ = 1, 40 do
			RunService.RenderStepped:Wait()
			sample()
		end
		open:set(nil)
		for _ = 1, 60 do
			RunService.RenderStepped:Wait()
			sample()
		end
		t.note(
			entry.name .. " sample",
			{ sampled = sampled, narrowest = narrowest, rawOverhang = overhang, plateWidth = plateWidth }
		)
		t.check(entry.name .. " the flight sampled mounted plates", sampled >= 20, sampled)
		t.check(
			entry.name .. " the close flight narrowed the band below 8 px over a mounted plate",
			narrowest < 8,
			narrowest
		)
		t.check(entry.name .. " a fixed-width plate overhung the narrowed band before clipping", overhang > 8, overhang)
		t.check(entry.name .. " no painted plate decoration leaves the band", worst <= 0.5, worst)
		t.cleanup()
	end
end)

local function screenCenter(node: GuiObject): { number }
	local inset = GuiService:GetGuiInset()
	local center = node.AbsolutePosition + node.AbsoluteSize / 2
	return { math.floor(center.X + 0.5), math.floor(center.Y + inset.Y + 0.5) }
end

interactive("tray-keys-and-hover", {}, function(t)
	local value: { fired: { string }, stage: Instance?, open: SideCell?, tray: Instance? } = { fired = {} }
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.open = (function(value: ("leading" | "trailing")?): SideCell
			return Compose.cell(value)
		end)(nil)
		local trailingActions: { RowAction } = {
			{
				id = "flag",
				label = "Flag",
				onActivate = function()
					table.insert(value.fired, "flag")
				end,
			},
			{
				id = "delete",
				label = "Delete",
				onActivate = function()
					table.insert(value.fired, "delete")
				end,
			},
		}
		return UI.RowActions "Row" {
			open = value.open,
			Size = UDim2.new(0, 500, 0, 56),
			content = UI.Button { Name = "Body", label = "Row body", Size = UDim2.fromScale(1, 1) },
			trailing = trailingActions,
		}
	end, { size = Vector2.new(700, 300), frames = 20 })
	local row = t.get(assert(value.stage), "Row", "Frame")
	GuiService.SelectedObject = t.get(row, "Body", "TextButton")
	t.settle(2)
	assert(value.open):set("trailing")
	t.settle(10)
	value.tray = assert(row:FindFirstChild("trailing"))
	t.check("opening the tray selects its first action", selectedName() == "flag", selectedName())
	return value
end, {
	afterRight = function(t, value)
		t.check("Right moves the native selection to the next tray action", selectedName() == "delete", selectedName())
	end,
	afterReturn = function(t, value)
		t.check(
			"Return runs the selected tray action once",
			#value.fired == 1 and value.fired[1] == "delete",
			value.fired
		)
		t.check("the tray closed after the action", value.open:peek() == nil, value.open:peek())
		GuiService.SelectedObject = nil
		value.open:set("trailing")
		t.settle(12)
		local flag = value.tray:FindFirstChild("flag")
		value.idle = tostring(flag:GetStyled("BackgroundColor3"))
		t.note("flag path", flag:GetFullName())
		t.note("flag screen center", screenCenter(flag))
	end,
	afterHover = function(t, value)
		local flag = value.tray:FindFirstChild("flag")
		t.check(
			"the pointer puts the tray action in the Hover state",
			flag.GuiState == Enum.GuiState.Hover,
			flag.GuiState
		)
		local hovered = tostring(flag:GetStyled("BackgroundColor3"))
		t.check("the hovered plate paints the hover color", hovered ~= value.idle, { value.idle, hovered })
	end,
})

interactive("header-sort-keys", {}, function(t)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns1045: { RacerColumn } = {
			{ id = "name", label = "Name", resizable = false },
			{ id = "laps", label = "Laps", width = 140, resizable = false },
		}
		value.sort = (function(value: { column: string, direction: "ascending" | "descending" }?): SortCell
			return Compose.cell(value)
		end)(nil)
		return racers(UI, "Racers", {
			from = rows(8),
			key = "id",
			sort = value.sort,
			selectionMode = "single" :: "single",
			columns = columns1045,
		})
	end, { size = Vector2.new(600, 500), frames = 20 })
	local header = t.get(value.stage, "Header", "ScrollingFrame")
	value.nameSort = t.as(t.as(header:FindFirstChild("name"), "GuiObject"):FindFirstChild("Sort"), "GuiObject")
	value.lapsSort = t.as(t.as(header:FindFirstChild("laps"), "GuiObject"):FindFirstChild("Sort"), "GuiObject")
	GuiService.SelectedObject = value.nameSort
	t.settle(2)
	t.check("the name sort button holds the selection", GuiService.SelectedObject == value.nameSort)
	return value
end, {
	afterReturn = function(t, value)
		local order = value.sort:peek()
		t.check(
			"Return sorts by name ascending",
			order and order.column == "name" and order.direction == "ascending",
			order
		)
	end,
	afterReturnAgain = function(t, value)
		local order = value.sort:peek()
		t.check(
			"a second Return flips to descending",
			order and order.column == "name" and order.direction == "descending",
			order
		)
	end,
	afterRight = function(t, value)
		t.check("Right walks to the next sort header", GuiService.SelectedObject == value.lapsSort, selectedName())
	end,
	afterReturnLaps = function(t, value)
		local order = value.sort:peek()
		t.check(
			"Return on the second header sorts it ascending",
			order and order.column == "laps" and order.direction == "ascending",
			order
		)
	end,
	afterDown = function(t, value)
		local selected = GuiService.SelectedObject
		t.check("Down leaves the header for a row", selected ~= nil and selected.Name == "RowHit", selectedName())
		t.note("row after Down", selectedRow())
	end,
	afterUp = function(t, value)
		t.check(
			"Up re-enters the header",
			GuiService.SelectedObject == value.lapsSort or GuiService.SelectedObject == value.nameSort,
			selectedName()
		)
		GuiService.SelectedObject = nil
	end,
})

interactive("left-reaches-this-rows-minus", {}, function(t)
	local value: { fired: { string }, stage: Instance? } = { fired = {} }
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns1109: { RacerColumn } =
			{ { id = "name", label = "Name" }, { id = "laps", label = "Laps", width = 120 } }
		return racers(UI, "Racers", {
			from = rows(6),
			key = "id",
			selectionMode = "single" :: "single",
			editing = Compose.cell(true),
			columns = columns1109,
			rowActions = function(_, key): RowActionsShape?
				local trailingActions: { RowAction } = {
					{
						id = "delete",
						label = "Delete",
						role = "destructive",
						onActivate = function()
							table.insert(value.fired, "delete:" .. tostring(key))
						end,
					},
				}
				return {
					editing = Compose.cell(true),
					trailing = trailingActions,
				}
			end,
		})
	end, { size = Vector2.new(700, 500), frames = 24 })
	local hit = t.as(t.as(rowOf(assert(value.stage), "r2"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	GuiService.SelectedObject = hit
	t.settle(2)
	t.check("r2 holds the selection", GuiService.SelectedObject == hit, selectedName())
	return value
end, {
	afterLeft = function(t, value)
		local selected = GuiService.SelectedObject
		t.check("Left selects a minus", selected ~= nil and selected.Name == "Delete", selectedName())
		t.check("the minus belongs to r2", selectedRow() == "r2", selectedRow())
	end,
	afterReturn = function(t, value)
		t.check("Return deletes r2 only", #value.fired == 1 and value.fired[1] == "delete:r2", value.fired)
		GuiService.SelectedObject = nil
	end,
})

interactive("collapsed-column-leaves-the-ring", {}, function(t)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls)
		local columns1152: { RacerColumn } = {
			{ id = "name", label = "Name", minWidth = 200 },
			{ id = "laps", label = "Laps", width = 120, minWidth = 120, priority = 1 },
		}
		return racers(UI, "Racers", {
			from = rows(6),
			key = "id",
			selectionMode = "single" :: "single",
			columns = columns1152,
		})
	end, { size = Vector2.new(280, 500), frames = 24 })
	local header = t.get(value.stage, "Header", "ScrollingFrame")
	local hidden = t.as(header:FindFirstChild("laps"), "Frame")
	value.hidden = hidden
	t.check("the laps column is collapsed", hidden.Visible == false)
	t.check(
		"a More button shows on the rows",
		t.as(rowOf(value.stage, "r1"), "Frame"):FindFirstChild("Details", true) ~= nil
	)
	GuiService.SelectedObject =
		t.as(t.as(header:FindFirstChild("name"), "GuiObject"):FindFirstChild("Sort"), "GuiObject")
	t.settle(2)
	value.visited, value.connection = watchSelection()
	return value
end, {
	afterWalk = function(t, value)
		value.connection:Disconnect()
		local names: { string } = {}
		local hidden: { string } = {}
		for _, node in value.visited do
			table.insert(names, node.Name)
			if not t.visible(node) then
				hidden[#hidden + 1] = node:GetFullName()
			end
		end
		t.note("visited", names)
		t.check("the walk visited several stops", #names >= 3, names)
		t.check("no hidden node was ever selected", #hidden == 0, hidden)
		local details = t.as(t.as(rowOf(value.stage, "r1"), "Frame"):FindFirstChild("Details", true), "TextButton")
		GuiService.SelectedObject = details
		t.settle(2)
	end,
	afterReturn = function(t, value)
		local plate = nil
		for _, node in value.stage:FindFirstAncestorWhichIsA("ScreenGui"):GetDescendants() do
			if node.Name == "FullValue" and t.visible(node) then
				plate = node
			end
		end
		t.check(
			"Return opens the plate with the collapsed value",
			plate ~= nil and plate.ContentText == "1",
			plate and plate.ContentText
		)
		GuiService.SelectedObject = nil
	end,
})

interactive("return-toggles-multi-selection", {}, function(t)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local selection: SelectionCell = Compose.cell({})
		value.selection = selection
		local columns: { RacerColumn } = { { id = "name", label = "Name" } }
		local editing: BooleanCell = Compose.cell(true)
		return racers(UI, nil, {
			Name = "Racers",
			from = rows(6),
			key = "id",
			selection = selection,
			selectionMode = "multiple" :: "multiple",
			editing = editing,
			columns = columns,
		})
	end, { size = Vector2.new(500, 400), frames = 20 })
	GuiService.SelectedObject =
		t.as(t.as(rowOf(assert(value.stage), "r1"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	t.settle(2)
	return value
end, {
	afterReturn = function(t, value)
		t.check("Return selects r1", value.selection:peek().r1 == true, value.selection:peek())
	end,
	afterDown = function(t, value)
		t.check("Down moves to r2", selectedRow() == "r2", selectedRow())
		t.check(
			"Down keeps the selection",
			value.selection:peek().r1 == true and not value.selection:peek().r2,
			value.selection:peek()
		)
	end,
	afterReturnTwo = function(t, value)
		local now = value.selection:peek()
		t.check("Return adds r2", now.r1 == true and now.r2 == true, now)
	end,
	afterReturnThree = function(t, value)
		local now = value.selection:peek()
		t.check("Return again removes r2", now.r1 == true and not now.r2, now)
		GuiService.SelectedObject = nil
	end,
})

type StripValue = { activations: { { string } }, stage: Frame, strip: Instance? }

interactive("horizontal-list-keys", {}, function(t: LiveTest): StripValue
	local activations: { { string } } = {}
	local value = { activations = activations }
	value.stage = t.mount(function(UI: FacetControls)
		return UI.VirtualList "Strip" {
			from = rows(40),
			key = "id",
			itemSize = 140,
			direction = "horizontal" :: "horizontal",
			Size = UDim2.fromOffset(600, 120),
			onActivate = function(item: Racer, _: number, input: InputObject?)
				table.insert(activations, { item.id, if input then assert(input).KeyCode.Name else "nil" })
			end,
			render = function(current: RacerValue)
				return UI.Text { text = current:peek().name }
			end,
		}
	end, { size = Vector2.new(800, 400), frames = 20 })
	value.strip = t.find(value.stage, "Strip")
	GuiService.SelectedObject =
		t.as(t.as(rowOf(assert(value.strip), "r1"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	t.settle(2)
	return value
end, {
	afterRight = function(t: LiveTest, value: StripValue)
		t.check("Right moves along the strip", selectedRow() == "r2", selectedRow())
		t.check("moving activates nothing", #value.activations == 0, value.activations)
	end,
	afterReturn = function(t: LiveTest, value: StripValue)
		t.check(
			"Return activates the selected item once",
			#value.activations == 1 and value.activations[1][1] == "r2",
			value.activations
		)
		t.as(value.strip, "ScrollingFrame").CanvasPosition = Vector2.new(700, 0)
		t.settle(6)
		t.check("an engine scroll activates nothing", #value.activations == 1, value.activations)
		GuiService.SelectedObject = nil
	end,
})

interactive("drag-across-rows-after-page-scroll", {}, function(t)
	local value = { reorders = {} }
	value.stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local columns1293: { RacerColumn } = { { id = "name", label = "Name" } }
		return Host.ScrollingFrame "Page" {
			Size = UDim2.fromScale(1, 1),
			CanvasSize = UDim2.fromOffset(0, 1400),
			BackgroundTransparency = 1,
			Host.Frame "Holder" {
				Position = UDim2.fromOffset(0, 200),
				Size = UDim2.fromOffset(500, 700),
				BackgroundTransparency = 1,
				racers(UI, "Racers", {
					from = rows(10),
					key = "id",
					scrolls = false,
					header = false,
					reorderable = true,
					onReorder = function(keys, slot)
						table.insert(value.reorders, { keys = keys, slot = slot })
					end,
					columns = columns1293,
				}),
			},
		}
	end, { size = Vector2.new(600, 600), frames = 20 })
	local page = t.get(value.stage, "Page", "ScrollingFrame")
	page.CanvasPosition = Vector2.new(0, 120)
	t.settle(4)
	value.body = t.find(value.stage, "Body")
	local handle = t.as(t.as(rowOf(assert(value.body), "r1"), "Frame"):FindFirstChild("RowHit", true), "TextButton")
	value.height = t.as(rowOf(assert(value.body), "r1"), "Frame").AbsoluteSize.Y
	local start = screenCenter(handle)
	value.start = start
	t.note("handle start", start)
	t.note("row height", value.height)
	t.note("path", {
		start,
		{ start[1], start[2] + math.floor(value.height) },
		{ start[1], start[2] + math.floor(value.height * 2.2) },
	})
	return value
end, {
	afterDrag = function(t, value)
		t.note("reorders", value.reorders)
		local expectedSlot = 2
		t.check("one reorder committed", #value.reorders == 1, value.reorders)
		local first = value.reorders[1]
		t.check("the original row r1 moved", first ~= nil and first.keys[1] == "r1" and #first.keys == 1, first)
		t.check(
			"the slot is the row under the pointer after the page scroll",
			first ~= nil and first.slot == expectedSlot,
			first and first.slot
		)
		t.check("the drag feedback is gone", value.stage:FindFirstChild("DragLabel", true) == nil)
	end,
})

return cases
