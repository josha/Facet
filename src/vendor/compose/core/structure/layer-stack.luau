--!strict

local CoreTypes = require "../types"
local Active = require "../ownership/active"
local Owners = require "../ownership/owner"
local Children = require "../runtime/children"
local Diagnostics = require "../diagnostics"
local Host = require "../host"
local Support = require "./support"
local Types = require "../reactive/types"
local cellModule = require "../reactive/cell"
local retain = require "../collection/retain"

export type Retention = CoreTypes.LayerStackRetention

export type State = CoreTypes.LayerStackState

export type Options<V, K> = CoreTypes.LayerStackOptions<V, K>

type Phase = CoreTypes.PresencePhase

type Exiting = CoreTypes.Exiting

type Leaving<V> = { value: V, state: State, stop: (() -> ())? }

local KNOWN_FIELDS: { [string]: true } = {
	exit = true,
	from = true,
	key = true,
	render = true,
	retention = true,
}

local STILL: Phase = { exiting = cellModule.cell(false) }

local identity = require("../reactive/graph").identityKey

local function sameState(a: State, b: State): boolean
	return a.index == b.index and a.depthFromTop == b.depthFromTop and a.top == b.top and a.covered == b.covered
end

local function exitFailure(detail: string): string
	return Diagnostics.format("structure/exit-failed", "a LayerStack exit raised instead of returning", {
		detail = detail,
		contract = "exit starts the departure and returns something with a completed readable",
		fix = "return a timeline, or omit exit to remove layers immediately",
	})
end

local function notCompletable(running: unknown): string
	return Diagnostics.format("structure/exit-not-completable", "a LayerStack exit returned nothing that completes", {
		actual = Diagnostics.describe(running),
		expected = "a table with a `completed` readable, such as a timeline",
	})
end

