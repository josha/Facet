--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local device = Kit.device
local centre = Kit.centre
local Stacks = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_stacks)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local onPhone = Stacks.onPhone
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

add("icon-clamped-to-content-box", {}, function(t)
	for _, entry in t.themes do
		local sizes: { { key: string, size: UDim2, label: string? } } = {
			{ key = "icon-only", size = UDim2.fromOffset(20, 20) },
			{ key = "tight", size = UDim2.fromOffset(52, 44), label = "Go" },
			{ key = "room", size = UDim2.fromOffset(220, 60), label = "Continue" },
		}
		for _, case in sizes do
			local where = `{entry.name} {case.key}`
			local stage = t.mount(function(UI: FacetControls)
				return UI.Button "Back" {
					icon = "chevron.leading",
					label = case.label,
					Size = case.size,
					AutomaticSize = Enum.AutomaticSize.None,
				}
			end, { size = Vector2.new(400, 200), theme = entry.package, frames = 8 })
			local button = t.maybe(t.find(stage, "Back"), "TextButton")
			local icon = button and t.find(button, "LeadingIcon")
			local content = button and t.find(button, "Content")
			t.check(`{where} the icon and content box mount`, icon ~= nil and content ~= nil)
			if icon and content then
				local ib = t.rect(t.as(icon, "ImageLabel"))
				t.check(`{where} the picture is never zero`, ib.w >= 1 and ib.h >= 1, { ib.w, ib.h })
				if case.key == "icon-only" then
					t.inside(
						`{where} the picture stays inside the content box`,
						t.as(icon, "ImageLabel"),
						t.as(content, "Frame"),
						0.5
					)
				else
					local pad = t.maybe(assert(assert(button):FindFirstChildWhichIsA("UIPadding")), "UIPadding")
					local box = t.rect(assert(button))
					local left = if pad then pad:GetStyled("PaddingLeft").Offset else 0
					local right = if pad then pad:GetStyled("PaddingRight").Offset else 0
					local top = if pad then pad:GetStyled("PaddingTop").Offset else 0
					local bottom = if pad then pad:GetStyled("PaddingBottom").Offset else 0
					t.inside(`{where} the picture stays inside the button's content box`, t.as(icon, "ImageLabel"), {
						x = box.x + left,
						y = box.y + top,
						w = box.w - left - right,
						h = box.h - top - bottom,
						r = box.r - right,
						b = box.b - bottom,
					}, 0.5)
				end
				t.inside(`{where} the picture stays inside the button`, t.as(icon, "ImageLabel"), assert(button), 0.5)
				t.note(
					`{where} icon`,
					{ ib.w, ib.h, t.rect(t.as(content, "Frame")).w, t.rect(t.as(content, "Frame")).h }
				)
				if case.key == "room" then
					local metric = entry.package.metrics.controls
					local regular = metric and metric.regular
					local rung = if regular then regular.iconSize else nil
					if rung then
						t.near(`{where} a button with room draws the rung untouched`, ib.w, rung, 0.5)
					end
				end
			end
			t.cleanup()
		end
	end
end)

local function sortable(t: LiveTest, count: number, editing: boolean?)
	local reorders: { { keys: { string }, slot: number } } = {}
	local activated: { string } = {}
	local value = { reorders = reorders, activated = activated }
	value.stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		local items: { { id: string } } = {}
		for index = 1, count do
			items[index] = { id = tostring(index) }
		end
		local rows = Compose.cell(items)
		value.rows = rows
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(20, 200),
			Size = UDim2.fromOffset(320, 264),
			BackgroundTransparency = 1,
			UI.VirtualList "Sortable" {
				from = rows,
				key = "id",
				itemSize = 44,
				reorderable = true,
				editing = editing,
				onReorder = function(keys: { string }, slot: number)
					table.insert(value.reorders, { keys = keys, slot = slot })
				end,
				Size = UDim2.fromScale(1, 1),
				render = function(current): GuiObject
					local item: { id: string } = current:peek()
					return UI.Button {
						Name = "Row" .. item.id,
						label = "Row " .. item.id,
						Size = UDim2.fromScale(1, 1),
						onActivate = function()
							table.insert(value.activated, current:peek().id)
						end,
					}
				end,
			},
		}
	end, { frames = 16 })
	value.list = t.find(value.stage, "Sortable")
	value.body = value.list
		and (
			if value.list:IsA("ScrollingFrame")
				then value.list
				else value.list:FindFirstChildWhichIsA("ScrollingFrame", true)
		)
	return value
