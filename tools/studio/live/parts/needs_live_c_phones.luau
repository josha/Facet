--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")
local selectedName = Kit.selectedName
local visibleNamed = Kit.visibleNamed
type LiveModule = typeof(require("@repo/tools/studio/live"))
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local interactive = Kit.interactive(cases)

type Built = (() -> unknown) | { screen: () -> unknown }

local function traceback(message: string): string
	return debug.traceback(message, 2)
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

return { cases = cases }
