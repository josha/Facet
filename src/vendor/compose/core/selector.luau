--!strict

local Active = require "./ownership/active"
local Owner = require "./ownership/owner"
local Diagnostics = require "./diagnostics"
local Dynamic = require "./dynamic"
local Graph = require "./reactive/graph"
local Nodes = require "./reactive/node"
local Types = require "./reactive/types"
type Projection = Types.NodeData<boolean> & Types.ReadOnlyValue<boolean>

local PROJECTION = {}
PROJECTION.__index = PROJECTION

function PROJECTION.peek<T>(self: Types.Cache<T>): T
	local node: Types.Node = self
	local refresh = node.refresh
	if refresh ~= nil then
		refresh(node)
	end
	return Nodes.readCached(self)
end

Nodes.adopt(PROJECTION)

local function selector<K>(source: Types.ReadOnlyValue<K>): (K) -> Types.ReadOnlyValue<boolean>
	local owner = Active.current()
	if owner == nil then
		return Diagnostics.raise("selector/no-active-owner", "selector ran with no owner to hold it", {
			contract = "a selector and its projections live exactly as long as their creating owner",
			fix = "create the selector inside a component or Compose.withOwner(owner, ...)",
		})
	end
	local router: Types.Node = { state = Graph.DIRTY, reads = 0, retry = false, released = false }
	local readable: Types.ReadOnlyValue<K>? = source
	local projections: { [K]: Projection } = {}
	local nilProjection: Projection? = nil
	local current: K? = nil
	local failure: unknown = nil
	local failed = false
	local function requireLive()
		if router.released then
			return Diagnostics.raise("reactive/disposed-selector", "a disposed selector cannot be read", {
				contract = "selector disposal permanently releases its source and projections",
				fix = "keep reads within the selector owner's lifetime",
			})
		end
	end
	local function projectionOf(key: K?): Projection?
		return if key == nil then nilProjection else projections[key]
	end
	local function publish(node: Projection?, value: boolean)
		if node ~= nil and node.value ~= value then
			node.value = value
			node.version = Graph.nextVersion()
			Graph.markStale(node, Graph.DIRTY)
		end
	end
	local function readSource(use: Types.Use): K
		return use(assert(readable))
	end
	local routerMarked = false
	local function markRouterDirty()
		if not routerMarked then
			routerMarked = true
			Graph.markRouterDirty()
		end
	end
	local function markRouterClean()
		if routerMarked then
			routerMarked = false
			Graph.markRouterClean()
		end
	end
	local function update()
		requireLive()
		if router.state == Graph.CLEAN then
			return
		end
		router.state = Graph.CLEAN
		local ok, incoming = pcall(Graph.evaluate, router, readSource, Graph.use)
		if not ok then
			failure, failed = incoming, true
			router.state = Graph.CLEAN
			router.retry = true
			markRouterDirty()
			for _, node in projections do
				Graph.markStale(node, Graph.DIRTY)
			end
			if nilProjection then
				Graph.markStale(nilProjection, Graph.DIRTY)
			end
			return
		end
		local recovering = failed
		if router.released then
			markRouterClean()
			return
		end
		failure, failed = nil, false
		markRouterClean()
		local previous = current
		current = incoming
		publish(projectionOf(previous), rawequal(previous, current))
		publish(projectionOf(current), true)
		if recovering then
			for _, node in projections do
				Graph.markStale(node, Graph.DIRTY)
			end
			if nilProjection then
				Graph.markStale(nilProjection, Graph.DIRTY)
			end
		end
	end
	router.onStale = markRouterDirty
	router.invalidate = update
	local release = Owner.own(owner, function()
		markRouterClean()
		Graph.release(router)
		table.clear(projections)
		readable = nil
		nilProjection = nil
		current = nil
		failure = nil
	end)
	local function refreshProjection(_node: Types.Node)
		update()
		if failed then
			error(failure, 0)
		end
	end
	update()
	if failed then
		local initialFailure = failure
		release()
		error(initialFailure, 0)
	end
	return function(key: K): Types.ReadOnlyValue<boolean>
		requireLive()
		local existing = projectionOf(key)
		if existing ~= nil then
			return existing
		end
		local node: Types.NodeData<boolean> = {
			version = Graph.nextVersion(),
			value = nil,
			cache = nil,
			refresh = refreshProjection,
		}
		Dynamic.cache(node, rawequal(current, key))
		local value = setmetatable(node, PROJECTION)
		if key == nil then
			nilProjection = value
		else
			projections[key] = value
		end
		return value
	end
end

return selector
