--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local storage = game:GetService("ReplicatedStorage")
local loadConsumer: (Instance) -> typeof(require("@repo/examples/consumer/src/screen")) = require
local visibleNamed = Kit.visibleNamed
local overlap = Kit.overlap
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type OutpostContext = typeof(require("@repo/examples/types").Context)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

type Built = (() -> unknown) | { screen: () -> unknown }
local outpostContext: OutpostContext

local OFFSETS = { 0, 4, 10, 14 }

local function grow(root: Instance, offset: number, base: { [Instance]: number })
	for _, node in root:GetDescendants() do
		if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) and not node.TextScaled then
			local label = node
			if base[node] == nil then
				base[node] = label:GetStyled("TextSize")
			end
			label.TextSize = base[node] + offset
		end
	end
end

local function pseudo(text: string): string
	local extra = math.ceil(#text * 0.4)
	local pad = string.rep("~", extra)
	return "[" .. text .. pad .. "]"
end

add("consumer-blurb-grows-with-text-size", {}, function(t)
	local module = storage:WaitForChild("FacetConsumerScreen")
	local screen = loadConsumer(module)
	local stage = t.mount(function(UI: FacetControls)
		return screen.build(t.Facet, UI)
	end, { size = Vector2.new(390, 844), frames = 20 })
	local blurb, count = t.maybe(t.find(stage, "Blurb"), "TextLabel"), t.maybe(t.find(stage, "Count"), "TextLabel")
	t.check("the blurb and the count mount", blurb ~= nil and count ~= nil)
	if not (blurb and count) then
		return
	end
	t.check("the blurb declares no text size of its own", blurb.TextSize == 8, blurb.TextSize)
	local base, last = {}, 0
	for _, offset in OFFSETS do
		grow(blurb, 0, base)
		base[blurb] = base[blurb] or blurb:GetStyled("TextSize")
		blurb.TextSize = base[blurb] + offset
		t.settle(6)
		local height = blurb.AbsoluteSize.Y
		t.note(`+{offset} blurb`, { textSize = blurb.TextSize, size = blurb.AbsoluteSize, bounds = blurb.TextBounds })
		if offset > 0 then
			t.check(`+{offset} the blurb is taller than at the smaller size`, height > last + 0.5, { height, last })
		end
		t.check(`+{offset} the blurb text fits its box`, t.fits(blurb), { blurb.TextBounds, blurb.AbsoluteSize })
		t.inside(`+{offset} the blurb stays inside the screen width`, blurb, stage, 1)
		t.check(
			`+{offset} the count moves below the taller blurb`,
			count.AbsolutePosition.Y >= blurb.AbsolutePosition.Y + height - 0.5,
			{ count = count.AbsolutePosition.Y, blurb = blurb.AbsolutePosition.Y + height }
		)
		last = height
	end
end)

add("word-board-holds-glyphs-at-every-text-size", {}, function(t)
	local phone = Vector2.new(390, 844)
	for _, theme in t.themes do
		local stage, built = t.openExample("05_word_game", { size = phone, theme = theme.package })
		t.settle(4)
		for _, letter in { "R", "U", "L", "E", "R", "S" } do
			built.press(letter)
		end
		built.press("Return")
		for _, letter in { "E", "R", "R" } do
			built.press(letter)
		end
		t.settle(10)
		local board = t.maybe(t.find(stage, "board"), "Frame")
		t.check(`{theme.name} the board mounts`, board ~= nil)
		if not board then
			t.cleanup()
			continue
		end
		local base = {}
		for _, offset in OFFSETS do
			grow(stage, offset, base)
			t.settle(10)
			local where = `{theme.name} +{offset}`
			local bad: { { unknown } }, seen = {}, 0
			for _, tile in board:GetChildren() do
				if not (tile:IsA("GuiObject") and string.match(tile.Name, "^tile%d+_%d+$")) then
					continue
				end
				local cell = t.rect(tile)
				local ch, mark = t.maybe(t.find(tile, "ch"), "TextLabel"), t.maybe(t.find(tile, "mark"), "TextLabel")
				local drawn: { TextLabel } = {}
				for _, node in { ch, mark } do
					if node and node.ContentText ~= "" then
						seen += 1
						table.insert(drawn, node)
						local box = t.rect(node)
						local inside = box.x >= cell.x - 0.5
							and box.y >= cell.y - 0.5
							and box.r <= cell.r + 0.5
							and box.b <= cell.b + 0.5
						if not inside or not node.TextFits or not t.fits(node) then
							table.insert(bad, {
								tile.Name,
								node.Name,
								node.ContentText,
								node.TextBounds,
								{ box.x - cell.x, box.y - cell.y, box.w, box.h },
								cell.h,
							})
						end
					end
				end
				if #drawn == 2 and overlap(t.rect(drawn[1]), t.rect(drawn[2])) then
					table.insert(bad, { tile.Name, "letter and mark overlap", t.rect(drawn[1]), t.rect(drawn[2]) })
				end
			end
			t.check(`{where} the board draws letters and marks`, seen >= 12, seen)
			t.check(`{where} every letter and mark has a box inside its tile that holds it`, #bad == 0, bad)
			t.inside(`{where} the board fits the phone width`, board, stage, 0.5)
		end
		t.cleanup()
	end
end)

add("settings-sync-compact-phone-every-text-size", {}, function(t)
	for _, size in { Vector2.new(360, 633), Vector2.new(667, 317) } do
		local stage = t.openExample("03_settings_sync", { size = size })
		local base = {}
		for _, offset in OFFSETS do
			grow(stage, offset, base)
			t.settle(10)
			local where = `{size.X}x{size.Y} +{offset}`
			local found = t.offenders(stage, stage)
			t.check(where .. " no text is clipped", #found.clipped == 0, found.clipped)
			t.check(where .. " nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
			local page = t.maybe(t.find(stage, "SettingsSync"), "ScrollingFrame")
			local history = t.maybe(t.find(stage, "History"), "TextLabel")
			local volume = t.find(stage, "Volume")
			local value = volume and visibleNamed(t, volume, "Value")
			t.check(
				where .. " the volume value has a box",
				value ~= nil and value.AbsoluteSize.X > 0 and value.AbsoluteSize.Y > 0,
				value and value.AbsoluteSize
			)
			if page and history then
				local bottom = history.AbsolutePosition.Y
					+ history.AbsoluteSize.Y
					- page.AbsolutePosition.Y
					+ page.CanvasPosition.Y
				t.check(
					where .. " the page canvas reaches the last line",
					page.AbsoluteCanvasSize.Y >= bottom - 0.5,
					{ canvas = page.AbsoluteCanvasSize.Y, bottom = bottom }
				)
			else
				t.check(where .. " the page and history mount", false)
			end
			for _, name in { "Music", "Volume", "Invalid", "Deliver", "Reset" } do
				local node = t.maybe(t.find(stage, name), "GuiObject")
				t.check(
					where .. ` {name} has a box`,
					node ~= nil and node.AbsoluteSize.X >= 20 and node.AbsoluteSize.Y >= 20,
					node and node.AbsoluteSize
				)
			end
		end
		t.cleanup()
	end
end)

add("confirm-dialog-card-centred", {}, function(t)
	for _, size in { Vector2.new(390, 844), Vector2.new(1280, 720), Vector2.new(1920, 1080) } do
		local where = `{size.X}x{size.Y}`
		local stage, built = t.openExample("04_confirm_dialog", { size = size })
		built.openDialog()
		t.settle(40)
		local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
		local card = visibleNamed(t, assert(gui), "AlertPanel") or visibleNamed(t, assert(gui), "Card")
		local confirm, cancel = visibleNamed(t, assert(gui), "Confirm"), visibleNamed(t, assert(gui), "Cancel")
		t.check(
			where .. " the dialog shows its card and both actions",
			card ~= nil and confirm ~= nil and cancel ~= nil
		)
		if card and confirm and cancel then
			t.stable(card)
			local c, s = t.rect(card), t.rect(stage)
			t.note(where .. " card", { c.x, c.y, c.w, c.h })
			t.near(where .. " card centred horizontally", c.x + c.w / 2, s.x + s.w / 2, 2)
			t.near(where .. " card centred vertically", c.y + c.h / 2, s.y + s.h / 2, 2)
			t.check(where .. " card is smaller than the screen", c.w < s.w and c.h < s.h, { c.w, c.h })
			t.inside(where .. " confirm inside the card", confirm, card, 0.5)
			t.inside(where .. " cancel inside the card", cancel, card, 0.5)
			t.check(where .. " the actions do not overlap", not overlap(t.rect(confirm), t.rect(cancel)))
			t.check(where .. " both actions have a box", confirm.AbsoluteSize.X > 0 and cancel.AbsoluteSize.X > 0)
			t.note(where .. " actions", { confirm = t.rect(confirm), cancel = t.rect(cancel) })
		end
		t.cleanup()
	end
end)

add("card-rail-height-includes-scrollbar-band", {}, function(t)
	for _, size in { Vector2.new(320, 640), Vector2.new(1232, 1067) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("card_rail", { size = size })
		t.settle(10)
		local rail = t.maybe(t.find(stage, "Rail"), "ScrollingFrame")
		t.check(where .. " the rail mounts", rail ~= nil and rail:IsA("ScrollingFrame"))
		if rail then
			local card = visibleNamed(t, rail, "Card_c1")
			local inner = card and card:FindFirstChild("Card")
			t.check(where .. " the first card mounts", card ~= nil and inner ~= nil)
			if card and inner then
				local window = rail.AbsolutePosition.Y + rail.AbsoluteWindowSize.Y
				local r = t.rect(rail)
				t.note(where .. " rail", {
					size = rail.AbsoluteSize,
					window = rail.AbsoluteWindowSize,
					bar = rail.ScrollBarThickness,
					card = card.AbsoluteSize,
				})
				t.check(
					where .. " the rail shows a scrollbar band",
					r.h - rail.AbsoluteWindowSize.Y >= rail.ScrollBarThickness - 0.5 and rail.ScrollBarThickness > 0,
					{ r.h, rail.AbsoluteWindowSize.Y, rail.ScrollBarThickness }
				)
				t.check(
					where .. " the card ends above the scrollbar band",
					card.AbsolutePosition.Y + card.AbsoluteSize.Y <= window + 0.5,
					{ card = card.AbsolutePosition.Y + card.AbsoluteSize.Y, window = window }
				)
				t.near(
					where .. " the rail is exactly the card plus the band",
					r.h,
					card.AbsoluteSize.Y + (r.h - rail.AbsoluteWindowSize.Y),
					0.5
				)
				for _, name in { "Name", "Badge" } do
					local label = t.maybe(inner:FindFirstChild(name), "TextLabel")
					t.check(
						where .. ` card {name} fits`,
						label ~= nil and t.fits(label),
						label and { label.TextBounds, label.AbsoluteSize }
					)
					if label then
						t.inside(
							where .. ` card {name} inside the rail window`,
							label,
							{ x = r.x, y = r.y, r = r.r, b = window },
							0.5
						)
					end
				end
			end
		end
		t.cleanup()
	end
end)

add("card-rail-pseudo-localized-chrome", {}, function(t)
	local copy: { [string]: string } = {}
	local source: unknown = t.scenario("card_rail").copy
	assert(type(source) == "table")
	for key, value in source do
		copy[tostring(key)] = pseudo(tostring(value))
	end
	for _, size in { Vector2.new(320, 640), Vector2.new(640, 320) } do
		local where = `{size.X}x{size.Y}`
		local stage = t.openScenario("card_rail", {
			size = size,
			patch = function(ctx)
				ctx.copy = copy
			end,
		})
		t.settle(10)
		for _, name in { "Title", "Hint", "Selected" } do
			local label = t.maybe(t.find(stage, name), "TextLabel")
			t.check(
				where .. ` {name} shows the pseudo-localized copy`,
				label ~= nil and string.find(label.ContentText, "~", 1, true) ~= nil,
				label and label.ContentText
			)
			if label then
				t.check(
					where .. ` {name} fits`,
					t.fits(label) and label.TextFits,
					{ label.TextBounds, label.AbsoluteSize }
				)
				t.inside(
					where .. ` {name} inside the screen width`,
					label,
					{ x = 0, y = -1e6, r = size.X, b = 1e6 },
					0.5
				)
			end
		end
		local found = t.offenders(stage, stage)
		t.check(where .. " no text is clipped", #found.clipped == 0, found.clipped)
		t.check(where .. " nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
		t.cleanup()
	end
end)

add("with-animation-pseudo-localized", {}, function(t)
	for _, size in { Vector2.new(320, 640), Vector2.new(640, 320) } do
		local where = `{size.X}x{size.Y}`
		local stage, built = t.openScenario("with_animation", { size = size })
		built.steps.run()
		t.settle(90)
		local changed = 0
		for _, node in stage:GetDescendants() do
			if
				(node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox"))
				and node.Text ~= ""
				and not string.find(node.Text, "Animations:", 1, true)
			then
				node.Text = pseudo(node.Text)
				changed += 1
			end
		end
		t.settle(12)
		t.check(where .. " the copy was expanded", changed >= 8, changed)
		local detail = visibleNamed(t, stage, "DetailPanel")
		t.check(where .. " the detail panel is open", detail ~= nil)
		local found = t.offenders(stage, stage)
		t.check(where .. " no text is clipped", #found.clipped == 0, found.clipped)
		t.check(where .. " nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
		t.cleanup()
	end
end)

return { OFFSETS = OFFSETS, cases = cases, grow = grow, outpostContext = outpostContext }
