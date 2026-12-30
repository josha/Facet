--!strict
local storage = game:GetService("ReplicatedStorage")
local focus = {}
local loadLive: (Instance) -> LiveModule = require

export type BoundaryBudget = (unknown, unknown, unknown, unknown) -> number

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

return {
	adopt = focus.adopt,
	atlas = focus.atlas,
	builders = builders,
	current = current,
	lint = focus.lint,
	live = live,
	named = named,
	order = order,
	pathOf = pathOf,
	paths = focus.paths,
	rest = focus.rest,
	same = same,
	scene = focus.scene,
	scrollOffsets = scrollOffsets,
	settle = settle,
	shown = shown,
	signature = signature,
	stops = focus.stops,
}
