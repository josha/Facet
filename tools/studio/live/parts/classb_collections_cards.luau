--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local VerifyRoblox = (require :: (Instance) -> typeof(require("@verify/src/roblox")))(
	game:GetService("ReplicatedStorage"):WaitForChild("FacetVerify"):WaitForChild("roblox")
)
type Racer = typeof(require("@repo/tools/typecheck/live").Racer)
type RacerTableSpec = typeof(require("@repo/tools/typecheck/live").RacerTableSpec)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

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

return { cases = cases, racers = racers, rowOf = rowOf, rows = rows, selectedRow = selectedRow }
