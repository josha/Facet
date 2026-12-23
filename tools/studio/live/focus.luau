--!strict
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")

type BoundaryBudget = (unknown, unknown, unknown, unknown) -> number
local boundaryBudget = (require :: (ModuleScript) -> BoundaryBudget)(
	assert(script.Parent):WaitForChild("focus_boundary") :: ModuleScript
)

local focus = {}

type LiveModule = {
	press: ({ string }, number?) -> string,
	signal: (string, () -> ()) -> ...unknown,
}
export type View = { [string]: { number } }
export type Stop = {
	path: string,
	rect: { number },
	adjustable: unknown,
	links: { [string]: string },
	chain: { string },
}
export type Container = {
	rect: { number },
	behavior: { [string]: string }?,
	scroll: boolean,
	selectable: boolean,
	entry: string?,
	owner: boolean,
	chain: { string },
}
export type Scene = {
	rectStopIndices: { [string]: { number } }?,
	goneStopIndices: { number }?,
	containerRects: { [string]: { number } }?,
	added: { Stop }?,
}
export type Moves = { [string]: { [string]: string? } }
export type Offsets = { [string]: { [string]: View } }
export type Scenes = { [string]: { [string]: Scene } }
type Trace = { from: string, key: string, attempt: number, value: unknown, afterValue: unknown, target: string? }
export type Atlas = {
	page: string,
	viewport: { number },
	stops: { Stop },
	containers: { [string]: Container },
	moves: { [string]: Moves },
	offsets: { [string]: Offsets },
	scenes: { [string]: Scenes },
	traces: { Trace }?,
	lint: { string }?,
}
export type Opened = {
	trigger: string,
	landed: string?,
	landedInside: boolean,
	items: { string },
	escapes: { string },
	enteredAfter: number,
	moves: Moves,
	unreached: { string },
	closePresses: number,
	closed: boolean,
	returned: boolean,
	after: string?,
}
type Builder = {
	describe: (node: GuiObject, path: string) -> Stop,
	containers: { [string]: GuiObject },
}
local builders: { [Atlas]: Builder } = {}
setmetatable(builders, { __mode = "k" })
local loadLive: (Instance) -> LiveModule = require

local function live(): LiveModule
	return loadLive(storage:WaitForChild("FacetLive"))
end

local function pathOf(node: Instance, root: Instance): string
	local names = {}
	local at: Instance? = node
	while at and at ~= root do
		table.insert(names, 1, at.Name)
		at = at.Parent
	end
	return table.concat(names, "/")
end

local function shown(node: GuiObject): boolean
	local at: Instance? = node
	while at and not at:IsA("LayerCollector") do
		if at:IsA("GuiObject") and (not at.Visible or not at.Interactable) then
			return false
		end
		at = at.Parent
	end
	return at ~= nil and (at :: LayerCollector).Enabled
end

function focus.stops(root: Instance): { GuiObject }
	local out = {}
	for _, node in root:GetDescendants() do
		if node:IsA("GuiObject") and node.Selectable and shown(node) and not node:IsA("ScrollingFrame") then
			local size = node.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				table.insert(out, node)
			end
		end
	end
	return out
end

function focus.lint(root: Instance): { string }
	local bad = {}
	for _, node in root:GetDescendants() do
		if
			node:HasTag("facet-adjustable")
			and node:IsA("GuiObject")
			and node.Interactable
			and node:GetAttribute("disabled") ~= true
		then
			if not node.Selectable then
				table.insert(bad, `{node:GetFullName()} is not a stop`)
			end
			for _, inner in node:GetDescendants() do
				if inner:IsA("GuiObject") and inner.Selectable then
					table.insert(bad, `{inner:GetFullName()} is a stop inside {node.Name}`)
				end
			end
		end
	end
	return bad
end

function focus.paths(root: Instance, stops: { GuiObject }): { [Instance]: string }
	local paths: { [Instance]: string } = {}
	local seen: { [string]: number } = {}
	for _, node in stops do
		local path = pathOf(node, root)
		seen[path] = (seen[path] or 0) + 1
		paths[node] = if seen[path] > 1 then `{path}#{seen[path]}` else path
	end
	return paths
end

local function named(paths: { [Instance]: string }, node: Instance, root: Instance): string
	return paths[node] or pathOf(node, root)
end

local function scrollers(root: Instance): { ScrollingFrame }
	local out = {}
	for _, node in root:GetDescendants() do
		if node:IsA("ScrollingFrame") then
			table.insert(out, node)
		end
	end
	return out
end

