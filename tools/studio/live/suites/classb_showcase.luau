--!strict
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type MonitorActions = typeof(require("@repo/tools/typecheck/live").MonitorActions)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Built = (() -> unknown) | { screen: () -> unknown }
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")
local loadModel: (Instance) -> typeof(require("@repo/examples/virtual_monitors/model")) = require
local loadDesktop: (Instance) -> typeof(require("@repo/examples/virtual_monitors/desktop")) = require
local loadTheme: (Instance) -> typeof(require("@repo/examples/virtual_monitors/theme")) = require
local loadScreens: (Instance) -> typeof(require("@repo/examples/virtual_monitors/screens")) = require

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

local function selectedPath(root: Instance?): string
	local selected = GuiService.SelectedObject
	if not selected then
		return "nil"
	end
	local parts = {}
	local at: Instance? = selected
	while at and at ~= root and not at:IsA("LayerCollector") do
		table.insert(parts, 1, at.Name)
		at = at.Parent
	end
	return table.concat(parts, "/")
end

type Watch = { visited: { string }, paths: { string }, connection: RBXScriptConnection }

local function watch(root: Instance?): Watch
	local visited: { string }, paths: { string } = {}, {}
	return {
		visited = visited,
		paths = paths,
		connection = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
			table.insert(visited, selectedName())
			table.insert(paths, selectedPath(root))
		end),
	}
end

local function stop(value: { read watch: Watch })
	value.watch.connection:Disconnect()
	GuiService.SelectedObject = nil
end

type MonitorOptions = {
	read motionLevel: ("normal" | "limited" | "none")?,
	read progress: number?,
	read tab: string?,
}

local function monitors(t: LiveTest, size: Vector2?, app: string, options: MonitorOptions?)
	local config: MonitorOptions = options or {}
	local motionLevel = config.motionLevel
	local folder = storage:WaitForChild("VirtualMonitors")
	local screens = loadScreens(folder:WaitForChild("screens"))
	local theme = loadTheme(folder:WaitForChild("theme"))
	local desktop = loadDesktop(folder:WaitForChild("desktop"))
	local modelModule = loadModel(folder:WaitForChild("model"))
	local package = theme.create(t.Facet, if app == "Desktop" then "Discover" else app)
	local value = {}
	value.stage = t.mount(function(_, _, Compose: ComposeModule, env)
		local model = modelModule.new(Compose)
		Compose.cleanup(model.dispose)
		value.model = model
		local reducedMotion: BooleanCell = Compose.cell(motionLevel ~= "normal")
		local actions: MonitorActions = {
			model = model,
			spatial = false,
			theme = package,
			reducedMotion = reducedMotion,
			motionLevel = motionLevel or "none",
		}
		local views = screens.create(t.Facet, env.runtime, actions)
		if app == "Desktop" then
			value.progress = Compose.cell(config.progress or 1)
			model.mode:set("Screen")
			model.selectedTab:set(config.tab or "Discover")
			return desktop.create(
				t.Facet,
				env.runtime,
				views,
				model,
				value.progress,
				{ theme = package, reducedMotion = reducedMotion }
			)()
		end
		model.selectedTab:set(app)
		return views[app]()
	end, { size = size, theme = package, palette = theme.paletteName("sage", true), frames = 30 })
	t.settle(20)
	return value
end

local function endDevice(t: LiveTest)
	pcall(function()
		game:GetService("StudioDeviceSimulatorService"):StopSimulationAsync()
	end)
	t.settle(30)
end

local function selectables(t: LiveTest, root: Instance)
	local out = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node.Selectable and t.visible(node) and t.clipped(node) ~= nil then
			table.insert(out, node)
		end
	end
	return out
end

local function buttonNamed(root: Instance, name: string): GuiButton?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiButton") then
			return node
		end
	end
	return nil
end

local function reached(paths: { string }, fragment: string): boolean
	for _, path in paths do
		if string.find(path, fragment, 1, true) then
			return true
		end
	end
	return false
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function selectableIn(node: Instance): GuiObject?
	if node:IsA("GuiObject") and node.Selectable then
		return node
	end
	for _, child in node:GetDescendants() do
		if child:IsA("GuiObject") and child.Selectable then
			return child
		end
	end
	return nil
