--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local centre = Kit.centre
local Mail = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_bugs_mail)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type RadialAnchorPoint = typeof(require("@repo/tools/typecheck/aliases").RadialAnchorPoint)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local pointer = Mail.pointer
local cases: { Case } = Kit.joined({ Mail.cases })

local add = Kit.add(cases)

add("range-knobs-flush", {}, function(t: LiveTest)
	local mouse = pointer(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		value.range = Compose.cell({ lower = 0, upper = 100 })
		value.single = Compose.cell(0)
		value.vertical = Compose.cell(0)
		local function art(side: number): () -> Instance
			return function()
				return Host.Frame "Art" {
					Size = UDim2.fromOffset(side, side),
					BackgroundColor3 = Color3.new(1, 1, 1),
					Host.UICorner { CornerRadius = UDim.new(0.5, 0) },
				}
			end
		end
		return Host.Frame "Column" {
			Size = UDim2.fromOffset(420, 600),
			Position = UDim2.fromOffset(100, 60),
			BackgroundTransparency = 1,
			Host.UIListLayout { Padding = UDim.new(0, 24), SortOrder = Enum.SortOrder.LayoutOrder },
			UI.Slider "Band" {
				LayoutOrder = 1,
				value = value.range,
				range = true :: true,
				minGap = 10,
				min = 0,
				max = 100,
				step = 1,
				Size = UDim2.fromOffset(420, 0),
				thumbContent = function(info)
					return art(if info.thumb == "lower" then 12 else 40)()
				end,
			},
			UI.Slider "Plain" {
				LayoutOrder = 2,
				value = value.single,
				min = 0,
				max = 100,
				step = 1,
				Size = UDim2.fromOffset(420, 0),
			},
			UI.Slider "Tall" {
				LayoutOrder = 3,
				value = value.vertical,
				axis = "y" :: "y",
				min = 0,
				max = 100,
				step = 1,
				Size = UDim2.fromOffset(0, 240),
			},
		}
	end, { frames = 20 })
	local function part(slider: string, name: string): GuiObject
		return t.get(assert(t.find(stage, slider)), name, "Frame")
	end
	local function knobArt(slider: string, handle: string): GuiObject
		local node = part(slider, handle)
		local knob = node:FindFirstChild("Art", true) or node:FindFirstChild("Knob")
		return (knob or node) :: GuiObject
	end
	local rail = part("Band", "Rail")
	local lower, upper = knobArt("Band", "HandleLower"), knobArt("Band", "HandleUpper")
	local rx, rr = rail.AbsolutePosition.X, rail.AbsolutePosition.X + rail.AbsoluteSize.X
	t.note("band rail", { rx, rr })
	t.near("the 12 px lower knob starts at the rail start", lower.AbsolutePosition.X, rx, 1)
	t.near("the 40 px upper knob ends at the rail end", upper.AbsolutePosition.X + upper.AbsoluteSize.X, rr, 1)
	t.near("the lower art measures 12", lower.AbsoluteSize.X, 12, 0.5)
	t.near("the upper art measures 40", upper.AbsoluteSize.X, 40, 0.5)
	local fill = part("Band", "Fill")
	t.near("the fill starts under the lower knob centre", fill.AbsolutePosition.X, centre(lower).X, 1)
	t.near(
		"the fill ends under the upper knob centre",
		fill.AbsolutePosition.X + fill.AbsoluteSize.X,
		centre(upper).X,
		1
	)
	local plainRail, plainKnob = part("Plain", "Rail"), knobArt("Plain", "Thumb")
	t.near(
		"the default knob starts at its rail start at 0",
		plainKnob.AbsolutePosition.X,
		plainRail.AbsolutePosition.X,
		1
	)
	value.single:set(100)
	t.settle(6)
	t.near(
		"the default knob ends at its rail end at 100",
		plainKnob.AbsolutePosition.X + plainKnob.AbsoluteSize.X,
		plainRail.AbsolutePosition.X + plainRail.AbsoluteSize.X,
		1
	)
	local tallRail, tallKnob = part("Tall", "Rail"), knobArt("Tall", "Thumb")
	t.near(
		"the vertical knob sits on the rail bottom at 0",
		tallKnob.AbsolutePosition.Y + tallKnob.AbsoluteSize.Y,
		tallRail.AbsolutePosition.Y + tallRail.AbsoluteSize.Y,
		1
	)
	value.vertical:set(100)
	t.settle(6)
	t.near("the vertical knob meets the rail top at 100", tallKnob.AbsolutePosition.Y, tallRail.AbsolutePosition.Y, 1)
	local half = rx + 20 + (rr - rx - 40) / 2
	mouse.drag(centre(upper), Vector2.new(half, centre(upper).Y))
	t.settle(6)
	t.near("a real drag of the upper knob to the middle of its travel reads 50", value.range:peek().upper, 50, 1)
	t.near("the dragged upper knob centre follows the pointer", centre(upper).X, half, 1.5)
	mouse.drag(centre(upper), Vector2.new(rr + 60, centre(upper).Y))
	t.settle(6)
	t.check("a drag past the rail end reads the maximum", value.range:peek().upper == 100, value.range:peek())
	t.near(
		"the upper knob stops flush at the rail end after a drag",
		upper.AbsolutePosition.X + upper.AbsoluteSize.X,
		rr,
		1
	)
	mouse.drag(centre(lower), Vector2.new(half, centre(lower).Y))
	t.settle(6)
	t.near("a real drag of the lower knob to the middle reads 50", value.range:peek().lower, 50, 1)
	mouse.drag(centre(lower), Vector2.new(rx - 60, centre(lower).Y))
	t.settle(6)
	t.check("a drag past the rail start reads the minimum", value.range:peek().lower == 0, value.range:peek())
	t.near("the lower knob stops flush at the rail start after a drag", lower.AbsolutePosition.X, rx, 1)
	mouse.drag(centre(lower), Vector2.new(rr, centre(lower).Y))
	t.settle(6)
	local band = value.range:peek()
	t.check("a lower drag past the upper knob stops at minGap", band.lower == 90 and band.upper == 100, band)
end)

