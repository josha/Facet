--!strict
local ComposeTypes = require("../vendor/compose/src/core")

type Runtime = ComposeTypes.Runtime
type Hold = { want: boolean, own: number, stop: () -> () }
type Batch = { probe: Instance?, roots: { GuiObject }, opens: { () -> () }, frames: number }
type Screen = { runtime: Runtime, root: Instance, batches: { Batch }, stop: (() -> ())? }

local TAG = "facet-first-frame"
local STYLED = 0.5
local LIMIT = 6

local function weak<K, V>(made: { [K]: V })
	setmetatable(made, { __mode = "k" })
end

local holds: { [Instance]: Hold } = {}
local opening: { [Instance]: boolean } = {}
local leaving: { [Instance]: boolean } = {}
local screens: { [Instance]: Screen } = {}
local arrivals: { [Instance]: () -> boolean } = {}
weak(holds)
weak(opening)
weak(leaving)
weak(screens)
weak(arrivals)

local function held(node: Instance?): boolean
	local at = node
	while at ~= nil do
		if holds[at] ~= nil or opening[at] == true then
			return true
		end
		at = at.Parent
	end
	return false
end

local function styled(screen: Screen, batch: Batch): boolean
	local probe = batch.probe
	local observation = screen.runtime.host.observation
	local read = observation and observation.readStyledProperty
	if probe == nil or read == nil then
		return true
	end
	return read(probe, "BackgroundTransparency") == STYLED
end

local function reveal(root: GuiObject)
	local hold = holds[root]
	if hold == nil then
		return
	end
	holds[root] = nil
	hold.stop()
	if hold.want and not root.Visible then
		root.Visible = true
	end
end

local function finish(screen: Screen, batch: Batch)
	for _, root in batch.roots do
		reveal(root)
	end
	local probe = batch.probe
	batch.probe = nil
	if probe ~= nil then
		screen.runtime.host.render.destroyNode(probe)
	end
	for _, open in batch.opens do
		open()
	end
end

local function tick(screen: Screen)
	local batches = screen.batches
	local index = 1
	while index <= #batches do
		local batch = batches[index]
		batch.frames += 1
		if styled(screen, batch) or batch.frames >= LIMIT then
			table.remove(batches, index)
			finish(screen, batch)
		else
			index += 1
		end
	end
	if #batches == 0 then
		local stop = screen.stop
		screen.stop = nil
		if stop then
			stop()
		end
	end
end

local function batchOf(screen: Screen): Batch
	local batches = screen.batches
	local last = batches[#batches]
	if last ~= nil and not styled(screen, last) then
		return last
	end
	local host = screen.runtime.host
	local made = host.render.createNode("Frame")
	assert(typeof(made) == "Instance" and made:IsA("Frame"), "Facet first frame needs a Frame")
	local probe = made
	probe.Name = "FacetFirstFrame"
	probe.Visible = false
	probe:AddTag(TAG)
	local batch: Batch = { probe = probe, roots = {}, opens = {}, frames = 0 }
	table.insert(batches, batch)
	probe.Parent = screen.root
	if screen.stop == nil then
		screen.stop = assert(host.frames).onFrame(function()
			tick(screen)
		end)
	end
	return batch
end

local function hold(screen: Screen, root: GuiObject)
	if screen.runtime.host.frames == nil then
		return
	end
	local entry: Hold = { want = true, own = 1, stop = function() end }
	holds[root] = entry
	local observation = screen.runtime.host.observation
	if observation ~= nil then
		entry.stop = observation.observeProperty(root, "Visible", function()
			if holds[root] ~= entry then
				return
			end
			if root.Visible then
				entry.want = true
				entry.own += 1
				root.Visible = false
			elseif entry.own > 0 then
				entry.own -= 1
			else
				entry.want = false
			end
		end)
	end
	root.Visible = false
	local batch = batchOf(screen)
	if holds[root] == entry then
		table.insert(batch.roots, root)
	end
end

local function admit(screen: Screen, node: Instance)
	local moved = leaving[node] == true
	leaving[node] = nil
	if moved then
		return
	end
	if not node:IsA("GuiObject") then
		return
	end
	local gui = node
	if not gui.Visible or gui:HasTag(TAG) or gui:GetAttribute("FacetCollectionRow") ~= nil then
		return
	end
	if held(gui.Parent) then
		return
	end
	local at: Instance? = gui.Parent
	while at ~= nil and at ~= screen.root do
		local arrive = arrivals[at]
		if arrive ~= nil and arrive() then
			return
		end
		at = at.Parent
	end
	hold(screen, gui)
end

local function screenFor(runtime: Runtime, root: Instance): Screen
	local known = screens[root]
	if known ~= nil then
		return known
	end
	local made: Screen = { runtime = runtime, root = root, batches = {} }
	screens[root] = made
	return made
end

local function watch(runtime: Runtime, root: Instance): () -> ()
	local screen = screenFor(runtime, root)
	local added = runtime.host.events
	assert(added ~= nil, "Facet first frame needs host events")
	local stopAdded = added.connectEvent(root, "DescendantAdded", function(node: Instance)
		admit(screen, node)
	end)
	local stopRemoving = added.connectEvent(root, "DescendantRemoving", function(node: Instance)
		leaving[node] = true
	end)
	return function()
		stopAdded()
		stopRemoving()
		local stop = screen.stop
		screen.stop = nil
		if stop then
			stop()
		end
		local batches = screen.batches
		screen.batches = {}
		for _, batch in batches do
			finish(screen, batch)
		end
		screens[root] = nil
	end
end

local function mounted(runtime: Runtime, root: Instance)
	local screen = screenFor(runtime, root)
	for _, child in root:GetChildren() do
		if child:IsA("GuiObject") and child.Visible and not held(child) then
			hold(screen, child)
		end
	end
end

local function open(runtime: Runtime, node: GuiObject, done: () -> ()): boolean
	local root = node:FindFirstAncestorWhichIsA("LayerCollector")
	local screen = if root ~= nil then screens[root] else nil
	if screen == nil or runtime.host.frames == nil or opening[node] == true or held(node.Parent) then
		return false
	end
	opening[node] = true
	for inner in holds do
		if inner:IsA("GuiObject") and inner:IsDescendantOf(node) then
			reveal(inner)
		end
	end
	local batch = batchOf(screen)
	table.insert(batch.opens, function()
		opening[node] = nil
		done()
	end)
	return true
end

local function holding(target: Instance?): boolean
	return held(target)
end

local function arrival(node: Instance, arrive: (() -> boolean)?)
	arrivals[node] = arrive
end

return table.freeze({
	TAG = TAG,
	STYLED = STYLED,
	LIMIT = LIMIT,
	watch = watch,
	mounted = mounted,
	open = open,
	holding = holding,
	arrival = arrival,
})