local function layerStack<V, K>(options: Options<V, K>): Children.Directive
	local settings = Support.optionsOf(options, "LayerStack", "from = ..., key = ..., render = ...")
	Support.noUnknownFields(settings, "LayerStack", KNOWN_FIELDS)
	local source: Types.Body<{ V }> = Support.sourceOf(settings.from, "LayerStack", "from")
	local render = Support.builderOf(settings.render, "LayerStack", "render")
	local keyOf: (value: V, index: number) -> K = if settings.key == nil
		then identity
		else Support.builderOf(settings.key, "LayerStack", "key")
	local retention: Retention = settings.retention or "all"
	if retention ~= "all" and retention ~= "top" then
		return Diagnostics.raise(
			"layer-stack/unknown-retention",
			"LayerStack was given a retention policy it does not have",
			{
				actual = Diagnostics.describe(retention),
				expected = '"all" or "top"',
			}
		)
	end
	local exit: ((nodes: { Host.Node }, key: K) -> Exiting)? = if settings.exit == nil
		then nil
		else Support.builderOf(settings.exit, "LayerStack", "exit")

	if exit == nil then
		local function select(_use: Types.Use, list: { V }): retain.Selection<V, State, K>
			local total = #list
			local first = if retention == "top" then math.max(1, total) else 1
			local values: { V } = {}
			local keys: { K } = {}
			local states: { State } = {}
			for index = first, total do
				local at = #values + 1
				values[at] = list[index]
				keys[at] = keyOf(list[index], index)
				states[at] = {
					index = index,
					depthFromTop = total - index,
					top = index == total,
					covered = index < total,
				}
			end
			return { values = values, keys = keys, states = states }
		end

		return retain {
			primitive = "LayerStack",
			source = source,
			key = keyOf,
			select = select,
			render = function(value: Types.ReadOnlyValue<V>, state: Types.ReadOnlyValue<State>, key: K): Host.Node
				return render(value, state, key, STILL)
			end,
			equals = sameState,
		}
	end
	local start: (nodes: { Host.Node }, key: K) -> Exiting = exit

	return function(mountPoint: Children.MountPoint)
		local owner = Support.ownerFor "LayerStack"
		Support.mountPointOf(mountPoint, "LayerStack")
		local empty: retain.Selection<V, State, K> = { values = {}, keys = {}, states = {} }
		local selection = cellModule.cell(empty)
		local finished = cellModule.cell(0)
		local leaving: { [K]: Leaving<V> } = {}
		local departed: { [K]: true } = {}
		local lastOrder: { K } = {}
		local lastValue: { [K]: V } = {}
		local lastState: { [K]: State } = {}
		local nodes: { [K]: Host.Node } = {}
		local phases: { [K]: Types.Value<boolean> } = {}

		local function forget(key: K)
			local entry = leaving[key]
			leaving[key] = nil
			local stop = if entry ~= nil then entry.stop else nil
			if stop ~= nil then
				stop()
			end
		end

		Owners.own(owner, function()
			for key in leaving do
				forget(key)
			end
		end)

		Owners.watch(owner, function(use)
			use(finished)
			local list = source(use)
			local total = #list
			local present: { [K]: boolean } = {}
			local liveKeys: { K } = {}
			for index, value in list do
				local key = keyOf(value, index)
				liveKeys[index] = key
				present[key] = true
			end
			for key in leaving do
				if present[key] then
					forget(key)
					local phase = phases[key]
					if phase ~= nil then
						phase:set(false)
					end
				end
			end
			local failure: string? = nil
			for _, key in lastOrder do
				local node, phase = nodes[key], phases[key]
				if present[key] or leaving[key] ~= nil or departed[key] or node == nil or phase == nil then
					continue
				end
				phase:set(true)
				local ok, running = pcall(Active.withOwner, owner, function(): Exiting
					return start({ node }, key)
				end)
				if not ok then
					phase:set(false)
					failure = failure or exitFailure(tostring(running))
					continue
				end
				if type(running) ~= "table" or running.completed == nil then
					phase:set(false)
					failure = failure or notCompletable(running)
					continue
				end
				if running.completed:peek() then
					continue
				end
				local entry: Leaving<V> = { value = lastValue[key], state = lastState[key], stop = nil }
				leaving[key] = entry
				entry.stop = Owners.watch(owner, function(watchUse)
					if watchUse(running.completed) and leaving[key] == entry then
						forget(key)
						departed[key] = true
						finished:set(finished:peek() + 1)
					end
				end)
			end
			table.clear(departed)

			local order: { K } = table.clone(liveKeys)
			for at, key in lastOrder do
				if leaving[key] == nil then
					continue
				end
				local position = 1
				for back = at - 1, 1, -1 do
					local found = table.find(order, lastOrder[back])
					if found ~= nil then
						position = found + 1
						break
					end
				end
				table.insert(order, position, key)
			end

			local first = if retention == "top" then math.max(1, total) else 1
			local over: { [K]: number } = {}
			local live = 0
			for at = #order, 1, -1 do
				over[order[at]] = live
				if leaving[order[at]] == nil then
					live += 1
				end
			end
			local values: { V } = {}
			local keys: { K } = {}
			local states: { State } = {}
			local nextValue: { [K]: V } = {}
			local nextState: { [K]: State } = {}
			local liveAt = 0
			for _, key in order do
				local entry = leaving[key]
				local value: V
				local state: State
				local mounted: boolean
				if entry ~= nil then
					value = entry.value
					state =
						{ index = entry.state.index, depthFromTop = over[key], top = false, covered = over[key] > 0 }
					mounted = true
				else
					liveAt += 1
					value = list[liveAt]
					state = {
						index = liveAt,
						depthFromTop = total - liveAt,
						top = liveAt == total,
						covered = liveAt < total,
					}
					mounted = liveAt >= first
				end
				nextValue[key] = value
				nextState[key] = state
				if mounted then
					local at = #values + 1
					values[at] = value
					keys[at] = key
					states[at] = state
				end
			end
			lastOrder, lastValue, lastState = order, nextValue, nextState
			selection:set { values = values, keys = keys, states = states }
			if failure ~= nil then
				error(failure, 0)
			end
		end)

		local function select(use: Types.Use, _list: { V }): retain.Selection<V, State, K>
			return use(selection)
		end

		retain {
			primitive = "LayerStack",
			source = function(use: Types.Use): { V }
				return use(selection).values
			end,
			key = keyOf,
			select = select,
			render = function(value: Types.ReadOnlyValue<V>, state: Types.ReadOnlyValue<State>, key: K): Host.Node
				local exiting = cellModule.cell(leaving[key] ~= nil)
				phases[key] = exiting
				local node = render(value, state, key, { exiting = exiting })
				nodes[key] = node
				Active.own(function()
					if phases[key] == exiting then
						phases[key] = nil
						nodes[key] = nil
					end
				end, "LayerStack")
				return node
			end,
			equals = sameState,
		}(mountPoint)
	end
end

return layerStack