add("radial-tool-captions-near-phone-edge", {}, function(t: LiveTest)
	t.device({ device = "iphone_14", orientation = Enum.ScreenOrientation.Portrait, frames = 30 })
	local mouse = pointer(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local items: { RadialItem } = {
			{ id = "plant", label = "Plant", onSelect = function() end },
			{ id = "harvest", label = "Harvest", onSelect = function() end },
			{ id = "plow", label = "Plow", onSelect = function() end },
		}
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.RadialMenu "Tools" {
				Position = UDim2.fromOffset(16, 300),
				label = "Tools",
				items = items,
			},
		}
	end, { size = Vector2.new(390, 844), motionLevel = "normal" })
	local launcher = t.get(stage, "Launcher", "TextButton")
	mouse.click(centre(launcher))
	t.settle(40)
	local panel = t.find(stage, "RadialPanel")
	t.check("real touch opens the Tools menu", panel ~= nil and t.visible(panel))
	if not panel then
		return
	end
	t.note("caption presentation", panel:GetAttribute("Presentation"))
	t.check("the launcher caption is hidden below Close", not launcher.Visible)
	for _, entry in { { "plant", "Plant" }, { "harvest", "Harvest" }, { "plow", "Plow" } } do
		local button = t.maybe(t.find(stage, entry[1]), "TextButton")
		t.check(entry[2] .. " action mounts", button ~= nil and t.visible(button))
		if button then
			local caption = button:FindFirstChild("Title", true) or button
			t.check(
				entry[2] .. " caption is complete and fits",
				t.as(caption, "TextButton").ContentText == entry[2] and t.fits(t.as(caption, "TextButton")),
				{
					t.as(caption, "TextButton").ContentText,
					t.as(caption, "TextButton").TextBounds,
					t.as(caption, "TextButton").AbsoluteSize,
				}
			)
			t.inside(entry[2] .. " caption stays in its action", t.as(caption, "TextButton"), button, 1)
		end
	end
	mouse.click(centre(t.get(stage, "Center", "TextButton")))
	t.settle(40)
	t.check("Close restores the launcher", launcher.Visible and t.find(stage, "RadialPanel") == nil)