end

type RecipesBuilt = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.recipes_common)
type RailValue = {
	stage: Frame,
	built: RecipesBuilt,
	rail: ScrollingFrame,
	tail: GuiObject,
	before: number,
	watch: Watch,
}

interactive("recipe-rail-tab-scrolls-tail", {}, function(t): RailValue
	local stage, built = t.openScenario("recipes_common", { size = Vector2.new(320, 700) })
	local rail = t.get(stage, "RailChips", "ScrollingFrame")
	local start = t.find(rail, "Wet Weather")
	local tail = t.get(rail, "Ghost Lap", "TextButton")
	t.check("the rail and its two chips mount", rail ~= nil and start ~= nil and tail ~= nil)
	GuiService.SelectedObject = selectableIn(assert(start))
	t.settle(10)
	local before = rail.CanvasPosition.X
	t.note("rail canvas before", before)
	t.check("Wet Weather takes the selection", selectedName() == "Wet Weather", selectedPath(stage))
	return { stage = stage, built = built, rail = rail, tail = tail, before = before, watch = watch(stage) }
end, {
	afterRight = function(t: LiveTest, value: RailValue)
		t.settle(10)
		t.note("Right visits", table.clone(value.watch.paths))
		t.check("one Right selects Ghost Lap", selectedName() == "Ghost Lap", selectedPath(value.stage))
		local after = value.rail.CanvasPosition.X
		t.check(
			"the rail scrolls toward its tail",
			after > value.before + 0.5,
			{ before = value.before, after = after }
		)
		t.inside("Ghost Lap is whole inside the rail window", value.tail, value.rail)
		local first
		for _, node in t.get(value.stage, "Page", "Frame"):GetDescendants() do
			if
				node:IsA("GuiObject")
				and node.Selectable
				and t.visible(node)
				and (first == nil or node.AbsolutePosition.Y < first.AbsolutePosition.Y)
			then
				first = node
			end
		end
		GuiService.SelectedObject = first
		t.settle(6)
		t.note("walk starts at", selectedPath(value.stage))
		table.clear(value.watch.visited)
		table.clear(value.watch.paths)
	end,
	afterWrapRight = function(t: LiveTest, value: RailValue)
		local selected = GuiService.SelectedObject
		local wrapped = t.find(value.stage, "WrapChecks")
		t.check(
			"Right reaches the next wrapped checkbox",
			selected ~= nil and selected.Name == "fuel" and selected.Parent == wrapped
		)
	end,
	afterWalk = function(t: LiveTest, value: RailValue)
		t.note("collection walk visits", table.clone(value.watch.paths))
		for _, fragment in { "CheckboxGroup/fuel", "WrapChecks/fuel", "WrapChips/", "RailChips/Row/" } do
			t.check(`the collection walk reaches {fragment}`, reached(value.watch.paths, fragment), fragment)
		end
		t.note("Down walk stops at", selectedPath(value.stage))
		local action = t.get(assert(t.find(value.stage, "EmptyCollection")), "Action", "TextButton")
		GuiService.SelectedObject = action
		t.settle(10)
		table.clear(value.watch.visited)
		table.clear(value.watch.paths)
	end,
	afterAccordion = function(t: LiveTest, value: RailValue)
		t.note("second Down walk visits", table.clone(value.watch.paths))
		for _, fragment in { "NoResults/Action", "Accordion/Rules", "Accordion/Setup", "Accordion/Rewards" } do
			t.check(`the second Down walk reaches {fragment}`, reached(value.watch.paths, fragment), fragment)
		end
		local content = t.get(value.stage, "Content", "ScrollingFrame")
		local selected = GuiService.SelectedObject
		if selected then
			t.note("last header and page scroller", {
				header = t.rect(selected),
				scroller = t.rect(content),
				canvas = content.AbsoluteCanvasSize,
				page = t.get(value.stage, "Page", "Frame").AbsoluteSize,
				position = content.CanvasPosition,
			})
		end
		stop(value)
	end,
})