end

local function handleOf(value: { read stage: Frame }, id: string): (GuiObject?, GuiObject?)
	local row = value.stage:FindFirstChild("Row" .. id, true)
	local wrapper = row and row:FindFirstAncestor("Reorderable")
	local handle = wrapper and wrapper:FindFirstChild("Move")
	return if handle and handle:IsA("GuiObject") then handle else nil, if row and row:IsA("GuiObject") then row else nil
end

local function dragging(value: { read stage: Frame }): number
	local count = 0
	for _, node in value.stage:GetDescendants() do
		if node.Name == "Reorderable" and node:GetAttribute("FacetDragging") == true then
			count += 1
		end
	end
	return count
end

add("reorder-mouse-thresholds", {}, function(t)
	local io = device(t)
	local value = sortable(t, 12, true)
	local handle, row = handleOf(value, "2")
	t.check("row 2 has a move handle", handle ~= nil and row ~= nil)
	if not (handle and row) then
		return
	end
	local at = centre(handle)
	io.drag(at, at + Vector2.new(0, 2), 2)
	t.settle(10)
	t.note("after a small press", { dragging = dragging(value), reorders = #value.reorders })
	t.check("a press under the drag threshold never reorders", #value.reorders == 0, value.reorders)
	t.check("the tap is not eaten: it arms exactly one row for a move", dragging(value) == 1, dragging(value))
	io.click(at)
	t.settle(10)
	t.check("a second tap commits the armed move in place and ends it", dragging(value) == 0, dragging(value))
	t.note("reorders after the armed tap pair", value.reorders)
	table.clear(value.reorders)
	handle = handleOf(value, "2")
	io.drag(centre(assert(handle)), centre(assert(handle)) + Vector2.new(0, 44 * 2 + 4), 16)
	t.settle(20)
	t.note("drag reorder", value.reorders)
	t.check("a drag past the threshold reorders once", #value.reorders == 1, value.reorders)
	if value.reorders[1] then
		t.check("the dragged key is row 2", value.reorders[1].keys[1] == "2", value.reorders[1].keys)
		t.check("it lands two rows lower", value.reorders[1].slot == 3, value.reorders[1].slot)
	end
	t.check("the drag ends the move", dragging(value) == 0, dragging(value))
	io.click(centre(row))
	t.check(
		"a click on the row content activates it once",
		#value.activated == 1 and value.activated[1] == "2",
		value.activated
	)
end)

add(
	"touch-reorder-arms-and-pans",
	{},
	onPhone(function(t: LiveTest)
		local io = device(t)
		local value = sortable(t, 30, true)
		local handle, row = handleOf(value, "2")
		if not (handle and row and value.body) then
			t.check("the list, row and handle mount", false)
			return
		end
		local before = value.body.CanvasPosition.Y
		local from = centre(row)
		io.drag(from, from - Vector2.new(0, 150), 12)
		t.settle(30)
		t.note("pan on the row", { canvas = value.body.CanvasPosition.Y, reorders = value.reorders })
		t.check(
			"a finger that travels on the row content pans the list",
			value.body.CanvasPosition.Y > before + 20,
			{ before, value.body.CanvasPosition.Y }
		)
		t.check("and never reorders", #value.reorders == 0, value.reorders)
		t.check("and does not activate the row", #value.activated == 0, value.activated)
		t.settle(180)
		value.body.CanvasPosition = Vector2.new(0, 0)
		t.stable(value.body, 10)
		t.check(
			"the pan's momentum has ended before the next gesture",
			value.body.CanvasPosition.Y == 0,
			value.body.CanvasPosition
		)
		handle = handleOf(value, "2")
		local canvasDuring = {}
		local watch = value.body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
			table.insert(canvasDuring, value.body.CanvasPosition.Y)
		end)
		io.drag(centre(assert(handle)), centre(assert(handle)) + Vector2.new(0, 90), 14, 20)
		t.settle(30)
		watch:Disconnect()
		t.note("handle drag", { reorders = value.reorders, canvas = canvasDuring })
		t.check("a finger held on the handle then moved reorders", #value.reorders == 1, value.reorders)
		t.check("the list does not pan under the dragged row", #canvasDuring == 0, canvasDuring)
		t.check("the drag ends", dragging(value) == 0, dragging(value))
	end)
)

add("wheel-scrolls-through-drag-zones", {}, function(t)
	local io = device(t)
	local value = sortable(t, 30, true)
	local handle = handleOf(value, "2")
	if not (handle and value.body) then
		t.check("the handle mounts", false)
		return
	end
	local before = value.body.CanvasPosition.Y
	io.wheel(centre(handle), -3)
	t.settle(20)
	t.note("wheel over the handle", { before, value.body.CanvasPosition.Y })
	t.check(
		"the wheel over a drag handle scrolls the list",
		value.body.CanvasPosition.Y > before + 1,
		{ before, value.body.CanvasPosition.Y }
	)
	local mid = value.body.CanvasPosition.Y
	io.pan(centre(handle), Vector2.new(0, -60))
	t.settle(20)
	t.note("trackpad pan over the handle", { mid, value.body.CanvasPosition.Y })
	t.check("neither starts a reorder", #value.reorders == 0 and dragging(value) == 0, value.reorders)
end)

add("reorder-capture-released-on-teardown", {}, function(t)
	local io = device(t)
	local LogService = game:GetService("LogService")
	local errors = {}
	local watch = LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError then
			table.insert(errors, message)
		end
	end)
	local value = sortable(t, 12, true)
	local handle = handleOf(value, "3")
	if not handle then
		watch:Disconnect()
		t.check("the handle mounts", false)
		return
	end
	local at = centre(handle)
	io.down(at)
	t.settle(2)
	for step = 1, 6 do
		io.move(at + Vector2.new(0, step * 8))
	end
	t.check("a drag is in flight", dragging(value) == 1, dragging(value))
	t.cleanup()
	t.settle(4)
	io.move(at + Vector2.new(0, 80))
	io.up(at + Vector2.new(0, 80))
	t.settle(6)
	t.check("tearing the list down mid-drag raises no error", #errors == 0, errors)
	local fresh = sortable(t, 12, true)
	local second = handleOf(fresh, "2")
	io.drag(centre(assert(second)), centre(assert(second)) + Vector2.new(0, 48), 12)
	t.settle(20)
	watch:Disconnect()
	t.check("a fresh list's press is not blocked by the torn-down capture", #fresh.reorders == 1, fresh.reorders)
	t.check("still no error", #errors == 0, errors)
end)

add("match3-detector-tap-selects-once", {}, function(t)
	local io = device(t)
	local stage, built = t.openExample("07_match3", {
		patch = function(ctx)
			ctx.reducedMotion = ctx.Compose.cell(true)
		end,
	})
	t.settle(30)
	local tile = stage:FindFirstChild("tile" .. tostring(built.tileIdAt(4, 4)), true)
	local hit = tile and tile:FindFirstChild("hit", true)
	t.check("a board tile mounts", hit ~= nil)
	if not hit then
		return
	end
	local stroke = t.maybe(hit:FindFirstChild("Selection"), "UIStroke")
	io.click(centre(t.as(hit, "TextButton")))
	t.settle(10)
	t.check("one tap on a tile selects it once", stroke and stroke.Transparency == 0, stroke and stroke.Transparency)
	io.click(centre(t.as(hit, "TextButton")))
	t.settle(10)
	t.check(
		"a second tap deselects: each tap counted exactly once",
		stroke and stroke.Transparency == 1,
		stroke and stroke.Transparency
	)
	t.check("no swap happened", built.moves() == 0, built.moves())
end)

add(
	"touch-match3-detector-tap-selects-once",
	{},
	onPhone(function(t: LiveTest)
		local io = device(t)
		local stage, built = t.openExample("07_match3", {
			patch = function(ctx)
				ctx.reducedMotion = ctx.Compose.cell(true)
			end,
		})
		t.settle(30)
		local tile = stage:FindFirstChild("tile" .. tostring(built.tileIdAt(4, 4)), true)
		local hit = tile and tile:FindFirstChild("hit", true)
		if not hit then
			t.check("a board tile mounts", false)
			return
		end
		local stroke = t.maybe(hit:FindFirstChild("Selection"), "UIStroke")
		io.click(centre(t.as(hit, "TextButton")))
		t.settle(10)
		t.check(
			"one touch tap on a tile selects it once",
			stroke and stroke.Transparency == 0,
			stroke and stroke.Transparency
		)
		io.click(centre(t.as(hit, "TextButton")))
		t.settle(10)
		t.check("a second touch tap deselects", stroke and stroke.Transparency == 1, stroke and stroke.Transparency)
	end)
)

return { cases = cases, sortable = sortable }
