--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local device = Kit.device
local centre = Kit.centre
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

local function churnWatch(root: Instance, properties: { string }): () -> { [string]: number }
	local counts: { [string]: number } = {}
	local connections = {}
	local function watch(node: Instance)
		if node:IsA("GuiObject") or node:IsA("UIScale") or node:IsA("UIStroke") then
			for _, property in properties do
				local ok, signal = pcall(function()
					return node:GetPropertyChangedSignal(property)
				end)
				if ok then
					table.insert(
						connections,
						signal:Connect(function()
							local key = node.Name .. "." .. property
							counts[key] = (counts[key] or 0) + 1
						end)
					)
				end
			end
		end
	end
	watch(root)
	for _, node in root:GetDescendants() do
		watch(node)
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		return counts
	end
end

local function total(counts: { [string]: number }): number
	local sum = 0
	for _, value in counts do
		sum += value
	end
	return sum
end

local function geometryWatch(nodes: { Instance }): () -> number
	local count = 0
	local connections = {}
	for _, node in nodes do
		for _, property in { "AbsolutePosition", "AbsoluteSize" } do
			table.insert(
				connections,
				node:GetPropertyChangedSignal(property):Connect(function()
					count += 1
				end)
			)
		end
	end
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		return count
	end
end

add("feedback-motion-is-paint-only", {}, function(t)
	local io = device(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local invalid: BooleanCell = Compose.cell(false)
		value.invalid = invalid
		value.expanded = Compose.cell(false)
		return UI.VStack "Column" {
			gap = "s",
			UI.Text "Above" { text = "Above" },
			UI.Button "Pop" { label = "Pop", pop = true, onActivate = function() end },
			UI.Text "Middle" { text = "Middle" },
			UI.TextInput "Field" {
				value = Compose.cell("abc"),
				onChange = function() end,
				invalid = invalid,
				hint = "Check this value.",
			},
			UI.Text "Lower" { text = "Lower" },
			UI.DisclosureGroup "Group" {
				label = "Details",
				expanded = value.expanded,
				content = function(): Instance
					return UI.Text "Inside" { text = "Inside" }
				end,
			},
		}
	end, { frames = 20, motionLevel = "normal" })
	local above, pop, middle, field, lower, group =
		t.find(stage, "Above"),
		t.maybe(t.find(stage, "Pop"), "TextButton"),
		t.find(stage, "Middle"),
		t.maybe(t.find(stage, "Field"), "Frame"),
		t.find(stage, "Lower"),
		t.find(stage, "Group")
	t.check("the column mounts", above and pop and middle and field and lower and group and true or false)
	if not (above and pop and middle and field and lower and group) then
		return
	end
	local stopNeighbours = geometryWatch({ above, middle, lower })
	local scale = t.maybe(pop:FindFirstChild("Pop", true), "UIScale")
	local scales = {}
	local samples = {}
	local samplePhase = "pop"
	local sampleWatch = game:GetService("RunService").PreRender:Connect(function()
		local frame = { phase = samplePhase, nodes = {} }
		for _, node in { above, pop, middle, field, lower } do
			table.insert(frame.nodes, {
				node.Name,
				t.as(node, "GuiObject").AbsolutePosition.X,
				t.as(node, "GuiObject").AbsolutePosition.Y,
				t.as(node, "GuiObject").AbsoluteSize.X,
				t.as(node, "GuiObject").AbsoluteSize.Y,
			})
		end
		table.insert(samples, frame)
	end)
	local scaleWatch = game:GetService("RunService").RenderStepped:Connect(function()
		if scale and scale.Scale ~= 1 then
			table.insert(scales, scale.Scale)
		end
	end)
	io.click(centre(pop))
	t.settle(40)
	scaleWatch:Disconnect()
	t.note("pop scale samples", #scales)
	t.check("the Button pop animates its UIScale", #scales > 0, #scales)
	t.check("the pop moves no neighbour", stopNeighbours() == 0)
	local fieldRest = t.rect(field)
	local moved = 0
	local shaking = {}
	for _, node in field:GetDescendants() do
		if node:IsA("GuiObject") then
			table.insert(shaking, node)
		end
	end
	table.insert(shaking, field)
	local stopShake = geometryWatch(shaking)
	stopNeighbours = geometryWatch({ above, middle, lower })
	samplePhase = "invalid"
	value.invalid:set(true)
	t.settle(40)
	sampleWatch:Disconnect()
	t.note("feedback frame samples", samples)
	moved = stopShake()
	t.note("shake geometry events", moved)
	t.check("the invalid shake moves the field's paint", moved > 0, moved)
	t.check("the shake moves no neighbour", stopNeighbours() == 0)
	t.check(
		"the field returns to its slot",
		t.rect(field).x == fieldRest.x and t.rect(field).y == fieldRest.y,
		{ t.rect(field), fieldRest }
	)
	local header = group:FindFirstChild("Header", true) or group
	local caret =
		t.maybe(header:FindFirstChild("LeadingIcon", true) or header:FindFirstChild("TrailingIcon", true), "ImageLabel")
	local title = header:FindFirstChild("Title", true)
	t.check("the group has a caret and a title", caret ~= nil and title ~= nil)
	if caret and title then
		local turns = {}
		local turnWatch = caret:GetPropertyChangedSignal("Rotation"):Connect(function()
			table.insert(turns, t.as(caret, "ImageLabel").Rotation)
		end)
		local stopHeader = geometryWatch({ title, caret, above, middle })
		value.expanded:set(true)
		t.settle(40)
		turnWatch:Disconnect()
		t.note("caret turn", { samples = #turns, final = t.as(caret, "ImageLabel").Rotation })
		t.check("the caret turns", #turns > 1, #turns)
		t.check("the caret turn moves no header text and resizes nothing above", stopHeader() == 0)
		local deadline = os.clock() + 2
		while t.as(caret, "ImageLabel").Rotation ~= 0 and os.clock() < deadline do
			t.settle(1)
		end
		t.check(
			"the expanded disclosure reaches its resting angle",
			t.as(caret, "ImageLabel").Rotation == 0,
			t.as(caret, "ImageLabel").Rotation
		)
	end
	t.settle(20)
	local stopIdle = churnWatch(stage, {
		"Position",
		"Size",
		"AbsolutePosition",
		"AbsoluteSize",
		"Rotation",
		"BackgroundTransparency",
		"BackgroundColor3",
		"TextTransparency",
		"TextColor3",
		"Visible",
		"Text",
		"Scale",
	})
	t.settle(60)
	local idle = stopIdle()
	t.note("idle writes", idle)
	t.check("a settled surface writes nothing across 60 idle frames", total(idle) == 0, idle)
end)

add("card-lift-keeps-every-layout-frame", {}, function(t)
	local io = device(t)
	local stage = t.mount(function(UI: FacetControls)
		local children: { Instance } = {}
		for _, id in { "Cyan", "Violet", "Amber" } do
			table.insert(
				children,
				UI.Card(id)({
					title = id,
					image = if id == "Amber" then "rbxassetid://1" else nil,
					imageAspectRatio = 8,
					caption = "Compare this track and choose your vote.",
					primaryAction = { label = "Vote", onActivate = function() end },
				})
			)
		end
		return UI.VStack "Cards" { width = 740, gap = "m", table.unpack(children) }
	end, { size = Vector2.new(800, 600), frames = 30, motionLevel = "normal" })
	local cards: { GuiObject } = {}
	for _, id in { "Cyan", "Violet", "Amber" } do
		local card = t.find(stage, id)
		assert(card and card:IsA("GuiObject"))
		table.insert(cards, card)
	end
	io.move(Vector2.new(1, 1))
	t.settle(30)
	local rest = {}
	for index, card in cards do
		rest[index] = t.rect(card)
	end
	local faults = {}
	local faultCount = 0
	local watch = game:GetService("RunService").PreRender:Connect(function()
		for index, card in cards do
			local box, base = t.rect(card), rest[index]
			if math.abs(box.y - base.y) > 1 or math.abs(box.h - base.h) > 1 then
				faultCount += 1
				if #faults < 12 then
					table.insert(faults, { card = card.Name, rest = base, actual = box })
				end
			end
		end
	end)
	for _ = 1, 2 do
		for _, card in cards do
			io.move(centre(card))
			t.settle(24)
			t.check(`{card.Name} acknowledges pointer entry`, card:GetAttribute("FacetHovered") == true)
		end
		io.move(Vector2.new(1, 1))
		t.settle(30)
	end
	watch:Disconnect()
	t.note("card layout frame faults", faults)
	t.check("every lift frame preserves all card slots", faultCount == 0, { count = faultCount, samples = faults })
end)

add("sheet-reserves-card-feedback-clearance", {}, function(t)
	local io = device(t)
	local Compose: ComposeModule = t.Facet.Compose
	local size = Compose.cell(Vector2.new(1024, 900))
	local function package(lift: number): ThemePackage
		local theme: ThemePackage = t.Facet.themes.neutralPackage()
		local materialize = assert(theme.metrics.motion.materialize)
		local springs = assert(theme.metrics.motion.springs)
		materialize.lift = lift
		springs.snappy.damping = 0.55
		return theme
	end
	local setTheme: (ThemePackage) -> () = function() end
	local stage = t.mount(function(UI: FacetControls, _host, _compose, env)
		setTheme = function(nextTheme: ThemePackage)
			env.theme:set(nextTheme)
		end
		return UI.Sheet {
			title = "Tracks",
			placement = "center",
			width = "wide",
			isPresented = Compose.cell(true),
			detents = { { id = "body", height = 700 } } :: { SheetDetent },
			content = function(): Instance
				local children: { Instance } = {}
				for _, id in { "Cyan", "Violet", "Amber" } do
					table.insert(
						children,
						UI.Card(id)({
							title = id,
							caption = "Compare this track and choose your vote.",
							primaryAction = { label = "Vote", onActivate = function() end },
						})
					)
				end
				return UI.VStack "Cards" { width = "fill", gap = "m", table.unpack(children) }
			end,
		}
	end, { size = size, theme = package(1.04), frames = 60, motionLevel = "normal" })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local body = t.find(assert(gui), "SheetContent") :: ScrollingFrame
	local cards: { GuiObject } = {}
	for _, id in { "Cyan", "Violet", "Amber" } do
		local card = t.find(assert(gui), id)
		assert(card and card:IsA("GuiObject"))
		table.insert(cards, card)
	end
	local faults = {}
	local faultCount = 0
	local phase = "wide"
	local checking = false
	local peak = 1
	local watch = game:GetService("RunService").PreRender:Connect(function()
		if not checking then
			return
		end
		local clip = t.rect(body)
		for _, card in cards do
			local paint = card:FindFirstChild("FeedbackPaint", true)
			if paint and paint:IsA("GuiObject") and paint.Visible then
				local scale = paint:FindFirstChild("PaintLift")
				if scale and scale:IsA("UIScale") then
					peak = math.max(peak, scale.Scale)
				end
				local box = t.rect(paint)
				if box.x < clip.x - 0.5 or box.r > clip.r + 0.5 then
					faultCount += 1
					if #faults < 12 then
						table.insert(faults, { phase = phase, card = card.Name, paint = box, clip = clip })
					end
				end
			end
		end
	end)
	for _, mode in { "wide", "compact", "changed theme" } do
		checking = false
		phase = mode
		io.move(Vector2.new(1, 1))
		local deadline = os.clock() + 2
		local function resting(): boolean
			for _, card in cards do
				if card:FindFirstChild("FeedbackPaint", true) then
					return false
				end
			end
			return true
		end
		while not resting() and os.clock() < deadline do
			t.settle(1)
		end
		t.check(`{mode} starts with resting cards`, resting())
		if mode == "compact" then
			size:set(Vector2.new(360, 700))
		elseif mode == "changed theme" then
			size:set(Vector2.new(1024, 900))
			setTheme(package(1.12))
		end
		t.settle(60)
		peak = 1
		checking = true
		for _, card in cards do
			body.CanvasPosition = Vector2.new(
				0,
				math.max(0, body.CanvasPosition.Y + card.AbsolutePosition.Y - body.AbsolutePosition.Y - 40)
			)
			t.settle(12)
			io.move(centre(card))
			t.settle(30)
			t.check(`{mode} {card.Name} acknowledges pointer entry`, card:GetAttribute("FacetHovered") == true)
		end
		local target = if mode == "changed theme" then 1.12 else 1.04
		local peakDeadline = os.clock() + 2
		while peak <= target and os.clock() < peakDeadline do
			t.settle(1)
		end
		t.check(`{mode} includes the spring overshoot`, peak > target, peak)
		t.note(`{mode} peak scale`, peak)
	end
	phase = "active resize"
	GuiService.SelectedObject = t.get(cards[3], "Primary", "TextButton")
	io.move(Vector2.new(1, 1))
	for _, viewport in { Vector2.new(360, 700), Vector2.new(1024, 900) } do
		size:set(viewport)
		t.settle(60)
		t.check("selection keeps the resized card engaged", cards[3]:GetAttribute("FacetLifting") == true)
	end
	GuiService.SelectedObject = nil
	io.move(Vector2.new(1, 1))
	t.settle(40)
	watch:Disconnect()
	t.note("feedback clipping frames", faults)
	t.check(
		"card feedback stays inside each Sheet viewport at every frame",
		faultCount == 0,
		{ count = faultCount, samples = faults }
	)
end)

return { cases = cases, geometryWatch = geometryWatch }