function focus.rest(root: Instance)
	for _, scroller in scrollers(root) do
		scroller.CanvasPosition = Vector2.zero
	end
	for _ = 1, 10 do
		task.wait()
	end
end

local function scrollOffsets(root: Instance): { [string]: { number } }
	local offsets = {}
	for _, scroller in scrollers(root) do
		local at = scroller.CanvasPosition
		if at.X ~= 0 or at.Y ~= 0 then
			offsets[pathOf(scroller, root)] = { at.X, at.Y }
		end
	end
	return offsets
end

local function settle(root: Instance): { [string]: { number } }
	local last = ""
	local quiet = os.clock()
	local started = quiet
	while os.clock() - started < 6 do
		task.wait()
		local parts = {}
		local tracked: { [Instance]: boolean } = {}
		for _, stop in focus.stops(root) do
			local at: Instance? = stop
			while at and at ~= root do
				tracked[at] = true
				at = at.Parent
			end
		end
		for _, node in root:GetDescendants() do
			if tracked[node] and node:IsA("GuiObject") then
				local at, size = node.AbsolutePosition, node.AbsoluteSize
				table.insert(
					parts,
					`{node:GetFullName()}:{at.X},{at.Y},{size.X},{size.Y}:{node.Visible}:{node.Selectable}:{node.Interactable}`
				)
				if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
					table.insert(parts, node.Text)
				end
			end
			if tracked[node] and node:IsA("CanvasGroup") then
				table.insert(parts, tostring(node.GroupTransparency))
			end
		end
		local snapshot = table.concat(parts, "|")
		if snapshot ~= last then
			last, quiet = snapshot, os.clock()
		elseif os.clock() - quiet >= 0.2 and os.clock() - started >= 0.3 then
			return scrollOffsets(root)
		end
	end
	error("focus walk did not reach layout rest", 2)
end

focus.settle = settle

function focus.atlas(root: Instance, page: string, stops: { GuiObject }, paths: { [Instance]: string }): Atlas
	local collector = root:FindFirstAncestorWhichIsA("LayerCollector") or root
	assert(collector:IsA("GuiBase2d"), "the focus root is not on screen")
	local view = collector.AbsoluteSize
	local entries: { Stop }, containers: { [string]: Container } = {}, {}
	local containerNodes: { [string]: GuiObject } = {}
	local chainOf: (Instance) -> { string }
	local function register(at: GuiObject): string
		local path = pathOf(at, root)
		if containers[path] == nil then
			containerNodes[path] = at
			local behavior: { [string]: string }? = if at.SelectionGroup
				then {
					Up = at.SelectionBehaviorUp.Name,
					Down = at.SelectionBehaviorDown.Name,
					Left = at.SelectionBehaviorLeft.Name,
					Right = at.SelectionBehaviorRight.Name,
				}
				else nil
			local entry = at:GetAttribute("FacetEntry")
			containers[path] = {
				rect = { at.AbsolutePosition.X, at.AbsolutePosition.Y, at.AbsoluteSize.X, at.AbsoluteSize.Y },
				behavior = behavior,
				scroll = at:IsA("ScrollingFrame"),
				selectable = at:IsA("ScrollingFrame") and at.Selectable and shown(at),
				entry = if type(entry) == "string" then entry else nil,
				owner = at:GetAttribute("FacetSelectionOwner") == true,
				chain = {},
			}
			containers[path].chain = chainOf(at)
		end
		return path
	end
	chainOf = function(node: Instance): { string }
		local chain = {}
		local at: Instance? = node.Parent
		while at and not at:IsA("LayerCollector") do
			if at:IsA("GuiObject") and ((at :: GuiObject).SelectionGroup or at:IsA("ScrollingFrame")) then
				table.insert(chain, register(at :: GuiObject))
			end
			at = at.Parent
		end
		return chain
	end
	local function describe(node: GuiObject, path: string): Stop
		local links: { [string]: string } = {}
		local neighbours: { [string]: GuiObject? } = {
			Up = node.NextSelectionUp,
			Down = node.NextSelectionDown,
			Left = node.NextSelectionLeft,
			Right = node.NextSelectionRight,
		}
		for direction, link in neighbours do
			if link then
				links[direction] = named(paths, link, root)
			end
		end
		return {
			path = path,
			rect = { node.AbsolutePosition.X, node.AbsolutePosition.Y, node.AbsoluteSize.X, node.AbsoluteSize.Y },
			adjustable = if node:HasTag("facet-adjustable") then node:GetAttribute("axis") else nil,
			links = links,
			chain = chainOf(node),
		}
	end
	for _, node in stops do
		table.insert(entries, describe(node, paths[node]))
	end
	for _, scroller in scrollers(root) do
		if scroller.Selectable and shown(scroller) and scroller.AbsoluteSize.X > 0 and scroller.AbsoluteSize.Y > 0 then
			register(scroller)
		end
	end
	local atlas: Atlas = {
		page = page,
		viewport = { view.X, view.Y },
		stops = entries,
		containers = containers,
		moves = {},
		offsets = {},
		scenes = {},
	}
	builders[atlas] = { describe = describe, containers = containerNodes }
	return atlas
