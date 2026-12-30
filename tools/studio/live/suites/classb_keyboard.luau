--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local UserInputService = game:GetService("UserInputService")
local grown = Kit.grown
local contrast = Kit.contrast
local Traversal = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_keyboard_traversal)
local Forms = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_keyboard_forms)
local Packages = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_keyboard_packages)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local shipped = Traversal.shipped
local cases: { Case } = Kit.joined({ Traversal.cases, Forms.cases, Packages.cases })

local add = Kit.add(cases)

add("rating-fits-a-table-cell", {}, function(t)
	for _, entry in shipped(t) do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return UI.Screen "S" {
				Host.Frame "Cell" {
					Size = UDim2.fromOffset(132, 48),
					BackgroundTransparency = 1,
					UI.Rating "Fill" { value = Compose.cell(3), Size = UDim2.fromScale(1, 1) },
				},
				Host.Frame "Plain" {
					Size = UDim2.fromOffset(132, 48),
					BackgroundTransparency = 1,
					UI.Rating "Hug" { value = Compose.cell(3) },
				},
			}
		end, { size = Vector2.new(400, 300), theme = entry.package, frames = 10 })
		local cell = t.rect(t.get(stage, "Cell", "Frame"))
		local fill = assert(t.find(stage, "Fill"))
		local s1, s2, s5 =
			t.rect(t.get(fill, "Level1", "TextLabel")),
			t.rect(t.get(fill, "Level2", "TextLabel")),
			t.rect(t.get(fill, "Level5", "TextLabel"))
		t.check(`{entry.name} five stars fit the 132 px cell`, s5.r <= cell.r + 0.5 and s1.x >= cell.x - 0.5, {
			first = s1.x,
			last = s5.r,
			cell = { cell.x, cell.r },
		})
		local before, after = s1.x - cell.x, cell.r - s5.r
		t.check(`{entry.name} the leftover is on both sides`, before > 0 and after > 0, { before, after })
		t.near(`{entry.name} the run is centred in the cell`, before, after, 2)
		t.check(
			`{entry.name} the spacing follows the glyph`,
			(s2.x - s1.x - s1.w) / s1.w < 0.25,
			{ pitch = s2.x - s1.x, glyph = s1.w }
		)
		local hug = t.rect(t.get(stage, "Hug", "TextButton"))
		t.check(`{entry.name} a hugging rating fits the cell`, hug.w <= 132.5, hug.w)
		t.cleanup()
	end
end)

add("shortcut-hint-key-cap-anatomy", {}, function(t)
	local neutral = {}
	for _, entry in shipped(t) do
		for _, offset in { 0, 14 } do
			local where = `{entry.name} +{offset}`
			local stage = t.mount(function(UI: FacetControls)
				return UI.Screen "S" { UI.ShortcutHint "Hint" { keys = { { "K" } } } }
			end, { size = Vector2.new(400, 300), theme = grown(t, entry.package, offset), frames = 10 })
			local cap = t.get(stage, "Hint", "TextLabel")
			t.settle(4)
			local size = cap.AbsoluteSize
			local constraint = cap:FindFirstChildWhichIsA("UISizeConstraint")
			t.note(`{where} native cap geometry`, {
				authored = cap.Size,
				actual = size,
				floor = if constraint then { minimum = constraint.MinSize, maximum = constraint.MaxSize } else nil,
			})
			t.check(`{where} the cap shows its key`, t.fits(cap), { bounds = cap.TextBounds, size = size })
			t.check(`{where} the cap is painted`, cap:GetStyled("BackgroundTransparency") < 1)
			t.check(`{where} the cap is a key, not a button`, size.Y < 44 and not cap.Selectable, size)
			t.check(`{where} the cap is not narrower than tall`, size.X >= size.Y - 0.5, size)
			local ratio = contrast(cap:GetStyled("TextColor3"), cap:GetStyled("BackgroundColor3"))
			t.check(`{where} the key is readable on its cap`, ratio >= 4.5, ratio)
			if entry.name == "Neutral" then
				neutral[offset] = size
			elseif neutral[offset] then
				t.check(
					`{where} the cap stays within 1.6x of the neutral cap`,
					size.X <= neutral[offset].X * 1.6 and size.Y <= neutral[offset].Y * 1.6,
					{ size = size, neutral = neutral[offset] }
				)
			end
			if offset == 14 and neutral[0] and entry.name == "Neutral" then
				t.check(
					`{where} the cap grows with the text`,
					size.X * size.Y > neutral[0].X * neutral[0].Y and size.Y >= neutral[0].Y,
					{ now = size, before = neutral[0] }
				)
			end
			t.cleanup()
		end
	end
end)

