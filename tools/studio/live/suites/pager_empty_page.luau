--!strict
type LiveModule = typeof(require("@repo/tools/studio/live"))
type Controls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Compose = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type Live = {
	mount: (
		(Controls, Host, Compose) -> Instance,
		{ frames: number, motionLevel: string, size: Vector2 }?
	) -> GuiObject,
	check: (string, boolean, unknown?) -> (),
	note: (string, unknown) -> (),
	settle: (number?) -> (),
	find: (Instance, string) -> Instance?,
	cleanup: () -> (),
}

local GuiService = game:GetService("GuiService")
local LogService = game:GetService("LogService")
local storage = game:GetService("ReplicatedStorage")

local function named(node: Instance?): string
	return if node then node.Name else "nil"
end

local function press(keys: { string }): unknown
	return (require :: (Instance) -> LiveModule)(storage:WaitForChild("FacetLive")).press(keys)
end

local function build(UI: Controls, page: StringCell, height: number | "fill"): Instance
	local function copy(name: string): () -> Instance
		return function(): Instance
			return UI.ScrollView(name) {
				height = height,
				UI.Text { text = string.rep("A line of a page that has no button.\n", 30), wrap = true },
			}
		end
	end
	return UI.VStack "Root" {
		gap = "m",
		padding = "l",
		UI.Button "Before" { label = "Before" },
		UI.PageView "Guide" {
			selection = page,
			Size = UDim2.new(1, 0, 0, 260),
			pages = {
				{ id = "one", label = "One", content = copy("TextOne") },
				{ id = "two", label = "Two", content = copy("TextTwo") },
			},
		},
		UI.Button "After" { label = "After" },
	}
end

local function inPager(pager: Instance): boolean
	local selected = GuiService.SelectedObject
	return selected ~= nil and (selected == pager or selected:IsDescendantOf(pager))
end

local function selectPager(t: Live, frames: number)
	local page: StringCell
	local stage = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		page = C.cell("one")
		return build(UI, page, 200)
	end, { frames = frames, motionLevel = "none", size = Vector2.new(640, 560) })
	local before = t.find(stage, "Before")
	local pager = t.find(stage, "Guide")
	t.check("the stage has the button and the pager", before ~= nil and pager ~= nil)
	if not (before and pager and before:IsA("GuiObject") and pager:IsA("GuiObject")) then
		return
	end
	local changes = 0
	local trail: { string } = {}
	local problems: { string } = {}
	local selection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		changes += 1
		if #trail < 24 then
			table.insert(trail, named(GuiService.SelectedObject))
		end
	end)
	local messages = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageError and #problems < 6 then
			table.insert(problems, string.sub(message, 1, 200))
		end
	end)
	GuiService.SelectedObject = before
	if frames > 0 then
		t.settle(6)
	end
	changes = 0
	table.clear(trail)
	local started = os.clock()
	local scroller = t.find(stage, "Pages")
	local ok, failure = pcall(function()
		if scroller and scroller:IsA("GuiObject") then
			GuiService.SelectedObject = scroller
		end
	end)
	t.check("the pager has its scroller", scroller ~= nil)
	local assigned = os.clock() - started
	t.settle(60)
	local entered = named(GuiService.SelectedObject)
	t.note("selecting the pager", {
		assignmentError = if ok then nil else tostring(failure),
		assignmentSeconds = assigned,
		secondsWithSixtyFrames = os.clock() - started,
		selectionChanges = changes,
		trail = trail,
		selected = entered,
		problems = problems,
	})
	t.check("selecting the pager raises no error", ok, failure)
	t.check("the selection settles in a few changes", changes <= 8, { changes = changes, trail = trail })
	t.check("the engine logs no error", #problems == 0, problems)
	t.check("the selection rests inside the pager", inPager(pager), entered)
	changes = 0
	press({ "Right" })
	t.settle(20)
	if page:peek() ~= "two" then
		press({ "Return" })
		t.settle(20)
	end
	t.note("after the turn", { selected = named(GuiService.SelectedObject), page = page:peek() })
	t.check("the keys turn the page from where the selection rests", page:peek() == "two", page:peek())
	t.check("the selection stays inside the pager after the turn", inPager(pager), named(GuiService.SelectedObject))
	t.check("the turn settles in a few changes", changes <= 8, changes)
	GuiService.SelectedObject = before
	t.settle(10)
	t.check("the selection can leave the pager", GuiService.SelectedObject == before, named(GuiService.SelectedObject))
	selection:Disconnect()
	messages:Disconnect()
	GuiService.SelectedObject = nil
end

local function padWalk(t: Live)
	local page: StringCell
	local stage = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		page = C.cell("one")
		return build(UI, page, "fill")
	end, { frames = 20, motionLevel = "none", size = Vector2.new(640, 560) })
	local before = t.find(stage, "Before")
	local pager = t.find(stage, "Guide")
	if not (before and pager and before:IsA("GuiObject")) then
		t.check("the stage has the button and the pager", false)
		return
	end
	local changes = 0
	local selection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		changes += 1
	end)
	GuiService.SelectedObject = before
	t.settle(6)
	changes = 0
	local walk = press({ "DPadDown" })
	t.settle(40)
	local entered = named(GuiService.SelectedObject)
	t.note("the D-pad moves down from the button", { walk = walk, selected = entered, selectionChanges = changes })
	t.check("the selection settles in a few changes", changes <= 8, changes)
	t.check("the D-pad enters the pager", inPager(pager), entered)
	press({ "DPadRight" })
	t.settle(40)
	t.check("the D-pad turns the page", page:peek() == "two", page:peek())
	t.check("the selection stays inside the pager after the turn", inPager(pager), named(GuiService.SelectedObject))
	press({ "StickUp" })
	t.settle(20)
	local left = named(GuiService.SelectedObject)
	t.note("the stick moves up from the page", { selected = left })
	t.check("the stick leaves the pager", left == "Before", left)
	selection:Disconnect()
	GuiService.SelectedObject = nil
