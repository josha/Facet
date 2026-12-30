--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local gamepadWatch = Kit.gamepadWatch
local device = Kit.device
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)
type NavigationStackSpec = typeof(require("@repo/tools/typecheck/aliases").NavigationStackSpec)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Destination = typeof(require("@repo/tools/typecheck/aliases").Destination)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type PathCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ NavigationEntry }>>({}))
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

export type Use = <T>(ReadOnlyValue<T>) -> T
type Built = { read screen: () -> Instance } | (() -> Instance)

local function touch(t: LiveTest)
	t.device({
		device = "iphone_14",
		input = Enum.PreferredInput.Touch,
		orientation = Enum.ScreenOrientation.Portrait,
		restore = "xbox",
	})
	for _ = 1, 180 do
		if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			break
		end
		t.settle(1)
	end
	t.settle(10)
end

local function onPhone(run: (LiveTest) -> ()): (LiveTest) -> ()
	return function(t: LiveTest)
		touch(t)
		run(t)
	end
end

local function stackProbe(t: LiveTest)
	local value = {}
	value.stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		value.path = Compose.cell({})
		local props: NavigationStackSpec = {
			path = value.path,
			backLabel = "Back",
			root = {
				title = "Plan",
				content = function(): Instance
					return UI.Button "Next" {
						label = "Next",
						onActivate = function()
							local path: PathCell = value.path
							local nextPath = table.clone(path:peek())
							table.insert(nextPath, { id = "detail", value = "coast" })
							value.path:set(nextPath)
						end,
					}
				end,
			},
			destinations = {
				detail = {
					title = "Detail",
					content = function(): Instance
						return UI.Button "Inner" { label = "Inner" }
					end,
				} :: Destination,
			},
		}
		return UI.NavigationStack "Journey"(props)
	end, { size = Vector2.new(900, 600), frames = 20 })
	value.gui = value.stage:FindFirstAncestorWhichIsA("LayerCollector")
	return value
end

local function backButton(t: LiveTest, gui: Instance)
	local back = visibleNamed(t, gui, "Back")
	if back and not back:IsA("GuiButton") then
		back = back:FindFirstChildWhichIsA("GuiButton", true)
	end
	return back
end

