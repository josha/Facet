--!strict
--!native

local Evaluation = require "./evaluation"
local stats = Evaluation.stats
local evaluationCache = Evaluation.cache
local Types = require "./types"
local statsOn = stats.state
local runningThread = coroutine.running

type Node = Types.Node
export type Reactor = Types.Reactor

local MAX_RUNS_PER_DRAIN = 1_000_000

local function traceback(message: unknown): string
	return debug.traceback(tostring(message), 2)
end

local function describeErrors(errors: { string }): string
	if #errors == 1 then
		return errors[1]
	end
	local parts = { ("Compose: %d errors while running watches:"):format(#errors) }
	for index, message in errors do
		table.insert(parts, ("  [%d] %s"):format(index, message))
	end
	return table.concat(parts, "\n")
end

local function create(): Reactor
	return { queue = {}, count = 0, cursor = 0, batching = false, errors = nil, abandoned = false }
end

local touched: { Reactor } = {}
local touchedCount = 0

local function touch(reactor: Reactor)
	for index = 1, touchedCount do
		if touched[index] == reactor then
			return
		end
	end
	touchedCount += 1
	touched[touchedCount] = reactor
end

local function enqueue(node: Node)
	local reactor = node.reactor
	if reactor == nil then
		return
	end
	if node.queued then
		if statsOn.enabled then
			stats.bump "watchSchedulesCoalesced"
			statsOn.recorder.schedule(node, true)
		end
		return
	end
	node.queued = true
	local count = reactor.count + 1
	reactor.count = count
	reactor.queue[count] = node
	if statsOn.enabled then
		stats.bump "watchSchedules"
		statsOn.recorder.schedule(node, false)
	end
	if not reactor.batching then
		touch(reactor)
	end
end

local function rearm(node: Node)
	if node.released or node.state == 3 then
		return
	end
	if node.state == nil then
		local producer = node[1]
		if producer ~= nil and producer.refresh ~= nil then
			rearm(producer)
		end
		return
	end
	node.state = 3
	local kind = node.kind
	if kind == 1 or kind == 2 then
		local version = node.version
		if version ~= nil and version >= 0 then
			node.version = -1 - version
		end
	end
	local deps = node.deps
	if deps == nil then
		local producer = node[1]
		if producer ~= nil and producer.refresh ~= nil then
			rearm(producer)
		end
		return
	end
	local count = node.depCount or 0
	for index = 1, count do
		local producer = deps[index]
		if producer ~= nil and producer.refresh ~= nil then
			rearm(producer)
		end
	end
end

local function fail(reactor: Reactor, message: string)
	local errors = reactor.errors or {}
	reactor.errors = errors
	table.insert(errors, message)
end

local function runRest(reactor: Reactor): unknown
	local queue = reactor.queue
	while reactor.cursor < reactor.count do
		local limit = math.min(reactor.count, MAX_RUNS_PER_DRAIN)
		while reactor.cursor < limit do
			local cursor = reactor.cursor + 1
			reactor.cursor = cursor
			local node = queue[cursor]
			node.queued = false
			local run = node.run
			if run then
				run(node)
			end
		end
		if reactor.cursor >= MAX_RUNS_PER_DRAIN then
			fail(
				reactor,
				(
					"Compose: watch cascade did not settle after %d runs. A watch is very likely "
					.. "writing to a cell it also reads; break the loop, or write inside a batch "
					.. "that ends."
				):format(MAX_RUNS_PER_DRAIN)
			)
			reactor.abandoned = true
			return nil
		end
	end
	return nil
end

local function runInRest(reactor: Reactor): unknown
	local queue = reactor.queue
	local running = runningThread()
	local cached = if running == evaluationCache.thread then evaluationCache.frame else nil
	local frame: Evaluation.Evaluation = if cached ~= nil then cached else Evaluation.frame()
	local previousConsumer, previousOrder, previousReads = frame.consumer, frame.order, frame.reads
	if previousOrder == 0 then
		evaluationCache.active += 1
	end
	local order = evaluationCache.order + 1
	evaluationCache.order = order
	frame.consumer = nil
	frame.order = order
	frame.reads = nil
	evaluationCache.consumer = nil
	while reactor.cursor < reactor.count do
		local limit = math.min(reactor.count, MAX_RUNS_PER_DRAIN)
		while reactor.cursor < limit do
			local cursor = reactor.cursor + 1
			reactor.cursor = cursor
			local node = queue[cursor]
			node.queued = false
			local runIn = node.runIn
			if runIn ~= nil then
				runIn(node, frame)
			else
				if not node.listenerGroup then
					frame.consumer = previousConsumer
					if evaluationCache.frame == frame then
						evaluationCache.consumer = previousConsumer
					end
				end
				local run = node.run
				if run then
					run(node)
				end
			end
		end
		if reactor.cursor >= MAX_RUNS_PER_DRAIN then
			fail(
				reactor,
				(
					"Compose: watch cascade did not settle after %d runs. A watch is very likely "
					.. "writing to a cell it also reads; break the loop, or write inside a batch "
					.. "that ends."
				):format(MAX_RUNS_PER_DRAIN)
			)
			reactor.abandoned = true
			break
		end
	end
	frame.consumer = previousConsumer
	frame.order = previousOrder
	frame.reads = previousReads
	local restored = if previousOrder > 0 then previousConsumer else nil
	if evaluationCache.frame == frame then
		evaluationCache.consumer = restored
	else
		evaluationCache.thread = running
		evaluationCache.frame = frame
		evaluationCache.consumer = restored
	end
	if previousOrder == 0 then
		evaluationCache.active -= 1
	end
	return nil
end

local function drain(reactor: Reactor): { string }?
	reactor.errors = nil
	reactor.abandoned = false
	if reactor.count == 0 and not statsOn.enabled then
		reactor.cursor = 0
		return nil
	end
	local openedAt = if statsOn.enabled then statsOn.recorder.nowOrNil() else nil

	local consumer: Types.Node?, at: number, reads: number?
	if evaluationCache.active == 0 then
		at = 0
	else
		local cached = evaluationCache.frame
		if cached ~= nil and evaluationCache.thread == runningThread() then
			consumer, at, reads = cached.consumer, cached.order, cached.reads
		else
			consumer, at, reads = Evaluation.snapshot()
		end
	end
	local only = if reactor.count == 1 and reactor.cursor == 0 then reactor.queue[1] else nil
	local producer = if only ~= nil then only[1] else nil
	local listener = if only ~= nil then only.listener else nil
	if
		only ~= nil
		and producer ~= nil
		and listener ~= nil
		and producer.refresh == nil
		and producer.first == only
		and only[4] == nil
		and (only.version or 0) >= 0
		and not statsOn.enabled
	then
		reactor.cursor = 1
		only.queued = false
		if only.version ~= producer.version then
			only.version = producer.version
			local ok: boolean
			local failure: unknown
			local write = only.write
			if write ~= nil and only.subject ~= nil and only.fastKey ~= nil then
				ok, failure = xpcall(write, traceback, only.subject, only.fastKey, producer.value)
			elseif only.subject ~= nil then
				ok, failure = xpcall(listener, traceback, producer.value, only)
			else
				ok, failure = xpcall(listener, traceback, producer.value)
			end
			if not ok then
				Evaluation.leave(consumer, at, reads)
				fail(reactor, tostring(failure))
			end
		end
	end
	while not reactor.abandoned and reactor.cursor < reactor.count do
		local first = reactor.queue[reactor.cursor + 1]
		local run = if first ~= nil and first.runIn ~= nil then runInRest else runRest
		local ok, failure = xpcall(run, traceback, reactor)
		if not ok then
			Evaluation.leave(consumer, at, reads)
			fail(reactor, tostring(failure))
		end
	end

	local cursor = reactor.cursor
	if statsOn.enabled then
		stats.bump("continuationPasses", cursor)
		if openedAt ~= nil then
			local closedAt = statsOn.recorder.nowOrNil()
			statsOn.recorder.drain(cursor, if closedAt ~= nil then closedAt - openedAt else 0)
		end
	end

	local queue = reactor.queue
	local count = reactor.count
	if reactor.abandoned then
		local resume = statsOn.resume
		if resume ~= nil then
			resume()
		end
		for index = cursor + 1, count do
			rearm(queue[index])
		end
		for index = count, 1, -1 do
			queue[index].queued = false
			queue[index] = nil
		end
		if count > 2048 then
			reactor.queue = {}
		end
	else
		if count <= 16 then
			for index = 1, count do
				queue[index] = nil
			end
		elseif count <= 2048 then
			table.clear(queue)
		else
			reactor.queue = {}
		end
	end
	reactor.count = 0
	reactor.cursor = 0
	return reactor.errors
end

local function finishBatch<T...>(reactor: Reactor, ok: boolean, ...: T...): T...
	local errors = drain(reactor)
	reactor.batching = false
	if not ok then
		error(select(1, ...), 0)
	end
	if errors ~= nil then
		error(describeErrors(errors), 0)
	end
	return ...
end

local function batch<T...>(reactor: Reactor, body: () -> T...): T...
	if reactor.batching then
		return body()
	end
	reactor.batching = true
	if statsOn.enabled then
		stats.bump "drains"
	end
	return finishBatch(reactor, xpcall(body, traceback))
end

local function batchMethod(reactor: Reactor): <T...>(self: unknown, body: () -> T...) -> T...
	return function<T...>(_self: unknown, body: () -> T...): T...
		if reactor.batching then
			return body()
		end
		reactor.batching = true
		if statsOn.enabled then
			stats.bump "drains"
		end
		return finishBatch(reactor, xpcall(body, traceback))
	end
end

local function settle(reactor: Reactor)
	if reactor.batching or reactor.count == 0 then
		return
	end
	reactor.batching = true
	if statsOn.enabled then
		stats.bump "drains"
	end
	local errors = drain(reactor)
	reactor.batching = false
	if errors ~= nil then
		error(describeErrors(errors), 0)
	end
end

local function settleTouched()
	if touchedCount == 0 then
		return
	end
	local count = touchedCount
	touchedCount = 0

	if count == 1 then
		local only = touched[1]
		touched[1] = nil
		settle(only)
		return
	end

	local pending = touched
	touched = {}
	local errors: { string } = {}
	for index = 1, count do
		local reactor = pending[index]
		pending[index] = nil
		local ok, err: unknown = pcall(settle, reactor)
		if not ok then
			table.insert(errors, tostring(err))
		end
	end
	if #errors == 0 then
		return
	end
	if #errors == 1 then
		error(errors[1], 0)
	end
	local parts = { ("Compose: %d scheduling domains failed while settling one write:"):format(#errors) }
	for index, message in errors do
		table.insert(parts, ("  [%d] %s"):format(index, message))
	end
	error(table.concat(parts, "\n"), 0)
end

local function runNow(node: Node)
	local reactor = node.reactor
	local run = node.run
	if reactor == nil or run == nil then
		return
	end
	if reactor.batching or reactor.count > 0 then
		if not node.queued then
			node.queued = true
			local count = reactor.count + 1
			reactor.count = count
			reactor.queue[count] = node
		end
		return
	end
	reactor.batching = true
	local listener = node.listener
	local producer = node[1]
	local direct = listener ~= nil
		and producer ~= nil
		and producer.refresh == nil
		and producer.first == node
		and rawget(node, 4) == nil
		and not statsOn.enabled
	local consumer: Node? = nil
	local at = 0
	local reads: number? = nil
	local ok: boolean
	local failure: unknown
	if direct and listener ~= nil and producer ~= nil then
		node.version = producer.version
		local value = producer.value
		local write = node.write
		if write ~= nil and node.subject ~= nil and node.fastKey ~= nil then
			ok, failure = xpcall(write, traceback, node.subject, node.fastKey, value)
		elseif node.subject ~= nil then
			ok, failure = xpcall(listener, traceback, value, node)
		else
			ok, failure = xpcall(listener, traceback, value)
		end
	else
		consumer, at, reads = Evaluation.snapshot()
		ok, failure = xpcall(run, traceback, node)
	end
	if not ok and not direct then
		Evaluation.leave(consumer, at, reads)
	end
	local errors: { string }? = nil
	if reactor.count > 0 then
		errors = drain(reactor)
	end
	reactor.batching = false
	if not ok then
		if errors == nil then
			errors = { tostring(failure) }
		else
			table.insert(errors, 1, tostring(failure))
		end
	end
	if errors ~= nil then
		error(describeErrors(errors), 0)
	end
end

local function pending(reactor: Reactor): number
	return reactor.count - reactor.cursor
end

return {
	create = create,
	enqueue = enqueue,
	runNow = runNow,
	batch = batch,
	batchMethod = batchMethod,
	settle = settle,
	settleTouched = settleTouched,
	pending = pending,
}