add("vm-phone-avatar-and-assistant", {}, function(t)
	for app, names in
		{ Avatar = { "Palette", "Hat", "MotionRow", "Reset" }, Chat = { "Draft", "Send" } } :: { [string]: { string } }
	do
		local value = monitors(t, Vector2.new(393, 740), app)
		local stage = value.stage
		local stops = selectables(t, stage)
		t.note(`{app} selectable stops`, #stops)
		t.check(`{app} offers selectable controls on a phone`, #stops >= 4, #stops)
		for _, name in names do
			local node = t.find(stage, name)
			local stop = node and selectableIn(node)
			t.check(`{app} {name} is selectable`, stop ~= nil and t.visible(stop))
		end
		local found = t.offenders(stage, stage)
		t.check(`{app} nothing crosses a lateral edge`, #found.lateral == 0, found.lateral)
		local cut = {}
		for _, entry in found.clipped do
			local bounds, box = entry[3], entry[4]
			assert(typeof(bounds) == "Vector2" and typeof(box) == "Vector2")
			if bounds.X > box.X + 0.5 or bounds.Y > box.Y + 0.5 then
				table.insert(cut, entry)
			end
		end
		t.check(`{app} no text is cut`, #cut == 0, cut)
		t.cleanup()
	end
end)

add("vm-saved-shelf-takes-the-column", {}, function(t)
	for _, size in { Vector2.new(1920, 1080), Vector2.new(1280, 720), Vector2.new(920, 640) } do
		local where = `{size.X}x{size.Y}`
		local value = monitors(t, size, "Discover")
		local stage, model = value.stage, value.model
		local body = t.maybe(t.find(stage, "DiscoverBody"), "Frame")
		local games = t.maybe(t.find(stage, "Games"), "ScrollingFrame")
		t.check(`{where} the Discover body and the Games grid mount`, body ~= nil and games ~= nil)
		if not (body and games) then
			t.cleanup()
			continue
		end
		t.stable(games)
		local grid = t.rect(games)
		local items = model.catalog.items:peek()
		model.toggleSaved(items[1].id)
		model.toggleSaved(items[2].id)
		model.shelf:set("saved")
		t.settle(30)
		local saved = t.maybe(t.find(stage, "SavedGames"), "Frame")
		t.check(`{where} the Games grid unmounts on the Saved shelf`, t.find(stage, "Games") == nil)
		t.check(`{where} the Saved table mounts`, saved ~= nil)
		if saved then
			t.stable(saved)
			local r = t.rect(saved)
			t.note(`{where} grid and saved heights`, { grid = grid.h, saved = r.h })
			t.check(
				`{where} the Saved table is at least 0.9 of the Games grid height`,
				r.h >= grid.h * 0.9,
				{ grid = grid.h, saved = r.h }
			)
			t.inside(`{where} the Saved table stays inside the Discover body`, saved, body, 1)
		end
		model.shelf:set("browse")
		t.settle(30)
		t.check(`{where} the Games grid returns on the Browse shelf`, t.find(stage, "Games") ~= nil)
		t.cleanup()
	end
end)

add("vm-card-expansion-paints-before-it-finishes", {}, function(t)
	endDevice(t)
	local value = monitors(t, nil, "Discover", { motionLevel = "normal" })
	local card = t.as(t.find(value.stage, "Game_1"), "Frame")
	local body = t.as(t.find(card, "Body"), "TextButton")
	local gui = assert(value.stage:FindFirstAncestorWhichIsA("LayerCollector"))
	local samples = {}
	local closing = false
	local connection = game:GetService("RunService").PreRender:Connect(function()
		local panel = gui:FindFirstChild("AlertPanel", true)
		if panel and panel:IsA("GuiObject") then
			local painted = true
			local at: Instance? = panel
			while at and at ~= gui do
				if at:IsA("GuiObject") then
					painted = painted and at.Visible
					if at:IsA("CanvasGroup") then
						painted = painted and at.GroupTransparency < 1
					end
					local gradient = at:FindFirstChildWhichIsA("UIGradient")
					if gradient and gradient.Enabled then
						local masked = true
						for _, point in gradient.Transparency.Keypoints do
							masked = masked and point.Value >= 1
						end
						painted = painted and not masked
					end
				end
				at = at.Parent
			end
			table.insert(samples, { width = panel.AbsoluteSize.X, painted = painted, closing = closing })
		end
	end)
	local virtual = game:GetService("UserInputService"):CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	local function click(node: GuiObject)
		local at = node.AbsolutePosition + node.AbsoluteSize / 2 + GuiService:GetGuiInset()
		virtual:SendMousePosition(at)
		t.settle(2)
		virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, false)
	end
	local sourceWidth = card.AbsoluteSize.X
	click(body)
	t.settle(45)
	local panel = gui:FindFirstChild("AlertPanel", true)
	t.check("tapping the card opens its detail", panel ~= nil)
	local growing, shrinking = 0, 0
	if panel and panel:IsA("GuiObject") then
		local destination = panel.AbsoluteSize.X
		for _, sample in samples do
			if sample.painted and sample.width > sourceWidth + 2 and sample.width < destination - 2 then
				growing += 1
			end
		end
		closing = true
		click(assert(buttonNamed(panel, "close")))
		t.settle(30)
		for _, sample in samples do
			if
				sample.closing
				and sample.painted
				and sample.width > sourceWidth + 2
				and sample.width < destination - 2
			then
				shrinking += 1
			end
		end
		t.check("closing releases the detail", gui:FindFirstChild("AlertPanel", true) == nil)
	end
	connection:Disconnect()
	t.attach("card-motion.json", samples)
	t.check("the expansion paints intermediate rectangles", growing > 0, growing)
	t.check("the return paints intermediate rectangles", shrinking > 0, shrinking)
	t.cleanup()
end)

add("vm-detail-information-scrolls", {}, function(t)
	for _, size in { Vector2.new(920, 640), Vector2.new(393, 852), Vector2.new(1920, 1080) } do
		local where = `{size.X}x{size.Y}`
		local viewport = if size.X == 1920
			then workspace.CurrentCamera.ViewportSize
			else t.device({ device = "generic_handheld_720", width = size.X, height = size.Y })
		t.note(`{where} viewport`, viewport)
		local value = monitors(t, nil, "Discover")
		local item = value.model.catalog.items:peek()[1]
		value.model.selectGame(item)
		t.settle(40)
		local gui = value.stage:FindFirstAncestorWhichIsA("LayerCollector")
		local details = gui and visibleNamed(t, gui, "GameDetails")
		t.check(`{where} the detail opens`, details ~= nil)
		if details then
			local panel = t.maybe(details:FindFirstAncestor("AlertPanel"), "Frame")
			local scroller = t.maybe(details:FindFirstAncestorWhichIsA("ScrollingFrame"), "ScrollingFrame")
			t.check(`{where} the detail content is in a scroller in the panel`, scroller ~= nil and panel ~= nil)
			if scroller and panel then
				t.inside(`{where} the panel is inside the screen`, panel, assert(gui), 1)
				t.inside(`{where} the scroller is inside the panel`, scroller, panel, 1)
				local window = scroller.AbsoluteWindowSize
				local canvas = scroller.AbsoluteCanvasSize
				t.note(`{where} panel, window and canvas`, { t.rect(panel), window, canvas })
				t.check(
					`{where} the canvas holds the whole detail`,
					canvas.Y + 1 >= details.AbsoluteSize.Y,
					{ canvas = canvas.Y, details = details.AbsoluteSize.Y }
				)
				scroller.CanvasPosition = Vector2.new(0, math.max(0, canvas.Y - window.Y))
				t.settle(10)
				local frame = {
					x = scroller.AbsolutePosition.X,
					y = scroller.AbsolutePosition.Y,
					r = scroller.AbsolutePosition.X + window.X,
					b = scroller.AbsolutePosition.Y + window.Y,
				}
				for _, name in { "Sparkline", "DetailsTabs" } do
					local node = visibleNamed(t, details, name)
					t.check(`{where} {name} exists`, node ~= nil)
					if node then
						t.inside(`{where} {name} is inside the scroller window at the scroll end`, node, frame, 1)
					end
				end
				local found = t.offenders(details, panel)
				t.check(`{where} nothing in the detail crosses the panel sides`, #found.lateral == 0, found.lateral)
			end
		end
		t.cleanup()
		endDevice(t)
	end
end)

local function tabButton(t: LiveTest, root: Instance, id: string): GuiButton?
	for _, node in root:GetDescendants() do
		if node.Name == id and node:IsA("GuiButton") and t.visible(node) and t.clipped(node) ~= nil then
			return node
		end
	end
	return nil
end

local function clipCheck(t: LiveTest, name: string, node: GuiObject, stage: Frame): number
	local hosts = 0
	local at = node.Parent
	local seen = t.rect(node)
	while at and at:IsA("GuiObject") do
		if at.ClipsDescendants or at:IsA("ScrollingFrame") then
			if at:IsA("ScrollingFrame") then
				hosts += 1
			end
			t.inside(`{name} inside {at.Name}`, seen, at, 0.5)
		end
		at = at.Parent
	end
	t.inside(`{name} inside the screen`, seen, stage, 0.5)
	return hosts
end

interactive("showcase-rail-tail-inside-clips", {}, function(t)
	local value = {}
	local stage, built = t.openScenario("all_controls", { size = Vector2.new(390, 700), frames = 30 })
	value.stage, value.built = stage, built
	local actions = tabButton(t, stage, "actions")
	t.check("the Actions category is a selection stop", actions ~= nil)
	GuiService.SelectedObject = actions
	t.settle(4)
	return value
end, {
	afterReturnActions = function(t, value)
		t.settle(30)
		t.check(
			"Return opens Actions",
			value.built.report().selected.Categories == "actions",
			value.built.report().selected
		)
		GuiService.SelectedObject = tabButton(t, value.stage, "recipes")
		t.settle(4)
		t.check("the Recipes tab takes the selection", selectedName() == "recipes", selectedName())
	end,
	afterReturnRecipes = function(t, value)
		t.settle(30)
		t.check("Return opens Recipes", value.built.report().active == "recipes", value.built.report().active)
		local rail = visibleNamed(t, value.stage, "RailChips")
		value.rail = rail
		GuiService.SelectedObject = rail and selectableIn(assert(t.find(rail, "Ghost Lap")))
		t.settle(10)
		t.check("Ghost Lap takes the selection", selectedName() == "Ghost Lap", selectedName())
	end,
	afterRight = function(t, value)
		t.settle(10)
		local target = GuiService.SelectedObject
		t.check("Right selects Custom Rules", selectedName() == "Custom Rules", selectedName())
		if target then
			local hosts = clipCheck(t, "Custom Rules", target, value.stage)
			t.note("scroll hosts around Custom Rules", hosts)
			t.check("Custom Rules sits in nested scroll hosts", hosts >= 2, hosts)
			t.note("Custom Rules rect", t.rect(target))
		end
	end,
	afterReturnChip = function(t, value)
		t.settle(6)
		local example = value.built.report().example
		t.check(
			"Return selects Custom Rules",
			example ~= nil and example.railSelected["Custom Rules"] == true,
			example and example.railSelected
		)
		GuiService.SelectedObject = nil
	end,
})

interactive("inner-tabs-widen-to-engine-words", {}, function(t)
	local value = {}
	local stage, built = t.openScenario("all_controls", { size = Vector2.new(1500, 740), frames = 30 })
	value.stage, value.built = stage, built
	GuiService.SelectedObject = tabButton(t, stage, "actions")
	t.settle(4)
	t.check("the Actions category takes the selection", selectedName() == "actions", selectedName())
	return value
end, {
	afterReturn = function(t, value)
		t.settle(40)
		t.check(
			"Return opens Actions",
			value.built.report().selected.Categories == "actions",
			value.built.report().selected
		)
		for id, word in
			{ buttons = "Buttons", recipes = "Recipes", menus = "Menus", sheets = "Sheets", help = "Help" } :: { [string]: string }
		do
			local button = tabButton(t, value.stage, id)
			t.check(`{word} tab shows`, button ~= nil)
			if button then
				local label = button:FindFirstChild("Label", true)
				local text = if label and label:IsA("TextLabel") then label else button
				t.check(
					`{word} shows its whole word`,
					text.ContentText == word and text.TextBounds.X <= text.AbsoluteSize.X + 0.5,
					{ text.ContentText, text.TextBounds, text.AbsoluteSize }
				)
				t.check(
					`{word} tab is wider than its engine words plus padding`,
					button.AbsoluteSize.X >= text.TextBounds.X + 24 - 0.5,
					{ button = button.AbsoluteSize.X, words = text.TextBounds.X }
				)
			end
		end
		GuiService.SelectedObject = nil
	end,
})

local overlayCase: Case = {
	id = "showcase-outside-dismiss",
	contracts = {},
	keepGallery = true,
	run = function(t: LiveTest)
		local api = assert(workspace:WaitForChild("FacetShowcaseAPI"))
		local playerGui = game:GetService("Players").LocalPlayer.PlayerGui
		local input = game:GetService("UserInputService")
		local virtual = input:CreateVirtualInput()
		assert(virtual:IsA("VirtualInput"))
		local inset = GuiService:GetGuiInset()
		if input.TouchEnabled and not input.MouseEnabled then
			local shield = Instance.new("ScreenGui")
			shield.DisplayOrder, shield.IgnoreGuiInset = 10000, true
			local pad = Instance.new("TextButton")
			pad.Size, pad.BackgroundTransparency, pad.Text = UDim2.fromScale(1, 1), 1, ""
			pad.Parent, shield.Parent = shield, playerGui
			t.settle(2)
			local seen: Vector3? = nil
			local connection = input.InputBegan:Connect(function(event)
				if event.UserInputType == Enum.UserInputType.Touch then
					seen = event.Position
				end
			end)
			local probe = workspace.CurrentCamera.ViewportSize / 2 + inset
			virtual:SendMousePosition(probe)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
			t.settle(2)
			connection:Disconnect()
			shield:Destroy()
			local observed = assert(seen, "Touch calibration needs a native Touch event")
			inset = probe - Vector2.new(observed.X, observed.Y)
			t.note("touch calibration inset", inset)
		end
		local function click(point: Vector2)
			local at = point + inset
			local delivered = ""
			local connection = input.InputBegan:Connect(function(event)
				delivered = event.UserInputType.Name
			end)
			virtual:SendMousePosition(at)
			t.settle(2)
			virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, false)
			t.settle(30)
			connection:Disconnect()
			t.note("delivered input", delivered)
		end
		for _, section in { "demos", "settings" } do
			t.invoke(api, "panel", section)
			t.settle(40)
			local panel = t.maybe(t.find(playerGui, "Expanded"), "Frame")
			t.check(section .. " opens", panel ~= nil)
			if not panel then
				continue
			end
			local at, size = panel.AbsolutePosition, panel.AbsoluteSize
			click(Vector2.new(at.X + size.X - 4, at.Y + size.Y / 2))
			t.check(section .. " stays open inside", t.find(playerGui, "Expanded") == panel)
			local outside = Vector2.new(at.X + size.X + 1, at.Y + math.min(100, size.Y / 2))
			local hits = playerGui:GetGuiObjectsAtPosition(outside.X, outside.Y)
			local names = {}
			for _, hit in hits do
				table.insert(names, hit:GetFullName())
			end
			t.note(section .. " outside hit targets", names)
			click(outside)
			t.check(section .. " closes outside", t.find(playerGui, "Expanded") == nil)
			local state = t.invoke(api, "report")
			if type(state) == "table" and state.panel then
				t.invoke(api, "panel")
			end
			t.settle(30)
		end
	end,
}
table.insert(cases, overlayCase)

return cases