end

local function padLeavesTallPage(t: Live)
	for _, height in { 40, "fill" :: "fill", 400 } :: { number | "fill" } do
		local stage = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
			return build(UI, C.cell("one"), height)
		end, { frames = 20, motionLevel = "none", size = Vector2.new(640, 560) })
		local before, pages, text = t.find(stage, "Before"), t.find(stage, "Pages"), t.find(stage, "TextOne")
		if
			not (
				before
				and before:IsA("GuiObject")
				and pages
				and pages:IsA("GuiObject")
				and text
				and text:IsA("ScrollingFrame")
			)
		then
			t.check("the stage has the button, the pager and its page", false)
			return
		end
		local room, page = pages.AbsoluteSize.Y, text.AbsoluteSize.Y
		local sizes =
			{ pager = room, page = page, window = text.AbsoluteWindowSize.Y, canvas = text.AbsoluteCanvasSize.Y }
		t.note(`page of {height}`, sizes)
		t.check(
			`a page of {height} has the right height`,
			if height == 40 then page < room - 1 else math.abs(page - room) <= 1,
			sizes
		)
		t.check(`the text of a page of {height} scrolls`, sizes.canvas > sizes.window + 100, sizes)
		GuiService.SelectedObject = text
		text.CanvasPosition = Vector2.new(0, 80)
		t.settle(10)
		local trail: { { selected: string, scrolled: number } } = {}
		for _ = 1, 12 do
			press({ "StickUp" })
			t.settle(20)
			table.insert(trail, { selected = named(GuiService.SelectedObject), scrolled = text.CanvasPosition.Y })
			if GuiService.SelectedObject ~= text then
				break
			end
		end
		t.note(`the stick moves up from a page of {height}`, trail)
		t.check(
			`the stick leaves a page of {height} for the control above it`,
			GuiService.SelectedObject == before,
			trail
		)
		GuiService.SelectedObject = nil
		t.cleanup()
	end
end

local function tabWalk(t: Live)
	local page: StringCell
	local stage = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		page = C.cell("one")
		return build(UI, page, 200)
	end, { frames = 20, motionLevel = "none", size = Vector2.new(640, 560) })
	local before = t.find(stage, "Before")
	local pager = t.find(stage, "Guide")
	if not (before and pager and before:IsA("GuiObject")) then
		t.check("the stage has the button and the pager", false)
		return
	end
	local changes = 0
	local selection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		changes += 1
	end)
	GuiService.SelectedObject = before
	t.settle(6)
	changes = 0
	local visited: { string } = {}
	local entered, left = false, false
	for _ = 1, 8 do
		press({ "Tab" })
		t.settle(6)
		local selected = GuiService.SelectedObject
		table.insert(visited, named(selected))
		entered = entered or inPager(pager)
		left = left or (entered and selected ~= nil and selected.Name == "After")
		if left then
			break
		end
	end
	t.note("Tab from the button", { visited = visited, selectionChanges = changes })
	t.check("the walk settles in a few changes", changes <= 40, { changes = changes, visited = visited })
	t.check("Tab enters the pager", entered, visited)
	t.check("Tab leaves the pager for the next control", left, visited)
	selection:Disconnect()
	GuiService.SelectedObject = nil
end

return {
	{
		id = "tab-walks-through-text-only-pages",
		contracts = { "UI.PageView", "UI.ScrollView" },
		run = tabWalk,
	},
	{
		id = "selecting-a-pager-with-text-only-pages-settles",
		contracts = { "UI.PageView", "UI.ScrollView" },
		run = function(t: Live)
			selectPager(t, 20)
		end,
	},
	{
		id = "selecting-a-pager-before-its-first-layout-settles",
		contracts = { "UI.PageView", "UI.ScrollView" },
		run = function(t: Live)
			selectPager(t, 0)
		end,
	},
	{
		id = "pad-walks-through-text-only-pages",
		contracts = { "UI.PageView", "UI.ScrollView" },
		input = "gamepad",
		keepGallery = false,
		run = padWalk,
	},
	{
		id = "pad-leaves-a-page-taller-than-its-pager",
		contracts = { "UI.PageView", "UI.ScrollView" },
		input = "gamepad",
		keepGallery = false,
		run = padLeavesTallPage,
	},
}
