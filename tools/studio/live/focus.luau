--!strict
local GuiService = game:GetService("GuiService")
local boundaryBudget = (require :: (ModuleScript) -> BoundaryBudget)(
	assert(script.Parent):WaitForChild("focus_boundary") :: ModuleScript
)
local focus = {}
local AtlasPart = require("./parts/focus_atlas")
type BoundaryBudget = AtlasPart.BoundaryBudget
export type View = AtlasPart.View
export type Stop = AtlasPart.Stop
export type Container = AtlasPart.Container
export type Scene = AtlasPart.Scene
export type Moves = AtlasPart.Moves
export type Offsets = AtlasPart.Offsets
export type Scenes = AtlasPart.Scenes
export type Atlas = AtlasPart.Atlas
export type Opened = AtlasPart.Opened

focus.adopt = AtlasPart.adopt
focus.atlas = AtlasPart.atlas
focus.lint = AtlasPart.lint
focus.paths = AtlasPart.paths
focus.rest = AtlasPart.rest
focus.scene = AtlasPart.scene
focus.settle = AtlasPart.settle
focus.stops = AtlasPart.stops

local builders = AtlasPart.builders
local live = AtlasPart.live
local pathOf = AtlasPart.pathOf
local shown = AtlasPart.shown
local named = AtlasPart.named
local scrollOffsets = AtlasPart.scrollOffsets
local settle = AtlasPart.settle
local current = AtlasPart.current
local signature = AtlasPart.signature
local same = AtlasPart.same
local order = AtlasPart.order

function focus.walk(
	root: Instance,
	stops: { GuiObject },
	paths: { [Instance]: string },
	keys: { string },
	atlas: Atlas?,
	restore: (() -> ())?,
	resumePaths: { string }?,
	onPage: (() -> boolean)?
): (Moves, Offsets, Scenes)
	local moves: Moves, offsets: Offsets, scenes: Scenes = {}, {}, {}
	local queue: { string } = if resumePaths then table.clone(resumePaths) else order(stops, paths)
	local queued: { [string]: boolean } = {}
	local reveals: { [string]: string? } = {}
	local revealKeys: { [string]: string? } = {}
	local function owner(path: string): string?
		local content = string.match(path, "^(.-/Items/[^/]+/Content)/Card/")
		return if content then content .. "/RowHit" else nil
	end
	for _, path in queue do
		queued[path] = true
		reveals[path] = owner(path)
	end
	if atlas then
		for _, entry in atlas.stops do
			if not queued[entry.path] and resumePaths == nil then
				table.insert(queue, entry.path)
			end
			queued[entry.path] = true
			reveals[entry.path] = owner(entry.path)
		end
	end
	local function discover(source: string?, key: string?)
		if atlas == nil or (onPage and not onPage()) then
			return
		end
		local byPath = current(root)
		local added: { string } = {}
		for path in byPath do
			if not queued[path] then
				table.insert(added, path)
			end
		end
		table.sort(added)
		for _, path in added do
			queued[path] = true
			table.insert(queue, path)
			if source then
				reveals[path] = owner(path) or source
				if owner(path) == nil then
					revealKeys[path] = key
				end
			end
			local builder = builders[atlas]
			if builder then
				local found = false
				for _, entry in atlas.stops do
					found = found or entry.path == path
				end
				if not found then
					table.insert(atlas.stops, builder.describe(byPath[path], path))
				end
			end
		end
	end
	local function select(path: string, depth: number): GuiObject?
		if depth > 8 then
			return nil
		end
		local node: GuiObject? = current(root)[path]
		local reveal = reveals[path]
		if node == nil and reveal then
			select(reveal, depth + 1)
			node = current(root)[path]
			local key = revealKeys[path]
			if node == nil and key then
				live().press({ key })
				settle(root)
				node = current(root)[path]
			end
		end
		if node and pcall(function()
			GuiService.SelectedObject = node
		end) then
			settle(root)
			discover(path)
			return current(root)[path]
		end
		return nil
	end
	local head = 1
	while queue[head] do
		local path = queue[head]
		head += 1
		local row: { [string]: string? }, view: { [string]: View } = {}, {}
		local seen: { [string]: Scene } = {}
		for _, key in keys do
			local node = select(path, 0)
			if node == nil and restore then
				restore()
				settle(root)
				discover(nil)
				node = select(path, 0)
			end
			if node == nil then
				continue
			end
			local horizontal = string.find(key, "Left", 1, true) or string.find(key, "Right", 1, true)
			local vertical = string.find(key, "Up", 1, true) or string.find(key, "Down", 1, true)
			local axis = node:GetAttribute("axis")
			local boundary = node:HasTag("facet-adjustable")
				and ((axis == "horizontal" and horizontal ~= nil) or (axis == "vertical" and vertical ~= nil))
			local limit = if boundary then 128 else 1
			local attempt = 0
			while attempt < limit do
				attempt += 1
				view[key] = scrollOffsets(root)
				local before = current(root)
				local value = node:GetAttribute("value")
				local was = signature(before)
				live().press({ key })
				settle(root)
				local now = GuiService.SelectedObject
				local after, named = current(root)
				discover(path, key)
				local target = if now and now ~= node then named[now] or pathOf(now, root) else nil
				row[key] = target
				seen[key] = if atlas then focus.scene(atlas, after, view[key]) else nil
				if atlas then
					local traces = atlas.traces or {}
					atlas.traces = traces
					table.insert(traces, {
						from = path,
						key = key,
						attempt = attempt,
						value = value,
						afterValue = node:GetAttribute("value"),
						target = target,
					})
				end
				if onPage and not onPage() and restore then
					restore()
					settle(root)
					break
				end
				if target or now ~= node then
					break
				end
				if boundary and value ~= node:GetAttribute("value") then
					limit = math.max(
						limit,
						boundaryBudget(
							node:GetAttribute("minimum"),
							node:GetAttribute("maximum"),
							value,
							node:GetAttribute("value")
						)
					)
					assert(attempt < limit, `focus walk did not reach the value boundary: {path} {key}`)
				elseif restore and not same(was, signature(after)) then
					restore()
					settle(root)
					discover(nil)
					break
				else
					break
				end
			end
		end
		moves[path] = row
		offsets[path] = view
		if next(seen) then
			scenes[path] = seen
		end
	end
	GuiService.SelectedObject = nil
	settle(root)
	return moves, offsets, scenes