add("stack-keyboard-activate-and-back", {}, function(t)
	local io = device(t)
	local value = stackProbe(t)
	local nextButton = visibleNamed(t, assert(value.gui), "Next")
	t.check("the root shows Next", nextButton ~= nil)
	if not nextButton then
		return
	end
	GuiService.SelectedObject = nextButton
	t.settle(3)
	io.key(Enum.KeyCode.Return)
	t.settle(40)
	t.check("Return on Next pushes the destination", #value.path:peek() == 1, #value.path:peek())
	local back = backButton(t, assert(value.gui))
	t.check("the destination shows the Back chrome", back ~= nil)
	if back then
		GuiService.SelectedObject = back
		t.settle(3)
		io.key(Enum.KeyCode.Return)
		t.settle(40)
		t.check("Return on Back pops the stack", #value.path:peek() == 0, #value.path:peek())
	end
	io.key(Enum.KeyCode.Return)
	t.settle(40)
	GuiService.SelectedObject = visibleNamed(t, assert(value.gui), "Next")
	t.settle(3)
	io.key(Enum.KeyCode.Return)
	t.settle(40)
	t.check("Return pushes again", #value.path:peek() == 1, #value.path:peek())
	local inner = visibleNamed(t, assert(value.gui), "Inner")
	t.check("the destination's content mounts", inner ~= nil)
	GuiService.SelectedObject = nil
end)

add("pad-stack-activate-and-back", {}, function(t)
	local io = device(t)
	local value = stackProbe(t)
	local nextButton = visibleNamed(t, assert(value.gui), "Next")
	if not nextButton then
		t.check("the root shows Next", false)
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = nextButton
	t.settle(3)
	io.pad("ButtonA")
	t.settle(40)
	t.check("gamepad A on Next pushes the destination", #value.path:peek() == 1, #value.path:peek())
	t.note("selection after push", selectedName())
	t.check(
		"the selection moves into the destination",
		GuiService.SelectedObject ~= nil and GuiService.SelectedObject ~= nextButton,
		selectedName()
	)
	io.pad("ButtonB")
	t.settle(40)
	t.check("gamepad B pops the stack", #value.path:peek() == 0, #value.path:peek())
	t.check("the selection returns to Next", selectedName() == "Next", selectedName())
	io.pad("ButtonB")
	t.settle(10)
	t.check("gamepad B at the root pops nothing", #value.path:peek() == 0, #value.path:peek())
	t.note("gamepad events", stop())
	GuiService.SelectedObject = nil
end)

local function pagesProbe(t: LiveTest)
	local played: { string } = {}
	local pageNodes: { [string]: Frame } = {}
	local value = { played = played, pageNodes = pageNodes }
	value.stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		value.selection = Compose.cell("one")
		local pages: { Tab } = {}
		for _, id in { "one", "two", "three" } do
			local page = Host.Frame "Course" {
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				UI.Button "Play" {
					label = "Play " .. id,
					onActivate = function()
						table.insert(value.played, id)
					end,
				},
			}
			value.pageNodes[id] = page
			table.insert(pages, {
				id = id,
				label = id,
				content = page,
			})
		end
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(20, 200),
			Size = UDim2.fromOffset(340, 420),
			BackgroundTransparency = 1,
			UI.PageView "Courses" { pages = pages, selection = value.selection },
			UI.Button "Below" { label = "Below", Position = UDim2.fromOffset(0, 440) },
		}
	end, { frames = 20 })
	value.pages = t.find(value.stage, "Pages")
	return value
end

local function playOf(value: { read pageNodes: { [string]: Frame } }, id: string): GuiObject?
	local page = value.pageNodes[id]
	local play = page and page:FindFirstChild("Play", true)
	return if play and play:IsA("GuiObject") then play else nil
end

add("page-view-keyboard-pages-and-activates", {}, function(t)
	local io = device(t)
	local value = pagesProbe(t)
	local one = playOf(value, "one")
	t.check("page one shows Play", one ~= nil)
	if not one then
		return
	end
	GuiService.SelectedObject = one
	t.settle(3)
	io.key(Enum.KeyCode.Right)
	t.settle(40)
	t.check("Right pages to two", value.selection:peek() == "two", value.selection:peek())
	t.check("the selection moves into page two", GuiService.SelectedObject == playOf(value, "two"), selectedName())
	io.key(Enum.KeyCode.Return)
	t.check("Return reaches the showing page", value.played[#value.played] == "two", value.played)
	for _, id in { "one", "two", "three" } do
		value.selection:set(id)
		t.settle(40)
		GuiService.SelectedObject = playOf(value, id)
		t.settle(3)
		io.key(Enum.KeyCode.Down)
		local selected = GuiService.SelectedObject
		t.note(`{id} Down lands`, selected and selected:GetFullName())
		t.check(
			`{id}: one Down leaves the pages`,
			selected ~= nil and not selected:IsDescendantOf(assert(value.pages)),
			selected and selected:GetFullName()
		)
	end
	GuiService.SelectedObject = nil
end)

add("pad-page-view-pages-and-activates", {}, function(t)
	local io = device(t)
	local value = pagesProbe(t)
	io.warm()
	GuiService.SelectedObject = playOf(value, "one")
	t.settle(3)
	io.pad("DPadRight")
	t.settle(40)
	t.check("DPadRight pages to two", value.selection:peek() == "two", value.selection:peek())
	io.pad("ButtonA")
	t.check("gamepad A reaches the showing page", value.played[#value.played] == "two", value.played)
	io.pad("DPadRight")
	t.settle(40)
	t.check("a second DPadRight pages to three", value.selection:peek() == "three", value.selection:peek())
	io.pad("DPadRight")
	t.settle(40)
	t.check("DPadRight at the last page stays on three", value.selection:peek() == "three", value.selection:peek())
	io.pad("DPadDown")
	local selected = GuiService.SelectedObject
	t.check(
		"one DPadDown leaves the pages",
		selected ~= nil and not selected:IsDescendantOf(assert(value.pages)),
		selected and selected:GetFullName()
	)
	GuiService.SelectedObject = nil
end)

add(
	"touch-page-view-swipes-one-page",
	{},
	onPhone(function(t: LiveTest)
		local io = device(t)
		local value = pagesProbe(t)
		if not (value.pages and value.pages:IsA("ScrollingFrame")) then
			t.check("the pages mount", false)
			return
		end
		local function swipe(fraction: number, hold: number?)
			local r = t.rect(value.pages)
			local y = r.y + r.h * 0.7
			local from = r.x + r.w * 0.5 + r.w * fraction / 2
			local to = r.x + r.w * 0.5 - r.w * fraction / 2
			local before = value.selection:peek()
			io.down(Vector2.new(from, y))
			local started = os.clock()
			local progress = 0
			repeat
				progress = math.min((os.clock() - started) / 0.8, 1)
				io.move(Vector2.new(from + (to - from) * progress, y))
			until progress == 1
			if math.abs(fraction) > 0.1 then
				t.check("a held swipe keeps the model page until release", value.selection:peek() == before)
			end
			if hold then
				t.settle(hold)
				t.check("holding the contact still does not snap the page", value.selection:peek() == before)
			end
			io.up(Vector2.new(to, y))
			t.settle(90)
		end
		swipe(0.6)
		t.check("one swipe left advances one page", value.selection:peek() == "two", value.selection:peek())
		t.near("the layout shows page two", value.pageNodes.two.AbsolutePosition.X, value.pages.AbsolutePosition.X, 0.5)
		swipe(0.6, 30)
		t.check(
			"a swipe held still before release advances one page",
			value.selection:peek() == "three",
			value.selection:peek()
		)
		swipe(-0.6)
		t.check("a swipe right goes back one page", value.selection:peek() == "two", value.selection:peek())
		swipe(0.03)
		t.check(
			"incidental movement stays on the current page",
			value.selection:peek() == "two",
			value.selection:peek()
		)
		value.selection:set("three")
		value.selection:set("two")
		t.settle(90)
		t.check(
			"an owner reversal is not swallowed",
			value.selection:peek() == "two"
				and math.abs(value.pageNodes.two.AbsolutePosition.X - value.pages.AbsolutePosition.X) <= 0.5,
			{ selection = value.selection:peek(), page = value.pageNodes.two.AbsolutePosition }
		)
	end)
)

return { backButton = backButton, cases = cases, onPhone = onPhone, pagesProbe = pagesProbe, touch = touch }
