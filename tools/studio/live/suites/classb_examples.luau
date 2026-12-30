--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local loadOutpost: (Instance) -> typeof(require("@repo/examples/gallery/examples/outpost_terminal")) = require
local overlap = Kit.overlap
local Text = require(game:GetService("ReplicatedStorage").FacetLive.parts.classb_examples_text)
type TextNode = typeof(require("@repo/tools/typecheck/live").TextNode)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local outpostContext = Text.outpostContext
local OFFSETS = Text.OFFSETS
local grow = Text.grow
type OutpostBuild = typeof(require("@repo/examples/gallery/examples/outpost_terminal").build(outpostContext))
local cases: { Case } = Kit.joined({ Text.cases })

local add = Kit.add(cases)

type KeyInput = {
	SendKey: (KeyInput, boolean, Enum.KeyCode, boolean) -> (),
	SendTextInput: (KeyInput, string) -> (),
}

local function isText(node: Instance): boolean
	return node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")
end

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
