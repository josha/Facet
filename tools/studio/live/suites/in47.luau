--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local gamepadWatch = Kit.gamepadWatch
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
local Dialogs = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_dialogs)
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_fields)
local Radial = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_radial)
local Monitors = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_monitors)
local Shortcuts = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_shortcuts)
type IdNameTableSpec = typeof(require("@repo/tools/typecheck/aliases").IdNameTableSpec)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type TableColumn = typeof(require("@repo/tools/typecheck/aliases").IdNameTableColumn)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Score = Dialogs.Score

local noSelection = Dialogs.noSelection
local touch = Dialogs.touch
type SelectionCell = typeof(require("@repo/src/vendor/compose/src/core").cell(noSelection))
local cases: { Case } = Kit.joined({ Dialogs.cases, Fields.cases, Radial.cases, Monitors.cases, Shortcuts.cases })

local add = Kit.add(cases)

local function interactive<V>(
	id: string,
	contracts: { string },
	setup: (LiveTest) -> V,
	steps: { read [string]: (LiveTest, V) -> () },
	keepGallery: boolean?
)
	table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps, keepGallery = keepGallery })
end

local function hoverProbe(t: LiveTest, value: { activated: number })
	return t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(40, 240),
			Size = UDim2.fromOffset(300, 200),
			BackgroundTransparency = 1,
			UI.VStack "Column" {
				UI.Button "Go" {
					label = "Go",
					help = "Starts the race",
					onActivate = function()
						value.activated += 1
					end,
				},
				UI.Text "Caption" { text = "A caption" },
			},
		}
	end, { frames = 12 })
end

local function guiStates(node: GuiObject): { string }
	local seen: { string } = {}
	node:GetPropertyChangedSignal("GuiState"):Connect(function()
		table.insert(seen, node.GuiState.Name)
	end)
	return seen
end

local function fill(node: GuiObject): string
	return `{node:GetStyled("BackgroundColor3")}|{node:GetStyled("BackgroundTransparency")}`
end

local function paint(node: GuiObject): string
	return `{node:GetStyled("TextColor3")}|{node:GetStyled("BackgroundColor3")}|{node:GetStyled(
		"BackgroundTransparency"
	)}|{node:GetStyled("TextTransparency")}`
end

add("hover-follows-the-pointer", {}, function(t: LiveTest)
	local io = device(t)
	local value = { activated = 0 }
	local stage = hoverProbe(t, value)
	local go, caption = t.maybe(t.find(stage, "Go"), "GuiObject"), t.maybe(t.find(stage, "Caption"), "GuiObject")
	t.check("the button and caption mount", go ~= nil and caption ~= nil)
	if not (go and caption) then
		return
	end
	io.move(Vector2.new(5, 5))
	t.settle(10)
	local rest = fill(go)
	io.move(centre(go))
	io.move(centre(go) + Vector2.new(2, 0))
	t.settle(10)
	t.check(
		"a resting mouse puts the button in the engine Hover state",
		go.GuiState == Enum.GuiState.Hover,
		go.GuiState
	)
	local hovered = fill(go)
	t.note("rest and hover fills", { rest = rest, hover = hovered })
	t.check("the hover StyleRule paints a fill distinct from rest", hovered ~= rest, { rest, hovered })
	io.move(Vector2.new(5, 5))
	t.settle(10)
	local calm = paint(caption)
	io.move(centre(caption))
	io.move(centre(caption) + Vector2.new(2, 0))
	t.settle(10)
	t.note("caption state under the mouse", caption.GuiState)
	t.check(
		"a non-interactive caption paints nothing different under the mouse",
		paint(caption) == calm,
		{ calm, paint(caption) }
	)
	io.move(Vector2.new(5, 5))
	t.settle(10)
	t.check(
		"leaving returns the button to rest",
		go.GuiState == Enum.GuiState.Idle and fill(go) == rest,
		{ go.GuiState, fill(go) }
	)
	io.click(centre(go))
	t.check("a click activates the button once", value.activated == 1, value.activated)
end)

add("touch-never-hovers", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local value = { activated = 0 }
	local stage = hoverProbe(t, value)
	local go = t.maybe(t.find(stage, "Go"), "TextButton")
	if not go then
		t.check("the button mounts", false)
		return
	end
	t.settle(10)
	local rest = fill(go)
	local states = guiStates(go)
	io.click(centre(go))
	t.settle(40)
	t.note("touch states", states)
	t.check("a touch tap never puts the button in the Hover state", table.find(states, "Hover") == nil, states)
	t.check(
		"the tap still activates the button: nothing essential is behind hover",
		value.activated == 1,
		value.activated
	)
	t.check("the button settles back to its rest fill", fill(go) == rest, { fill(go), rest })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	t.check("no help panel shows on touch", visibleNamed(t, assert(gui), "HelpText") == nil)
end)

interactive("hover-arrives-with-a-mouse", {}, function(t: LiveTest)
	touch(t)
	local stage = hoverProbe(t, { activated = 0 })
	local go = t.maybe(t.find(stage, "Go"), "TextButton")
	t.check("the button mounts on the phone", go ~= nil)
	local value = { stage = stage, go = assert(go) }
	return value
end, {
	afterDesktop = function(t: LiveTest, value: { stage: Frame, go: GuiObject })
		t.settle(20)
		t.check("the device now has a mouse", UserInputService.MouseEnabled)
		local io = device(t)
		io.move(Vector2.new(5, 5))
		t.settle(6)
		local rest = fill(value.go)
		io.move(centre(value.go))
		io.move(centre(value.go) + Vector2.new(2, 0))
		t.settle(10)
		t.check(
			"the button mounted under touch hovers when a mouse joins",
			value.go.GuiState == Enum.GuiState.Hover,
			value.go.GuiState
		)
		t.check("and paints its hover fill", fill(value.go) ~= rest, { rest, fill(value.go) })
	end,
})