end

function focus.walkUp(
	root: Instance,
	stops: { GuiObject },
	paths: { [Instance]: string },
	timeout: number,
	atlas: Atlas?,
	restore: (() -> ())?
): ({ [string]: string? }, { [string]: View }, { [string]: Scene })
	local arrivals = 0
	local connection = game:GetService("UserInputService").InputBegan:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.DPadUp then
			arrivals += 1
		end
	end)
	local moves: { [string]: string? }, offsets: { [string]: View }, scenes: { [string]: Scene } = {}, {}, {}
	for _, path in order(stops, paths) do
		local node: GuiObject? = current(root)[path]
		if node == nil and restore then
			restore()
			node = current(root)[path]
		end
		if node == nil then
			continue
		end
		local before: number? = nil
		local view: { [string]: { number } }? = nil
		for _ = 1, 5 do
			if not pcall(function()
				GuiService.SelectedObject = node
			end) then
				break
			end
			view = settle(root)
			before = arrivals
			if GuiService.SelectedObject == node then
				break
			end
		end
		local arrivedFrom, settledView = before, view
		if arrivedFrom == nil or settledView == nil then
			continue
		end
		local shownNow = current(root)
		local was = signature(shownNow)
		local started = os.clock()
		while arrivals == arrivedFrom and os.clock() - started < timeout do
			task.wait()
		end
		for _ = 1, 8 do
			task.wait()
		end
		settle(root)
		local now = GuiService.SelectedObject
		local after, named = current(root)
		local scene = if atlas then focus.scene(atlas, after, settledView) else nil
		moves[path] = if arrivals ~= arrivedFrom + 1
			then `unsettled:{arrivals - arrivedFrom}`
			elseif now and now ~= node then named[now] or pathOf(now, root)
			else nil
		offsets[path] = settledView
		scenes[path] = scene
		if restore and now == node and not same(was, signature(after)) then
			restore()
		end
	end
	connection:Disconnect()
	GuiService.SelectedObject = nil
	return moves, offsets, scenes
end