end

function focus.adopt(root: Instance, atlas: Atlas)
	local stops = focus.stops(root)
	local fresh = focus.atlas(root, atlas.page, stops, focus.paths(root, stops))
	for path, entry in atlas.containers do
		fresh.containers[path] = entry
	end
	atlas.containers = fresh.containers
	builders[atlas] = builders[fresh]
end

local function differs(node: GuiObject, rect: { number }, x: number, y: number): boolean
	local at, size = node.AbsolutePosition, node.AbsoluteSize
	return math.abs(at.X - x) > 0.5
		or math.abs(at.Y - y) > 0.5
		or math.abs(size.X - rect[3]) > 0.5
		or math.abs(size.Y - rect[4]) > 0.5
end

local function rested(atlas: Atlas, entry: Stop | Container, view: View): (number, number)
	local x, y = entry.rect[1], entry.rect[2]
	for _, path in entry.chain do
		local at = atlas.containers[path].scroll and view[path]
		if at then
			x -= at[1]
			y -= at[2]
		end
	end
	return x, y
end

local function current(root: Instance): ({ [string]: GuiObject }, { [Instance]: string })
	local paths = focus.paths(root, focus.stops(root))
	local byPath: { [string]: GuiObject } = {}
	for node, path in paths do
		byPath[path] = node :: GuiObject
	end
	return byPath, paths
end

local function signature(byPath: { [string]: GuiObject }): { [string]: string }
	local out = {}
	for path, node in byPath do
		local at, size = node.AbsolutePosition, node.AbsoluteSize
		out[path] = `{math.round(at.X)},{math.round(at.Y)},{math.round(size.X)},{math.round(size.Y)}`
	end
	return out
end

local function same(a: { [string]: string }, b: { [string]: string }): boolean
	for path, value in a do
		if b[path] ~= value then
			return false
		end
	end
	for path in b do
		if a[path] == nil then
			return false
		end
	end
	return true
end

function focus.scene(atlas: Atlas, byPath: { [string]: GuiObject }, view: View): Scene?
	local builder = builders[atlas]
	if builder == nil then
		return nil
	end
	local rects: View, gone: { number }, containerRects: View = {}, {}, {}
	local added: { Stop } = {}
	local known: { [string]: boolean } = {}
	for index, entry in atlas.stops do
		known[entry.path] = true
		local node: GuiObject? = byPath[entry.path]
		if node == nil then
			table.insert(gone, index)
		else
			local x, y = rested(atlas, entry, view)
			if differs(node, entry.rect, x, y) then
				rects[tostring(index)] =
					{ node.AbsolutePosition.X, node.AbsolutePosition.Y, node.AbsoluteSize.X, node.AbsoluteSize.Y }
			end
		end
	end
	for path, node in byPath do
		if not known[path] then
			table.insert(added, builder.describe(node, path))
		end
	end
	table.sort(added, function(a: Stop, b: Stop)
		return a.path < b.path
	end)
	for path, entry in atlas.containers do
		local node = builder.containers[path]
		if node and node.Parent ~= nil then
			local x, y = rested(atlas, entry, view)
			if differs(node, entry.rect, x, y) then
				containerRects[path] =
					{ node.AbsolutePosition.X, node.AbsolutePosition.Y, node.AbsoluteSize.X, node.AbsoluteSize.Y }
			end
		end
	end
	if next(rects) == nil and next(containerRects) == nil and #gone == 0 and #added == 0 then
		return nil
	end
	return {
		rectStopIndices = if next(rects) then rects else nil,
		goneStopIndices = if #gone > 0 then gone else nil,
		containerRects = if next(containerRects) then containerRects else nil,
		added = if #added > 0 then added else nil,
	}
end

local function order(stops: { GuiObject }, paths: { [Instance]: string }): { string }
	local out = {}
	for _, node in stops do
		table.insert(out, paths[node])
	end
	return out
end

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
