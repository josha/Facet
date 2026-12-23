--!strict
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveContext = typeof(require("@repo/tools/typecheck/live").Context)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type TextNode = typeof(require("@repo/tools/typecheck/live").TextNode)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Built = (() -> unknown) | { screen: () -> unknown }
type OutpostContext = typeof(require("@repo/examples/types").Context)
local outpostContext: OutpostContext
type OutpostBuild = typeof(require("@repo/examples/gallery/examples/outpost_terminal").build(outpostContext))
local storage = game:GetService("ReplicatedStorage")
local loadOutpost: (Instance) -> typeof(require("@repo/examples/gallery/examples/outpost_terminal")) = require
local loadConsumer: (Instance) -> typeof(require("@repo/examples/consumer/src/screen")) = require
type KeyInput = {
	SendKey: (KeyInput, boolean, Enum.KeyCode, boolean) -> (),
	SendTextInput: (KeyInput, string) -> (),
}

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local OFFSETS = { 0, 4, 10, 14 }

local function isText(node: Instance): boolean
	return node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")
end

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

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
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

local function overlap(a: LiveRect, b: LiveRect): boolean
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return w > 0.5 and h > 0.5
end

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

add("outpost-terminal-holds-canvas-every-text-size", {}, function(t)
	for _, offset in OFFSETS do
		local built: OutpostBuild
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
			local ctx = t.context(UI, Host, Compose, env)
			built = loadOutpost(assert(ctx.find)("example", "outpost_terminal")).build(ctx)
			return built.screen()
		end, { size = Vector2.new(640, 480), frames = 20 })
		built.steps.engage(built.steps.snapshot().outpost)
		built.steps.setValue("door", 3)
		built.steps.setValue("beacon", 2)
		built.steps.setValue("workshop", 4)
		t.settle(6)
		grow(stage, offset, {})
		t.settle(10)
		local where = `+{offset}`
		local terminal = t.get(stage, "OutpostTerminal", "ScrollingFrame")
		t.note(where .. " message", built.steps.snapshot().message)
		local found = t.offenders(stage, stage)
		t.check(where .. " no text is clipped", #found.clipped == 0, found.clipped)
		t.check(where .. " nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
		t.check(where .. " nothing leaves the 640x480 canvas", #found.vertical == 0, found.vertical)
		local texts: { TextNode } = {}
		for _, node in terminal:GetDescendants() do
			if
				(node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox"))
				and node.ContentText ~= ""
				and t.visible(node)
			then
				table.insert(texts, node)
			end
		end
		local collisions = {}
		for i = 1, #texts do
			for j = i + 1, #texts do
				local a, b = texts[i], texts[j]
				if not a:IsDescendantOf(b) and not b:IsDescendantOf(a) and overlap(t.rect(a), t.rect(b)) then
					table.insert(collisions, { a.Name, a.ContentText, b.Name, b.ContentText })
				end
			end
		end
		t.check(where .. " no two lines of text paint over each other", #collisions == 0, collisions)
		local misfit = {}
		for _, node in texts do
			if not node.TextFits then
				table.insert(misfit, { node.Name, node.ContentText, node.TextBounds, node.AbsoluteSize })
			end
		end
		t.check(where .. " every line fits its box", #misfit == 0, misfit)
		t.cleanup()
	end
end)

local function tableHead(t: LiveTest, stage: Frame): Instance?
	local tracks = t.find(stage, "Tracks")
	return tracks and t.find(tracks, "Header")
end

add("playlist-header-titles-and-pinned-column", {}, function(t)
	local stage, built = t.openExample("02_playlist_table", { size = Vector2.new(900, 640) })
	t.settle(10)
	local header = t.maybe(tableHead(t, stage), "ScrollingFrame")
	t.check("the header mounts", header ~= nil)
	if not header then
		return
	end
	local first = nil
	for _, id in { "name", "artist", "rating" } do
		local cell = header:FindFirstChild(id)
		local sort = cell and cell:FindFirstChild("Sort")
		local title = nil
		if sort then
			for _, node in sort:GetDescendants() do
				if isText(node) and t.as(node, "TextLabel").ContentText ~= "" then
					title = node
				end
			end
			if title == nil and (sort:IsA("TextLabel") or sort:IsA("TextButton") or sort:IsA("TextBox")) then
				title = sort
			end
		end
		t.check(
			`{id} title has real area`,
			title ~= nil
				and t.as(title, "TextButton").AbsoluteSize.X > 0
				and t.as(title, "TextButton").AbsoluteSize.Y > 0
				and t.visible(title),
			title and t.as(title, "TextButton").AbsoluteSize
		)
		if title then
			t.check(
				`{id} title text fits`,
				t.fits(t.as(title, "TextButton")),
				{ t.as(title, "TextButton").TextBounds, t.as(title, "TextButton").AbsoluteSize }
			)
		end
	end
	local body = t.get(assert(t.find(stage, "Tracks")), "Body", "ScrollingFrame")
	local band = t.rect(header)
	for _, node in body:GetDescendants() do
		if node.Name == "Row" and node:IsA("GuiObject") and t.visible(node) then
			first = node
			break
		end
	end
	t.check(
		"the first row sits below the header band",
		first ~= nil and first.AbsolutePosition.Y >= band.b - 0.5,
		first and { row = first.AbsolutePosition.Y, band = band.b }
	)
	local before = {}
	for _, id in { "name", "artist", "rating" } do
		before[id] = t.rect(t.as(header:FindFirstChild(id), "Frame"))
	end
	t.note(
		"widths before",
		{ name = before.name.w, artist = before.artist.w, rating = before.rating.w, header = band.w }
	)
	built.columnWidths:set({ name = 200 })
	t.settle(10)
	local name, rating =
		t.rect(t.as(header:FindFirstChild("name"), "Frame")), t.rect(t.as(header:FindFirstChild("rating"), "Frame"))
	local artist = t.rect(t.as(header:FindFirstChild("artist"), "Frame"))
	t.note("widths after pinning name", { name = name.w, artist = artist.w, rating = rating.w })
	t.near("the pinned column is 200 wide", name.w, 200, 0.5)
	t.check(
		"the last column still reaches the band's edge",
		rating.r >= band.r - 1,
		{ rating = rating.r, band = band.r }
	)
end)

add("playlist-filter-clears-with-native-keyboard", {}, function(t)
	local stage = t.openExample("02_playlist_table", { size = Vector2.new(900, 640) })
	local filter = assert(stage:FindFirstChild("Filter", true))
	local field = if filter:IsA("TextBox") then filter else filter:FindFirstChildWhichIsA("TextBox", true)
	assert(field)
	local tracks: Instance = assert(stage:FindFirstChild("Tracks", true))
	assert(tracks)
	local body = assert(tracks:FindFirstChild("Body", true))
	local empty = assert(stage:FindFirstChild("EmptyResult", true)) :: GuiObject
	local function rowCount(): number
		local items = assert(body:FindFirstChild("Items"))
		local count = 0
		for _, node in items:GetChildren() do
			if node:IsA("GuiObject") and node.Visible then
				count += 1
			end
		end
		return count
	end
	local full = rowCount()
	t.check("the full playlist has rows", full > 0, full)
	local input = (game:GetService("UserInputService") :: unknown) :: { CreateVirtualInput: (unknown) -> KeyInput }
	local virtual = input:CreateVirtualInput()
	field:CaptureFocus()
	t.settle(2)
	t.check("the filter accepts native text focus", field:IsFocused())
	virtual:SendTextInput("zzz")
	t.settle(2)
	virtual:SendKey(true, Enum.KeyCode.Return, false)
	t.settle(2)
	virtual:SendKey(false, Enum.KeyCode.Return, false)
	t.settle(2)
	t.check("Return finishes native editing", not field:IsFocused())
	t.settle(20)
	t.check("an unmatched filter shows the empty state", empty.Visible and rowCount() == 0)
	local clear = assert(filter:FindFirstChild("Clear", true)) :: GuiButton
	local gui = game:GetService("GuiService")
	gui.SelectedObject = clear
	t.settle(2)
	t.check("Clear accepts native selection", gui.SelectedObject == clear)
	local activated = 0
	local connection = clear.Activated:Connect(function()
		activated += 1
	end)
	virtual:SendKey(true, Enum.KeyCode.Return, false)
	t.settle(2)
	virtual:SendKey(false, Enum.KeyCode.Return, false)
	t.settle(20)
	connection:Disconnect()
	t.note("native Activated arrivals", activated)
	t.check("Return clears the filter value", field.Text == "", field.Text)
	t.check("Clear removes the empty state", not empty.Visible)
	t.check("Clear restores the full playlist", rowCount() == full, { before = full, after = rowCount() })
end)

add("playlist-320x640-edit-mode-cells", {}, function(t)
	local stage = t.openExample("02_playlist_table", {
		size = Vector2.new(320, 640),
		patch = function(ctx)
			local base = ctx.UI
			local proxy: unknown = setmetatable({
				Table = function(spec, name)
					local copy = table.clone(spec)
					copy.editing = ctx.Compose.cell(true)
					return base.Table(copy, name)
				end,
			}, { __index = base })
			ctx.UI = proxy :: FacetControls
		end,
	})
	t.settle(20)
	local tracks = t.find(stage, "Tracks")
	local header = tableHead(t, stage)
	local body = tracks and t.find(tracks, "Body")
	t.check("the table mounts", header ~= nil and body ~= nil)
	if not (header and body) then
		return
	end
	local shown: { [string]: boolean } = {}
	for _, id in { "name", "artist", "rating" } do
		local cell = header:FindFirstChild(id)
		shown[id] = cell ~= nil and t.visible(cell)
	end
	t.note("visible header columns", shown)
	local row: GuiObject? = nil
	for _, node in body:GetDescendants() do
		if node.Name == "Row" and node:IsA("GuiObject") and t.visible(node) then
			row = node
			break
		end
	end
	t.check("a row mounts", row ~= nil)
	if not row then
		return
	end
	local measures = {}
	for _, id in { "name", "artist", "rating" } do
		local cell = t.maybe(row:FindFirstChild(id, true), "Frame")
		local visible = cell ~= nil and t.visible(cell)
		t.check(
			`{id} shows in the row exactly when it shows in the header`,
			visible == shown[id],
			{ row = visible, header = shown[id] }
		)
		if cell and visible then
			local head = t.rect(t.as(header:FindFirstChild(id), "Frame"))
			local box = t.rect(cell)
			t.near(`{id} cell starts under its header`, box.x, head.x, 0.5)
			t.near(`{id} cell is as wide as its header`, box.w, head.w, 0.5)
			local value = cell:FindFirstChild("Value", true)
			if value and value:IsA("TextLabel") then
				local seen = t.clipped(value)
				local width = if seen then seen.w else 0
				measures[id] = { cell = box.w, text = width, fits = value.TextFits }
				t.check(`{id} keeps at least 66 px of visible text`, width >= 66, measures[id])
			end
		end
	end
	t.note("320x640 edit mode first row", measures)
	t.check(
		"Name keeps its minimum and readable full text",
		measures.name ~= nil and measures.name.cell >= 90 and measures.name.fits,
		measures.name
	)
	t.check(
		"secondary Artist and Rating fold while Name remains visible",
		shown.name and not shown.rating and not shown.artist,
		shown
	)
	local collapsed = not shown.artist or not shown.rating
	local more: GuiObject? = nil
	local moreHost = row.Parent
	local moreFound = moreHost and moreHost:FindFirstChild("Details")
	if moreFound and moreFound:IsA("GuiObject") then
		more = moreFound
	end
	t.check(
		"collapsed columns are offered through the row's More control",
		not collapsed or (more ~= nil and t.visible(more) and more.AbsoluteSize.X >= 44),
		more and more.AbsoluteSize
	)
	if more then
		t.inside("the More control stays inside the screen", more, stage, 0.5)
	end
	local found = t.offenders(stage, stage)
	t.check("nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
end)

add("word-keyboard-large-text-fits", {}, function(t)
	for _, theme in t.themes do
		local stage = t.openExample("05_word_game", { size = Vector2.new(390, 844), theme = theme.package })
		grow(stage, 14, {})
		t.settle(20)
		local total = 0
		for index = 1, 3 do
			local row = t.maybe(t.find(stage, "kbrow" .. index), "Frame")
			t.check(`{theme.name} keyboard row {index} exists`, row ~= nil)
			if row then
				local bad = t.offenders(row, t.rect(row))
				t.check(`{theme.name} large keyboard row {index} holds its text and keys`, #bad == 0, bad)
				for _, key in row:GetChildren() do
					if key:IsA("GuiButton") then
						total += 1
						t.inside(`{theme.name} key {key.Name} stays in its row`, key, row, 0.5)
					end
				end
			end
		end
		t.check(`{theme.name} all 28 keyboard keys were checked`, total == 28, total)
		t.cleanup()
	end
end)

return cases