add("help-leaves-with-its-surface", {}, function(t: LiveTest)
	local io = device(t)
	local open: BooleanCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		open = Compose.cell(true)
		return UI.Sheet "Editor" {
			isPresented = open,
			detent = Compose.cell("medium"),
			title = "Editor",
			content = function(): Instance
				return UI.Button "Post" { label = "Post", help = "Posts this avatar" }
			end,
		}
	end, { frames = 30 })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local post = visibleNamed(t, assert(gui), "Post")
	t.check("the sheet shows its Post button", post ~= nil)
	if not post then
		return
	end
	io.move(centre(post))
	io.move(centre(post) + Vector2.new(1, 0))
	t.settle(50)
	local text = t.maybe(visibleNamed(t, assert(gui), "HelpText"), "TextLabel")
	t.check(
		"resting the mouse shows the help",
		text ~= nil and text.ContentText == "Posts this avatar",
		text and text.ContentText
	)
	open:set(false)
	t.settle(40)
	t.check("dismissing the surface takes its help with it", visibleNamed(t, assert(gui), "HelpText") == nil)
	t.check("and its button", visibleNamed(t, assert(gui), "Post") == nil)
end)

local function sliderProbe(t: LiveTest)
	local value: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		value = Compose.cell(0)
		return Host.Frame "Holder" {
			Position = UDim2.new(0, 40, 0.5, -40),
			Size = UDim2.fromOffset(300, 80),
			BackgroundTransparency = 1,
			UI.Slider "Vol" { value = value, min = 0, max = 100, Size = UDim2.fromOffset(300, 44) },
		}
	end, { frames = 12 })
	return stage, value
end

local function sliderDrag(
	t: LiveTest,
	io: { read drag: (Vector2, Vector2, number?, number?) -> () },
	stage: Frame,
	value: NumberCell,
	where: string
)
	local track = t.maybe(t.find(stage, "Track"), "Frame")
	t.check(`{where}: the track mounts`, track ~= nil)
	if not track then
		return
	end
	t.inside(`{where}: the track is inside the test stage`, track, stage)
	local r = t.rect(track)
	local y = r.y + r.h / 2
	local samples = {}
	local watches: { RBXScriptConnection } = {}
	for _, detector in track:GetDescendants() do
		if detector:IsA("UIDragDetector") then
			local connection: RBXScriptConnection = detector.DragContinue:Connect(function(position: Vector2)
				table.insert(samples, {
					detector = assert(detector.Parent).Name,
					pointer = position,
					track = t.rect(track),
					value = value:peek(),
				})
			end)
			table.insert(watches, connection)
		end
	end
	t.note(`{where} track before`, r)
	io.drag(Vector2.new(r.x + 1, y), Vector2.new(r.x + r.w / 2, y), 16)
	t.settle(10)
	for _, watch in watches do
		watch:Disconnect()
	end
	t.note(`{where} track after`, t.rect(track))
	t.note(`{where} native drag samples`, samples)
	t.note(`{where} value`, value:peek())
	t.near(`{where}: a drag to the middle of the track sets the middle value`, value:peek(), 50, 3)
end

add("slider-mouse-drag", {}, function(t: LiveTest)
	local io = device(t)
	local stage, value = sliderProbe(t)
	sliderDrag(t, io, stage, value, "mouse")
end)

add("touch-slider-drag", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local stage, value = sliderProbe(t)
	sliderDrag(t, io, stage, value, "touch")
end)

add("pad-table-row-a-selects", {}, function(t: LiveTest)
	local io = device(t)
	local selection: SelectionCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local columns2064: { TableColumn } = { { id = "name", label = "Name" } }
		local made: SelectionCell = Compose.cell({})
		selection = made
		local scores: { Score } =
			{ { id = "a", name = "Alpha" }, { id = "b", name = "Bravo" }, { id = "c", name = "Charlie" } }
		local spec: IdNameTableSpec = {
			Name = "Scores",
			from = scores,
			key = "id",
			selection = made,
			selectionMode = "multiple" :: "multiple",
			editing = true,
			Size = UDim2.fromOffset(400, 240),
			columns = columns2064,
		}
		return UI.Table(spec)
	end, { size = Vector2.new(600, 400), frames = 20 })
	local rows: { GuiButton } = {}
	for _, node in stage:GetDescendants() do
		if
			node:IsA("GuiButton")
			and node.Selectable
			and t.visible(node)
			and string.find(node:GetFullName(), "Body", 1, true)
		then
			table.insert(rows, node)
		end
	end
	table.sort(rows, function(a: GuiButton, b: GuiButton)
		return a.AbsolutePosition.Y < b.AbsolutePosition.Y
	end)
	t.check("the table rows are selection stops", #rows >= 3, #rows)
	if #rows < 2 then
		return
	end
	io.warm()
	local stop = gamepadWatch()
	GuiService.SelectedObject = rows[1]
	t.settle(3)
	io.pad("ButtonA")
	t.check("gamepad A on the first row selects it", selection:peek().a == true, selection:peek())
	io.pad("DPadDown")
	t.check("DPadDown moves to the next row", GuiService.SelectedObject ~= rows[1], selectedName())
	io.pad("ButtonA")
	t.check(
		"gamepad A adds the second row",
		selection:peek().a == true and selection:peek().b == true,
		selection:peek()
	)
	io.pad("ButtonA")
	t.check("gamepad A again removes it", selection:peek().b ~= true, selection:peek())
	t.note("gamepad events", stop())
	GuiService.SelectedObject = nil
end)

return cases
