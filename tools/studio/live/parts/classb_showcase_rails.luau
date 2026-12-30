--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")
local loadModel: (Instance) -> typeof(require("@repo/examples/virtual_monitors/model")) = require
local loadDesktop: (Instance) -> typeof(require("@repo/examples/virtual_monitors/desktop")) = require
local loadTheme: (Instance) -> typeof(require("@repo/examples/virtual_monitors/theme")) = require
local loadScreens: (Instance) -> typeof(require("@repo/examples/virtual_monitors/screens")) = require
local selectedName = Kit.selectedName
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type MonitorActions = typeof(require("@repo/tools/typecheck/live").MonitorActions)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type RecipesBuilt = typeof(require("@repo/tools/typecheck/live").ScenarioBuilds.recipes_common)

local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

type Built = (() -> unknown) | { screen: () -> unknown }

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

local function selectables(t: LiveTest, root: Instance)
	local out = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node.Selectable and t.visible(node) and t.clipped(node) ~= nil then
			table.insert(out, node)
		end
	end
	return out
end

local function reached(paths: { string }, fragment: string): boolean
	for _, path in paths do
		if string.find(path, fragment, 1, true) then
			return true
		end
	end
	return false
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

return { cases = cases, monitors = monitors, selectableIn = selectableIn }
