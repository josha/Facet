--!strict
type TextRole = typeof(require("@repo/tools/typecheck/aliases").TextRole)
type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type StringRadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type StringRadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type IdRowsCell = typeof(require("@repo/src/vendor/compose/src/core").cell({ { id = "" } }))
type IdReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").IdReadOnlyValue)
type Rect = { x: number, y: number, w: number, h: number, r: number, b: number }
type Built = (() -> unknown) | { screen: () -> unknown }
type PlaylistBuild = {
	screen: () -> unknown,
	baseRows: { peek: (unknown) -> { { id: string } } },
	ratingFor: (string) -> { peek: (unknown) -> number },
}
local function traceback(message: string): string
	return debug.traceback(message, 2)
end
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")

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

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function overlap(a: LiveRect, b: LiveRect): boolean
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return w > 0.5 and h > 0.5
end

local function painted(entries: { { unknown } })
	local out: { { unknown } } = {}
	for _, entry in entries do
		if entry[1] ~= "OutlineFade" then
			table.insert(out, entry)
		end
	end
	return out
end

local SWEEP = {
	Vector2.new(390, 844),
	Vector2.new(768, 1024),
	Vector2.new(1280, 720),
	Vector2.new(1920, 1080),
}

add("callout-page-lateral-sweep", {}, function(t)
	for _, size in SWEEP do
		local where = `{size.X}x{size.Y}`
		local stage, built = t.openScenario("callout", { size = size })
		built.steps.show()
		t.settle(20)
		local panel = visibleNamed(t, stage, "CalloutPanel")
		t.check(where .. " the tip callout shows", panel ~= nil)
		local found = t.offenders(stage, stage)
		local lateral = painted(found.lateral)
		t.check(where .. " nothing crosses a lateral edge with the tip shown", #lateral == 0, lateral)
		t.check(where .. " no text is clipped with the tip shown", #found.clipped == 0, found.clipped)
		built.steps.use()
		t.settle(10)
		built.steps.showSecond()
		t.settle(20)
		found = t.offenders(stage, stage)
		lateral = painted(found.lateral)
		t.check(where .. " nothing crosses a lateral edge with the second tip", #lateral == 0, lateral)
		t.cleanup()
	end
end)

add("consumer-parts-have-rects", {}, function(t)
	local module = storage:FindFirstChild("FacetConsumerScreen")
	t.check("the consumer screen module is present", module ~= nil)
	if not module then
		return
	end
	local screen = (require :: (Instance) -> typeof(require("@repo/examples/consumer/src/screen")))(module)
	local stage = t.mount(function(UI: FacetControls)
		return screen.build(t.Facet, UI)
	end, { size = Vector2.new(1280, 720), frames = 1 })
	for _, name in { "Title", "Blurb", "Count", "Sound", "Bump", "Close" } do
		local node = t.maybe(t.find(stage, name), "GuiObject")
		t.check(
			`{name} has an on-screen rectangle at the first frame`,
			node ~= nil and node.AbsoluteSize.X > 0 and node.AbsoluteSize.Y > 0,
			node and node.AbsoluteSize
		)
		if node then
			t.inside(`{name} inside the screen`, node, stage, 1)
		end
	end
end)

local function radialItems(count: number, long: boolean): { RadialItem }
	local list: { RadialItem } = {}
	for index = 1, count do
		list[index] = {
			id = "item" .. index,
			label = if long then `Summon the travelling merchant {index}` else `Item {index}`,
			onSelect = function() end,
		}
	end
	return list
end

add("radial-list-fallback-fits", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.RadialMenu "Quick" {
			isPresented = Compose.cell(true),
			clearance = 100,
			items = radialItems(3, true),
		}
	end, { size = Vector2.new(320, 300), frames = 30 })
	local panel = visibleNamed(t, stage, "RadialPanel")
	t.check("the menu presents", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel)
	t.check(
		"small space presents the list",
		panel:GetAttribute("Presentation") == "list",
		panel:GetAttribute("Presentation")
	)
	local rows = 0
	for _, node in panel:GetDescendants() do
		if node:IsA("TextButton") and t.visible(node) and string.find(node.ContentText, "merchant", 1, true) then
			rows += 1
			t.check(`row {node.Name} label fits`, t.fits(node), { bounds = node.TextBounds, size = node.AbsoluteSize })
			t.check(`row {node.Name} at least 44 px`, node.AbsoluteSize.Y >= 43.5, node.AbsoluteSize)
		end
	end
	t.check("three rows show", rows == 3, rows)
	t.inside("the list inside the screen", panel, stage, 1)
end)

interactive("radial-list-scrolls-selection-into-view", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.RadialMenu "Quick" {
			isPresented = Compose.cell(true),
			items = radialItems(12, false),
		}
	end, { size = Vector2.new(420, 200), frames = 30 })
	local panel: ScrollingFrame? = t.maybe(visibleNamed(t, stage, "RadialPanel"), "ScrollingFrame")
	value.panel = panel
	t.check(
		"a 420x200 space presents the list",
		value.panel ~= nil and value.panel:GetAttribute("Presentation") == "list"
	)
	value.visited = {}
	value.connection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local selected = GuiService.SelectedObject
		if selected and panel then
			local s, w = t.rect(selected), panel.AbsolutePosition
			local window = panel.AbsoluteWindowSize
			table.insert(value.visited, {
				name = selected.Name,
				inside = s.y >= w.Y - 0.5 and s.b <= w.Y + window.Y + 0.5,
			})
		end
	end)
	t.note("selection at open", selectedName())
	return value
end, {
	afterDown = function(t, value)
		value.connection:Disconnect()
		local names, outside = {}, {}
		for _, entry in value.visited do
			table.insert(names, entry.name)
			if not entry.inside then
				table.insert(outside, entry.name)
			end
		end
		t.note("Down visits", names)
		t.check("Down walks the rows", #names >= 10, names)
		t.check("each selected row lies inside the list window", #outside == 0, outside)
		t.check("the list scrolled", value.panel.CanvasPosition.Y > 0, value.panel.CanvasPosition)
		GuiService.SelectedObject = nil
	end,
})

local QUICK = {
	Vector2.new(359, 718),
	Vector2.new(844, 390),
	Vector2.new(320, 568),
	Vector2.new(600, 320),
}

add("quick-actions-ring-fits-phones", {}, function(t)
	for _, size in QUICK do
		local where = `{size.X}x{size.Y}`
		local stage, built = t.openScenario("radial_menu", { size = size })
		for _, step in { "corner", "character" } do
			if step == "corner" then
				built.steps.corner()
			else
				built.steps.character()
			end
			t.settle(6)
			built.steps.open()
			t.settle(30)
			local panel = visibleNamed(t, stage, "RadialPanel")
			t.check(`{where} {step} menu presents`, panel ~= nil)
			if panel then
				t.stable(panel)
				t.note(`{where} {step} presentation`, panel:GetAttribute("Presentation"))
				local found = t.offenders(panel, stage)
				t.check(`{where} {step} menu items inside the screen`, #found.lateral + #found.vertical == 0, found)
				t.check(`{where} {step} no clipped labels`, #found.clipped == 0, found.clipped)
			end
			built.steps.close()
			t.settle(20)
		end
		built.steps.orbit()
		built.steps.move()
		t.settle(6)
		built.steps.open()
		t.settle(30)
		local panel = visibleNamed(t, stage, "RadialPanel")
		local kinds = {}
		for _ = 1, 20 do
			t.settle(15)
			if panel then
				kinds[tostring(panel:GetAttribute("Presentation"))] = true
			end
		end
		t.note(`{where} wandering presentations`, kinds)
		if size.Y >= 390 then
			t.check(`{where} a wandering explorer keeps the ring`, kinds.radial == true and kinds.list == nil, kinds)
		end
		t.cleanup()
	end
end)

add("character-commands-ring-or-list", {}, function(t)
	for
		_,
		entry: {
		size: typeof(Vector2.new(1280, 720))
			| typeof(Vector2.new(960, 540))
			| typeof(Vector2.new(800, 600))
			| typeof(Vector2.new(677, 338)),
		kind: "radial" | "list",
	}
	in
		{
			{ size = Vector2.new(1280, 720), kind = "radial" :: "radial" },
			{ size = Vector2.new(960, 540), kind = "radial" :: "radial" },
			{ size = Vector2.new(800, 600), kind = "radial" :: "radial" },
			{ size = Vector2.new(677, 338), kind = "radial" :: "radial" },
			{ size = Vector2.new(677, 280), kind = "list" :: "list" },
		} :: {
			{
				size: typeof(Vector2.new(1280, 720))
					| typeof(Vector2.new(960, 540))
					| typeof(Vector2.new(800, 600))
					| typeof(Vector2.new(677, 338)),
				kind: "radial" | "list",
			}
		}
	do
		local where = `{entry.size.X}x{entry.size.Y}`
		local stage, built = t.openScenario("radial_menu", { size = entry.size })
		built.steps.character()
		t.settle(6)
		built.steps.open()
		t.settle(30)
		local panel = visibleNamed(t, stage, "RadialPanel")
		t.check(where .. " character commands present", panel ~= nil)
		if panel then
			t.stable(panel)
			t.check(
				`{where} presents the {entry.kind}`,
				panel:GetAttribute("Presentation") == entry.kind,
				panel:GetAttribute("Presentation")
			)
			local found = t.offenders(panel, stage)
			t.check(where .. " every item inside the screen", #found.lateral + #found.vertical == 0, found)
		end
		t.cleanup()
	end
end)

interactive("category-strip-dpad-keeps-page", {}, function(t)
	local value = {}
	local stage, context = t.gallery({ size = Vector2.new(1280, 800), demo = "all-controls" })
	value.stage, value.context = stage, context
	t.settle(20)
	value.basics = visibleNamed(t, stage, "basics")
	value.inputs = visibleNamed(t, stage, "inputs")
	t.check("Basics and Inputs buttons found", value.basics ~= nil and value.inputs ~= nil)
	GuiService.SelectedObject = value.basics
	return value
end, {
	afterBasicsRight = function(t, value)
		t.check("DPadRight from Basics selects Writing", selectedName() == "writing", selectedName())
		GuiService.SelectedObject = value.inputs
	end,
	afterInputsRight = function(t, value)
		t.check("DPadRight from Inputs selects Actions", selectedName() == "actions", selectedName())
		t.check(
			"the strip buttons were not rebuilt",
			value.basics.Parent ~= nil and visibleNamed(t, value.stage, "inputs") == value.inputs
		)
		GuiService.SelectedObject = nil
	end,
})

add("gallery-previews-keep-page-and-pad-routes", {}, function(t)
	local live = (require :: (Instance) -> LiveModule)(assert(script.Parent).Parent)
	local Compose: ComposeModule = t.Facet.Compose
	local size = Compose.cell(Vector2.new(1280, 800))
	local stage, context = t.gallery({ size = size, demo = "all-controls" })
	t.settle(20)
	local basics, inputs = visibleNamed(t, stage, "basics"), visibleNamed(t, stage, "inputs")
	if not (basics and inputs) then
		t.check("Basics and Inputs buttons found", false)
		return
	end
	for _, preview in
		{
			{ name = "phone", size = Vector2.new(390, 844) },
			{ name = "tablet", size = Vector2.new(820, 1180) },
			{ name = "desktop", size = Vector2.new(1280, 800) },
			{ name = "tv", size = Vector2.new(1920, 1080) },
		}
	do
		for _, distance in { "automatic", "near", "ten-foot" } do
			local where = `{preview.name} {distance}`
			size:set(preview.size)
			context.viewingDistance:set(distance)
			t.settle(20)
			t.check(`{where} the page tab is the same instance`, visibleNamed(t, stage, "basics") == basics)
			t.check(`{where} the category tab is the same instance`, visibleNamed(t, stage, "inputs") == inputs)
			GuiService.SelectedObject = basics
			t.settle(2)
			local one = game:GetService("HttpService"):JSONDecode(live.press({ "DPadRight" }))
			t.check(`{where} real DPadRight from Basics selects Writing`, selectedName() == "writing", one.selections)
			GuiService.SelectedObject = inputs
			t.settle(2)
			local two = game:GetService("HttpService"):JSONDecode(live.press({ "DPadRight" }))
			t.check(`{where} real DPadRight from Inputs selects Actions`, selectedName() == "actions", two.selections)
			GuiService.SelectedObject = nil
		end
	end
	context.viewingDistance:set("automatic")
end)

add("card-rail-distant-and-shelves", {}, function(t)
	local reentrant = 0
	local first: string? = nil
	local connection = game:GetService("LogService").MessageOut:Connect(function(message: string)
		if string.find(message, "Maximum event re-entrancy depth exceeded", 1, true) then
			reentrant += 1
			first = first or message
		end
	end)
	local ok, problem = xpcall(function(): boolean
		local live = (require :: (Instance) -> LiveModule)(assert(script.Parent).Parent)
		local http = game:GetService("HttpService")
		local results = {}
		for _, run in
			{
				{ name = "phone near", size = Vector2.new(390, 844), distance = "near" },
				{ name = "desktop near", size = Vector2.new(1920, 1080), distance = "near" },
				{ name = "desktop distant", size = Vector2.new(1920, 1080), distance = "ten-foot" },
			}
		do
			local stage, context = t.gallery({ size = run.size, demo = "collections" })
			context.viewingDistance:set(run.distance)
			context.inputPreview:set(if run.name == "phone near" then "Touch" else "Gamepad")
			t.settle(20)
			for _, tab in { "grids", "cards" } do
				local button = visibleNamed(t, stage, tab)
				if button then
					GuiService.SelectedObject = button
					t.settle(2)
					live.press({ "ButtonA" })
					t.settle(20)
				end
			end
			local rail = t.maybe(visibleNamed(t, stage, "Rail"), "ScrollingFrame")
			local weekend = visibleNamed(t, stage, "WeekendRail")
			t.check(`{run.name} the Rail and WeekendRail shelves show`, rail ~= nil and weekend ~= nil)
			if rail and weekend then
				t.stable(rail)
				local window = t.rect(rail)
				local count, width = 0, 0
				for _, node in rail:GetDescendants() do
					if node:IsA("GuiObject") and string.match(node.Name, "^Card_c%d+$") and t.visible(node) then
						local r = t.rect(node)
						if r.x >= window.x - 0.5 and r.r <= window.r + 0.5 then
							count += 1
							width = r.w
						end
					end
				end
				local first = t.maybe(rail:FindFirstChild("Card_c1", true), "GuiObject")
				local title = first and first:FindFirstChild("Name", true)
				results[run.name] = {
					perView = count,
					width = width,
					window = rail.AbsoluteWindowSize.X,
					textSize = title and title:GetStyled("TextSize"),
				}
				t.check(`{run.name} the card name is measured`, title ~= nil and title:IsA("TextLabel"))
				t.check(
					`{run.name} the viewing distance reaches the controls`,
					context.environmentFacts.isTenFoot:peek() == (run.distance == "ten-foot")
				)
				t.note(`{run.name} cards per view and card width`, results[run.name])
				if first then
					GuiService.SelectedObject = first
					t.settle(2)
					local moved = http:JSONDecode(live.press({ "DPadDown" }))
					local now = GuiService.SelectedObject
					t.check(
						`{run.name} real DPadDown moves from the first shelf to the Weekend shelf`,
						now ~= nil and now:IsDescendantOf(weekend),
						moved.selections
					)
				else
					t.check(`{run.name} the first card is mounted`, false)
				end
			end
			GuiService.SelectedObject = nil
			t.cleanup()
		end
		local phone, near, far = results["phone near"], results["desktop near"], results["desktop distant"]
		if phone and near and far then
			t.check("a phone shows one card per view", phone.perView == 1, phone)
			t.check(
				"the distant preview draws larger card text",
				far.textSize ~= nil and near.textSize ~= nil and far.textSize > near.textSize,
				{ near = near, far = far }
			)
			for _, run in { near, far } do
				local expectedCount = math.max(1, math.floor((run.window + 8) / 208))
				t.check("the desktop shelf keeps the configured minimum card width", run.width >= 200, run)
				t.check("the desktop shelf fits whole cards to its native window", run.perView == expectedCount, run)
				t.near(
					"whole card widths share the window with the configured gaps",
					run.width,
					math.floor((run.window - 8 * (expectedCount - 1)) / expectedCount),
					1
				)
			end
		end
		return true
	end, traceback)
	connection:Disconnect()
	assert(ok, tostring(problem))
	t.check("card shelves produce no native layout re-entrancy", reentrant == 0, { count = reentrant, first = first })
end)

local PICKER_STYLES = { "automatic", "segmented", "inline", "radioGroup", "navigationLink", "menu" }
local PICKER_SIZES = {
	Vector2.new(390, 844),
	Vector2.new(844, 390),
	Vector2.new(1080, 810),
	Vector2.new(1280, 720),
	Vector2.new(1920, 1080),
}

add("radial-retiring-branch-refuses-selection", {}, function(t)
	local live = (require :: (Instance) -> LiveModule)(assert(script.Parent).Parent)
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local leaves: { StringRadialItem } = {
			{ id = "Leaf", label = "Leaf", completion = "stay" },
			{ id = "Twig", label = "Twig", completion = "stay" },
		}
		local branch: StringRadialAction = { id = "Branch", label = "Branch", children = leaves }
		local other: StringRadialAction = { id = "Other", label = "Other", completion = "stay" }
		local items: { RadialItem } = { branch, other }
		return UI.RadialMenu "RadialMenu" {
			isPresented = Compose.cell(true),
			items = items,
		}
	end, { size = Vector2.new(900, 700), motionLevel = "normal", frames = 30 })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local retiring = visibleNamed(t, assert(gui), "Sector-Branch")
	local button = retiring and retiring:FindFirstChild("Branch", true)
	if not (retiring and button) then
		t.check("the Branch sector and its button were found", false)
		return
	end
	GuiService.SelectedObject = t.as(button, "TextButton")
	t.settle(2)
	t.check("the Branch button holds the selection", GuiService.SelectedObject == button, selectedName())
	local pressed = live.press({ "ButtonA" }, 2)
	t.note("activation", pressed)
	t.check("ButtonA keeps the retiring sector mounted while it fades", retiring.Parent ~= nil)
	t.check(
		"the retiring sector stops taking input",
		retiring.Parent and not t.as(retiring.Parent, "Frame").Interactable
	)
	GuiService.SelectedObject = t.as(button, "TextButton")
	t.note("a script can still set the selection on the retiring button", selectedName())
	local away = game:GetService("HttpService"):JSONDecode(live.press({ "DPadRight" }, 2))
	t.check(
		"one real D-pad press moves the selection off the retiring button",
		GuiService.SelectedObject ~= button,
		away.selections
	)
	local walked = live.press({ "DPadRight", "DPadDown", "DPadLeft", "DPadRight", "DPadDown" }, 2)
	t.note("walk", walked)
	local shared = game:GetService("HttpService"):JSONDecode(walked)
	local landed = false
	for _, entry in shared.selections do
		if string.find(entry, ">Branch$") then
			landed = true
		end
	end
	t.check("real D-pad presses never land on the retiring button", not landed, shared.selections)
	t.settle(40)
	t.check("the retiring sector is released after its fade", retiring.Parent == nil)
	GuiService.SelectedObject = nil
end)

add("playlist-pad-reorder-and-tray-walk", {}, function(t)
	local live = (require :: (Instance) -> LiveModule)(assert(script.Parent).Parent)
	local built: PlaylistBuild
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		local ctx = t.context(UI, Host, Compose, env)
		local folder = game:GetService("ReplicatedStorage"):WaitForChild("FacetExamples")
		built = (require :: (Instance) -> typeof(require("@repo/examples/gallery/examples/02_playlist_table")))(
			folder:WaitForChild("02_playlist_table")
		).build(ctx)
		return built.screen()
	end, { size = Vector2.new(1100, 700), frames = 30 })
	local function ids(): string
		local out = {}
		for _, track in built.baseRows:peek() do
			table.insert(out, track.id)
		end
		return table.concat(out, ",")
	end
	local body = t.maybe(t.find(stage, "Body"), "GuiBase2d")
	local edit = t.maybe(visibleNamed(t, stage, "Edit"), "TextLabel")
	if edit then
		GuiService.SelectedObject = edit
		t.settle(2)
		t.note("edit", live.press({ "ButtonA" }))
		t.settle(10)
	end
	local neon = body and body:FindFirstChild("neon", true)
	local handle = neon and neon:FindFirstChild("Move", true)
	if not handle then
		t.check("the neon row Move handle was found", false)
		return
	end
	GuiService.SelectedObject = t.as(handle, "GuiObject")
	t.settle(2)
	local grabbed = live.press({ "ButtonA" })
	t.note("grab", grabbed)
	t.check("ButtonA on the Move handle grabs the row", selectedName() == "Drop", selectedName())
	local moved = live.press({ "DPadDown", "DPadDown", "ButtonA" })
	t.note("move and drop", moved)
	t.check("DPadDown twice then ButtonA drops neon two rows lower", ids() == "drift,turbo,neon,pit,photo,apex", ids())
	GuiService.SelectedObject = edit
	t.settle(2)
	t.note("leave edit", live.press({ "ButtonA" }))
	t.settle(10)
	t.check(
		"Done returns the table to browse mode",
		edit ~= nil and edit.ContentText == "Edit",
		edit and edit.ContentText
	)
	GuiService.SelectedObject = nil
	t.settle(6)
	local first = built.baseRows:peek()[1].id
	local row = t.maybe(assert(assert(body):FindFirstChild(first, true)), "GuiBase2d")
	local hit = row and row:FindFirstChild("RowHit", true)
	if not (row and hit) then
		t.check("the first row and its hit were found", false)
		return
	end
	local rating = built.ratingFor(first)
	local before = rating:peek()
	GuiService.SelectedObject = t.as(hit, "GuiObject")
	t.settle(2)
	local walk = live.press({
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
		"DPadRight",
	})
	t.note("walk", walk)
	t.note("rating before and after", { before, rating:peek() })
	t.check("the pad walk pushes the rating to its maximum", rating:peek() == 5, rating:peek())
	GuiService.SelectedObject = t.as(hit, "GuiObject")
	t.settle(2)
	t.note("reveal actions", live.press({ "ButtonX" }))
	t.settle(20)
	local layer = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local panel = layer and visibleNamed(t, layer, "MenuPanel")
	local remove = panel and panel:FindFirstChild("trailing:remove", true)
	t.check("ButtonX opens the row actions menu with Remove", remove ~= nil and t.visible(remove))
	t.note("walk actions", live.press({ "DPadDown" }))
	t.check("DPadDown reaches Remove after Top", GuiService.SelectedObject == remove, selectedName())
	t.note("remove", live.press({ "ButtonA" }))
	t.settle(20)
	t.check("ButtonA on Remove deletes the selected track", ids() == "turbo,neon,pit,photo,apex", ids())
	t.note(
		"input policy",
		"Gamepad uses ButtonX and the actions menu; pointer swipe is disabled while Gamepad is preferred"
	)
	GuiService.SelectedObject = nil
end)

local SHORT_OPTIONS: { StringPickerOption } = {
	{ value = "a", label = "Open" },
	{ value = "b", label = "Club" },
}

add("picker-style-sweep", {}, function(t)
	local options = {
		{ value = "a", label = "Arcade handling" },
		{ value = "b", label = "Simulation handling" },
		{ value = "c", label = "Drift assist" },
		{ value = "d", label = "Rally gravel" },
	}
	for _, theme in t.themes do
		for _, size in PICKER_SIZES do
			for _, style in PICKER_STYLES do
				local where = `{theme.name} {size.X}x{size.Y} {style}`
				local opened: BooleanCell
				local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
					opened = Compose.cell(false)
					return Host.Frame "Column" {
						Size = UDim2.new(1, 0, 0, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
						BackgroundTransparency = 1,
						Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 8) },
						UI.Picker "Handling" {
							label = "Handling",
							style = style :: (
								"automatic" | "segmented" | "inline" | "radioGroup" | "navigationLink" | "menu"
							),
							selected = Compose.cell("b"),
							options = if style == "segmented" then SHORT_OPTIONS else options,
							isPresented = opened,
							query = if style == "navigationLink" then Compose.cell("") else nil,
							LayoutOrder = 1,
						},
						UI.Text "Below" { text = "Neighbour", LayoutOrder = 2 },
					}
				end, { theme = theme.package, size = size, frames = 12 })
				local picker, below = t.as(t.find(stage, "Handling"), "GuiBase2d"), t.get(stage, "Below", "GuiBase2d")
				t.stable(picker)
				t.check(where .. " closed picker clear of its neighbour", not overlap(t.rect(picker), t.rect(below)), {
					picker = t.rect(picker),
					below = t.rect(below),
				})
				local found = t.offenders(picker, stage)
				t.check(where .. " closed picker inside the screen", #found.lateral == 0, found.lateral)
				t.check(where .. " closed picker text not clipped", #found.clipped == 0, found.clipped)
				if style == "menu" then
					opened:set(true)
					t.settle(20)
					local panel = visibleNamed(t, stage, "MenuPanel") or visibleNamed(t, stage, "SheetPanel")
					t.check(where .. " open panel shows", panel ~= nil)
					if panel then
						t.stable(panel)
						t.inside(where .. " open panel inside the screen", panel, stage, 1)
						local rows: { Rect } = {}
						for _, node in panel:GetDescendants() do
							if node:IsA("TextButton") and t.visible(node) and node.ContentText ~= "" then
								rows[#rows + 1] = t.rect(node)
							end
						end
						local crossed = 0
						for i = 1, #rows do
							for j = i + 1, #rows do
								if overlap(rows[i], rows[j]) then
									crossed += 1
								end
							end
						end
						t.check(where .. " open rows do not overlap", crossed == 0, crossed)
					end
				end
				t.cleanup()
			end
		end
	end
end)

interactive("grabber-activation-cycles-detents", {}, function(t)
	local value = {}
	t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.detent = Compose.cell("medium")
		value.shown = Compose.cell(true)
		return UI.Sheet {
			isPresented = value.shown,
			detent = value.detent,
			detents = { "medium", "large", { id = "short", height = 260 } } :: { SheetDetent },
			title = "Loadout",
			content = function(): Instance
				return UI.Text { text = "Pick a loadout" }
			end,
		}
	end, { frames = 20 })
	local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	value.grabber = visibleNamed(t, gui, "Grabber")
	t.check("the grabber shows", value.grabber ~= nil)
	GuiService.SelectedObject = value.grabber
	t.check("the grabber accepts selection", selectedName() == "Grabber", selectedName())
	return value
end, {
	afterFirst = function(t, value)
		t.check("the first press moves to large", value.detent:peek() == "large", value.detent:peek())
	end,
	afterLower = function(t, value)
		t.check("Left selects the next shorter detent", value.detent:peek() == "medium", value.detent:peek())
	end,
	afterShortest = function(t, value)
		t.check("Left reaches the authored short detent", value.detent:peek() == "short", value.detent:peek())
	end,
	afterGrow = function(t, value)
		t.check("A grows the short detent to medium", value.detent:peek() == "medium", value.detent:peek())
	end,
	afterLargest = function(t, value)
		t.check("A grows medium to large", value.detent:peek() == "large", value.detent:peek())
		t.check(
			"the largest detent names the Close action",
			value.grabber:GetAttribute("AccessibleLabel") == "Close sheet"
		)
	end,
	afterClose = function(t, value)
		t.check("A at the largest detent dismisses the sheet", value.shown:peek() == false)
		GuiService.SelectedObject = nil
	end,
})

add("nested-tabs-fit-a-short-screen", {}, function(t)
	local stage, context = t.gallery({ size = Vector2.new(640, 320), demo = "all-controls" })
	t.settle(10)
	local navigation = visibleNamed(t, stage, "navigation")
	if navigation then
		navigation:SetAttribute("FacetLiveProbe", true)
	end
	t.check("the Navigation category exists", navigation ~= nil)
	local report = context.dispatch("report")
	t.note("report", report and report.current)
	local found = t.offenders(stage, stage)
	t.check("no tab label is clipped at 640x320", #found.clipped == 0, found.clipped)
	t.check("nothing crosses a lateral edge at 640x320", #found.lateral == 0, found.lateral)
	local body = t.find(stage, "Page") or t.find(stage, "Content")
	t.note("page body", body and t.as(body, "Frame").AbsoluteSize)
	t.note("preferred text size", t.environment.preferredTextSize)
end)

add("virtual-list-clamps-across-tabs", {}, function(t)
	local rows: IdRowsCell
	local selection: StringCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		rows = Compose.cell((function()
			local list: { { id: string } } = {}
			for index = 1, 100 do
				list[index] = { id = tostring(index) }
			end
			return list
		end)())
		selection = Compose.cell("a")
		return UI.TabView "Tabs" {
			selection = selection,
			Size = UDim2.fromOffset(400, 360),
			tabs = {
				{
					id = "a",
					label = "List",
					content = function()
						return UI.VirtualList "List" {
							from = rows,
							key = "id",
							itemSize = 100,
							Size = UDim2.fromOffset(300, 300),
							render = function(current: IdReadOnlyValue)
								return UI.Text { text = "Row " .. current:peek().id, Size = UDim2.fromScale(1, 1) }
							end,
						}
					end,
				} :: Tab,
				{
					id = "b",
					label = "Other",
					content = function()
						return Host.Frame { Size = UDim2.fromOffset(10, 10) }
					end,
				} :: Tab,
			},
		}
	end, { size = Vector2.new(600, 500), frames = 20 })
	local list = t.maybe(visibleNamed(t, stage, "List"), "ScrollingFrame")
	if not list then
		t.check("the list mounts", false)
		return
	end
	list.CanvasPosition = Vector2.new(0, 2050)
	t.settle(6)
	t.near("the list scrolled to 2050", list.CanvasPosition.Y, 2050, 1)
	selection:set("b")
	t.settle(6)
	local eight = {}
	for index = 1, 8 do
		eight[index] = { id = tostring(index) }
	end
	rows:set(eight)
	t.settle(6)
	selection:set("a")
	t.settle(12)
	list = visibleNamed(t, stage, "List")
	local maximum = t.as(list, "ScrollingFrame").AbsoluteCanvasSize.Y
		- t.as(list, "ScrollingFrame").AbsoluteWindowSize.Y
	t.near("shorter data clamps to the new maximum", t.as(list, "ScrollingFrame").CanvasPosition.Y, maximum, 1)
	selection:set("b")
	t.settle(6)
	rows:set({})
	t.settle(6)
	selection:set("a")
	t.settle(12)
	list = t.maybe(visibleNamed(t, stage, "List"), "ScrollingFrame")
	t.near("empty data returns to the top", list and list.CanvasPosition.Y or -1, 0, 0.5)
end)

add("type-roles-compile-to-native-fonts", {}, function(t)
	local roles = t.Facet.themes.TYPE_ROLES
	for _, theme in t.themes do
		local labels: { [string]: GuiObject } = {}
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			local children: { Instance } = { Host.UIListLayout { SortOrder = Enum.SortOrder.LayoutOrder } }
			for index, role in roles do
				local label =
					UI.Text { Name = role, text = "Sample " .. role, textRole = role :: TextRole, LayoutOrder = index }
				labels[role] = label
				table.insert(children, label)
			end
			return Host.Frame {
				Size = UDim2.fromOffset(600, 600),
				BackgroundTransparency = 1,
				table.unpack(children),
			}
		end, { theme = theme.package, size = Vector2.new(600, 600), frames = 10 })
		local typography = theme.package.metrics.typography
		for _, role in roles do
			local label = labels[role]
			local spec = typography[role]
			if label and spec and label:IsA("TextLabel") then
				t.check(
					`{theme.name} {role} carries its role tag`,
					label:HasTag("facet-type-" .. role),
					label:GetTags()
				)
				t.near(`{theme.name} {role} TextSize`, label:GetStyled("TextSize"), spec.size, 0.01)
				local face = label:GetStyled("FontFace")
				t.check(`{theme.name} {role} FontFace weight`, face.Weight.Name ~= "", tostring(face))
				t.check(
					`{theme.name} {role} TextBounds follow the size`,
					label.TextBounds.Y >= spec.size * 0.9,
					label.TextBounds
				)
			end
		end
		t.cleanup()
	end
end)

return cases