end)

add("radial-list-bounds-in-short-room", {}, function(t)
	local mouse = pointer(t)
	local chosen = ""
	local expand = function() end
	local stage = t.mount(function(UI: FacetControls, _Host: RobloxHost, C: ComposeModule)
		local title = C.cell("Crew commands")
		local waitLabel = C.cell("Wait here")
		local anchor: RadialAnchorPoint = { x = 80, y = 60 }
		expand = function()
			title:set(
				"Crew commands for the next rescue approach: inspect the route, confirm the crossing and wait for the rest of the team before moving to the next checkpoint"
			)
			waitLabel:set("Wait here while the advance team checks the next crossing")
		end
		return UI.RadialMenu "Commands" {
			label = title,
			anchor = anchor,
			clearance = 160,
			isPresented = C.cell(true),
			items = {
				{
					id = "ready",
					label = "Ready",
					onSelect = function()
						chosen = "ready"
					end,
				},
				{
					id = "wait",
					label = waitLabel,
					onSelect = function()
						chosen = "wait"
					end,
				},
				{
					id = "follow",
					label = "Follow me",
					onSelect = function()
						chosen = "follow"
					end,
				},
				{
					id = "thanks",
					label = "Thanks",
					onSelect = function()
						chosen = "thanks"
					end,
				},
			} :: { RadialItem },
		}
	end, { size = Vector2.new(844, 390) })
	t.settle(30)
	local panel = t.get(stage, "RadialPanel", "ScrollingFrame")
	t.check("short room uses the list fallback", panel:GetAttribute("Presentation") == "list")
	t.check("short commands do not fill the wide viewport", panel.AbsoluteSize.X < 500, panel.AbsoluteSize)
	local close = t.get(stage, "Center", "TextButton")
	local title = t.get(stage, "SelectionPreview", "TextLabel")
	local row = t.get(stage, "ready", "TextButton")
	t.check(
		"title aligns with the list",
		math.abs(title.AbsolutePosition.X - row.AbsolutePosition.X) < 1,
		{ title.AbsolutePosition.X, row.AbsolutePosition.X }
	)
	t.check(
		"Close aligns with the list",
		math.abs(close.AbsolutePosition.X + close.AbsoluteSize.X - row.AbsolutePosition.X - row.AbsoluteSize.X) < 1,
		{ close.AbsolutePosition.X + close.AbsoluteSize.X, row.AbsolutePosition.X + row.AbsoluteSize.X }
	)
	for _, id in { "ready", "wait", "follow", "thanks" } do
		local button = t.get(stage, id, "TextButton")
		local caption = button:FindFirstChild("Title", true) or button
		t.check(id .. " label fits", t.fits(t.as(caption, "TextButton")))
		t.inside(id .. " stays inside the list", button, panel, 1)
	end
	expand()
	t.settle(30)
	t.check(
		"long title wraps downward",
		title.AbsoluteSize.Y > 40 and title.AbsolutePosition.Y >= 0,
		title.AbsoluteSize
	)
	local firstRow = math.huge
	for _, id in { "ready", "wait", "follow", "thanks" } do
		firstRow = math.min(firstRow, t.get(stage, id, "TextButton").AbsolutePosition.Y)
	end
	t.check("list clears the wrapped title", firstRow >= title.AbsolutePosition.Y + title.AbsoluteSize.Y + 8, {
		titlePosition = title.AbsolutePosition,
		titleSize = title.AbsoluteSize,
		firstRow = firstRow,
		gap = firstRow - title.AbsolutePosition.Y - title.AbsoluteSize.Y,
	})
	local longCaption = t.get(stage, "wait", "TextButton"):FindFirstChild("Title", true) or t.find(stage, "wait")
	t.check("long command label fits after width growth", t.fits(t.as(longCaption, "TextButton")))
	mouse.click(centre(t.get(stage, "ready", "TextButton")))
	t.settle(30)
	t.check("real touch commits the command", chosen == "ready", chosen)
end)

return cases