add("clear-button-trailing-and-centred", {}, function(t)
	for _, framed in { false, true } do
		local where = if framed then "field chrome" else "bare field"
		local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
			return UI.Screen "S" {
				UI.TextInput "Name" {
					value = Compose.cell("typed"),
					clearButton = true,
					label = if framed then "Name" else nil,
					Size = if framed then UDim2.fromOffset(300, 0) else UDim2.fromOffset(300, 44),
				},
			}
		end, { size = Vector2.new(400, 300), frames = 12 })
		local clear = t.maybe(t.find(stage, "Clear"), "TextButton")
		local field = t.maybe(if framed then t.find(stage, "Input") else t.find(stage, "Name"), "GuiObject")
		t.check(`{where} the clear button shows`, clear ~= nil and t.visible(clear))
		if not (clear and field) then
			t.cleanup()
			continue
		end
		local c, f = t.rect(clear), t.rect(field)
		local inset = f.r - c.r
		t.check(`{where} the clear button is inside the trailing edge`, inset >= -0.5 and inset <= 12, inset)
		t.check(`{where} the clear button is in the trailing half`, c.x > f.x + f.w / 2, { clear = c.x, field = f })
		t.near(`{where} the clear button is vertically centred`, c.y + c.h / 2, f.y + f.h / 2, 1)
		if UserInputService.TouchEnabled or UserInputService.GamepadEnabled then
			t.check(`{where} the clear button is a 44 px target`, c.w >= 43.5 and c.h >= 43.5, { c.w, c.h })
		else
			t.near(`{where} the pointer clear button is 28 px wide inside the text line`, c.w, 28, 0.5)
			t.near(`{where} the pointer clear button is 28 px tall inside the text line`, c.h, 28, 0.5)
		end
		t.cleanup()
	end
end)

add("slider-rest-idle-resize-clearance", {}, function(t)
	local width = t.Facet.Compose.cell(Vector2.new(360, 200))
	local value: NumberCell = t.Facet.Compose.cell(50)
	local stage = t.mount(function(UI: FacetControls)
		return UI.Screen "S" {
			padding = 0,
			UI.Slider "Vol" { label = "Vol", value = value, min = 0, max = 100, Size = UDim2.fromScale(1, 0) },
		}
	end, { size = width, frames = 12 })
	local track, fill, thumb =
		t.get(stage, "Track", "Frame"), t.get(stage, "Fill", "Frame"), t.get(stage, "Thumb", "Frame")
	t.stable(thumb)
	local function atRest(where: string)
		local tr, fr, th = t.rect(track), t.rect(fill), t.rect(thumb)
		t.near(`{where} the fill shows half the track`, fr.w, tr.w * 0.5, 1)
		t.near(`{where} the fill starts at the track start`, fr.x, tr.x, 0.5)
		t.near(`{where} the thumb centre sits at half the track`, th.x + th.w / 2, tr.x + tr.w * 0.5, 1)
	end
	atRest("at rest")
	local writes = 0
	local connections: { RBXScriptConnection } = {}
	for _, node in { track, fill, thumb } do
		local connection: RBXScriptConnection = node.Changed:Connect(function(name: string)
			if name ~= "AbsolutePosition" and name ~= "AbsoluteSize" and name ~= "GuiState" then
				writes += 1
			end
		end)
		table.insert(connections, connection)
	end
	t.settle(30)
	for _, connection in connections do
		connection:Disconnect()
	end
	t.check("an idle slider writes no property in 30 frames", writes == 0, writes)
	local before = track.AbsoluteSize.X
	width:set(Vector2.new(560, 200))
	t.stable(track)
	t.settle(4)
	t.check("the track follows the resize", track.AbsoluteSize.X > before + 100, { before, track.AbsoluteSize.X })
	t.check("the value does not move", value:peek() == 50, value:peek())
	atRest("after the resize")
	value:set(0)
	t.settle(6)
	local label = t.get(assert(t.find(stage, "Vol")), "Label", "TextLabel")
	local glyphs = label.AbsolutePosition.X + label.TextBounds.X
	local gap = thumb.AbsolutePosition.X - glyphs
	t.check("the thumb at value 0 clears the label glyphs by 16 px", gap >= 15.5, {
		glyphs = glyphs,
		thumb = thumb.AbsolutePosition.X,
		gap = gap,
	})
	t.note("label to thumb gap at value 0", gap)
	t.cleanup()
	local steps: NumberCell = t.Facet.Compose.cell(9)
	local stepperStage = t.mount(function(UI: FacetControls)
		return UI.Screen "S" { UI.Stepper "Qty" { label = "Volume", value = steps, min = 0, max = 100, step = 1 } }
	end, { size = Vector2.new(400, 200), frames = 12 })
	local readout = t.get(assert(t.find(stepperStage, "Qty")), "Value", "TextLabel")
	local increase = t.get(stepperStage, "Increase", "TextButton")
	t.check(
		"the readout is centred",
		readout.TextXAlignment == Enum.TextXAlignment.Center,
		tostring(readout.TextXAlignment)
	)
	local incX, readW = increase.AbsolutePosition.X, readout.AbsoluteSize.X
	t.note("stepper readout before", { rect = t.rect(readout), authored = readout.Size, increase = t.rect(increase) })
	steps:set(10)
	t.settle(6)
	t.note("stepper readout after", { rect = t.rect(readout), authored = readout.Size, increase = t.rect(increase) })
	t.near("a wider number keeps the readout width", readout.AbsoluteSize.X, readW, 0.5)
	t.near("a wider number does not move the increase button", increase.AbsolutePosition.X, incX, 0.5)
	for _, name in { "Decrease", "Increase" } do
		local node = t.get(stepperStage, name, "TextButton")
		t.check(
			`{name} is 44 px on both axes`,
			node.AbsoluteSize.X >= 43.5 and node.AbsoluteSize.Y >= 43.5,
			node.AbsoluteSize
		)
	end
end)

return cases