function focus.opened(
	root: Instance,
	trigger: GuiObject,
	keys: {
		open: string,
		close: string,
		moves: { string },
		up: number?,
		closeFrom: string?,
		onPage: (() -> boolean)?,
		restorePage: (() -> ())?,
	}
): Opened
	local before: { [GuiObject]: boolean } = {}
	for _, node in focus.stops(root) do
		before[node] = true
	end
	GuiService.SelectedObject = trigger
	settle(root)
	live().press({ keys.open }, 2)
	local started = os.clock()
	while GuiService.SelectedObject == trigger and os.clock() - started < 2 do
		task.wait()
	end
	local entered = os.clock() - started
	local inside: { GuiObject } = {}
	local function gather(limit: number, entering: boolean?)
		local stable = 0
		local from = os.clock()
		inside = {}
		while (stable < 3 or (entering == true and #inside == 0)) and os.clock() - from < limit do
			task.wait(0.15)
			local now = {}
			for _, node in focus.stops(root) do
				if not before[node] then
					table.insert(now, node)
				end
			end
			stable = if #now == #inside then stable + 1 else 0
			inside = now
		end
		settle(root)
	end
	gather(4, true)
	local landed = GuiService.SelectedObject
	if landed and not before[landed] and not table.find(inside, landed) then
		table.insert(inside, landed)
	end
	local paths = focus.paths(root, inside)
	local members = {}
	for _, node in inside do
		members[paths[node]] = true
	end
	local report: Opened = {
		trigger = pathOf(trigger, root),
		landed = if landed then named(paths, landed, root) else nil,
		landedInside = landed ~= nil and paths[landed] ~= nil,
		items = {},
		escapes = {},
		enteredAfter = entered,
		moves = {},
		unreached = {},
		closePresses = 0,
		closed = false,
		returned = false,
		after = nil,
	}
	for _, node in inside do
		table.insert(report.items, paths[node])
	end
	local behind = {}
	for node in before do
		if node.Parent ~= trigger.Parent then
			behind[pathOf(node, root)] = true
		end
	end
	local walked = table.clone(inside)
	if not report.landedInside then
		table.insert(walked, trigger)
		paths[trigger] = report.trigger
	end
	local function reopen()
		if keys.onPage and not keys.onPage() and keys.restorePage then
			keys.restorePage()
		end
		local presses = 0
		gather(1)
		while #inside > 0 and presses < 4 do
			live().press({ keys.close }, 20)
			presses += 1
			gather(1)
		end
		GuiService.SelectedObject = trigger
		settle(root)
		live().press({ keys.open }, 2)
		gather(4, true)
	end
	local moves = focus.walk(root, walked, paths, keys.moves, nil, reopen, nil, keys.onPage)
	if keys.up then
		local timeout = keys.up
		local up: { [string]: string? } = {}
		live().signal("focus-upstream", function()
			up = focus.walkUp(root, walked, paths, timeout, nil, reopen)
		end)
		for path, target in up do
			moves[path] = moves[path] or {}
			moves[path].DPadUp = target
		end
	end
	for from, row in moves do
		for key, target in row do
			if target and behind[target] and from ~= report.trigger then
				table.insert(report.escapes, `{from} {key} -> {target}`)
			end
		end
	end
	report.moves = moves
	local start = if report.landedInside and report.landed then report.landed else report.trigger
	local reached, queue, head = { [start] = true }, { start }, 1
	while queue[head] do
		local destinations: { [string]: string? } = moves[queue[head]] or {}
		for _, target in destinations do
			if target and members[target] and not reached[target] then
				reached[target] = true
				table.insert(queue, target)
			end
		end
		head += 1
	end
	for _, path in report.items do
		if not reached[path] then
			table.insert(report.unreached, path)
		end
	end
	local closeFrom = if keys.closeFrom == "trigger"
			or not report.landedInside
			or report.landed == nil
		then trigger
		else current(root)[report.landed]
	if closeFrom and closeFrom.Parent then
		GuiService.SelectedObject = closeFrom
		settle(root)
	end
	local function open(): number
		local count = 0
		for _, node in inside do
			if node:IsDescendantOf(root) and node.Selectable and shown(node) then
				count += 1
			end
		end
		return count
	end
	while open() > 0 and report.closePresses < 4 do
		live().press({ keys.close }, 20)
		settle(root)
		report.closePresses += 1
	end
	local after = GuiService.SelectedObject
	local still = open()
	report.closed = still == 0 and report.closePresses > 0
	report.returned = after == trigger
	report.after = if after then pathOf(after, root) else nil
	return report
end

return focus
