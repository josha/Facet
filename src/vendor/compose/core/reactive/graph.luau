--!strict
--!native

local Diagnostics = require "../diagnostics"
local Nodes = require "./node"
local Weak = require "../weak"
local Dynamic = require "../dynamic"
local Evaluation = require "./evaluation"
local stats = Evaluation.stats
local evaluationCache = Evaluation.cache
local Reactor = require "./reactor"
local Types = require "./types"
local statsOn = stats.state
local validationState = Evaluation.validation
local runningThread = coroutine.running

type Node = Types.Node
type Dispose = Types.Dispose

local clock = { now = 0 }

local function nextVersion(): number
	local version = clock.now + 1
	clock.now = version
	return version
end

local CLEAN = 0
local CHECK = 1
local DIRTY = 2
local RETRY = 3

local detachers = Nodes.detachers
local nodeOf = Nodes.nodeOf
local identityKey = Nodes.identityKey

local invalidated: { Node } = {}

local observations: { [Node]: (boolean) -> () } = {}
Weak.keys(observations)
local observing = 0

local function observe(producer: Node, callback: ((boolean) -> ())?)
	local existing = observations[producer]
	if callback ~= nil and existing == nil then
		observing += 1
	elseif callback == nil and existing ~= nil then
		observing -= 1
	end
	if callback == nil then
		observations[producer] = nil
	else
		observations[producer] = callback
	end
end

local coalesced: { [Node]: boolean } = {}
Weak.keys(coalesced)

local function resumeSet(producer: Node)
	if producer.coalescing then
		local first = producer.first
		if first ~= nil then
			if first.kind ~= nil then
				first.coalesced = nil
			else
				local consumer = first[2]
				if consumer ~= nil then
					consumer.coalesced = nil
				else
					local version = first.version
					if version ~= nil and version < 0 then
						first.version = -version - 1
					end
				end
			end
		end
		producer.coalescing = nil
		Dynamic.write(producer, "set", nil)
		coalesced[producer] = nil
	end
end

statsOn.resume = function()
	for producer in coalesced do
		resumeSet(producer)
	end
end

local function coalesce(producer: Node, consumer: Node, set: (Node, unknown) -> ())
	if not producer.coalescing then
		producer.coalescing = 1
		Dynamic.write(producer, "set", set)
		if consumer.state == nil then
			consumer.version = -(consumer.version or 0) - 1
		else
			consumer.coalesced = producer
		end
		coalesced[producer] = true
	end
end

local function kindOf(producer: Node): string
	return if producer.state ~= nil and producer.refresh ~= nil then "formula" else "cell"
end

local function promoteFirst(producer: Node, direct: Node): Node
	local promoted: Node = { producer, direct, nil, nil }
	promoted[3] = promoted
	producer.first = promoted
	return promoted
end

local function append(producer: Node, edge: Node)
	local first = producer.first
	if first == nil then
		producer.first = edge
		edge[3] = edge
		if observing > 0 then
			local observed = observations[producer]
			if observed then
				observed(true)
			end
		end
		return
	end
	if producer.coalescing ~= nil then
		resumeSet(producer)
	end
	if first.kind ~= nil then
		first = promoteFirst(producer, first)
	elseif first.listenerGroup and (edge[2] ~= nil or edge.reactor ~= first.reactor) then
		first.listenerGroup = false
	end
	local last = first[3]
	if last ~= nil then
		last[4] = edge
	end
	edge[3] = last
	first[3] = edge
end

local function subscribe(producer: Node, consumer: Node): Node?
	local first = producer.first
	if first == nil and consumer.kind ~= nil then
		producer.first = consumer
		if observing > 0 then
			local observed = observations[producer]
			if observed then
				observed(true)
			end
		end
		return nil
	end
	if first == nil then
		local edge: Node = { producer, consumer, nil, nil }
		edge[3] = edge
		producer.first = edge
		if observing > 0 then
			local observed = observations[producer]
			if observed then
				observed(true)
			end
		end
		return edge
	end
	if producer.coalescing ~= nil then
		resumeSet(producer)
	end
	if first.kind ~= nil then
		first = promoteFirst(producer, first)
	elseif first.listenerGroup then
		first.listenerGroup = false
	end
	local edge: Node = { producer, consumer, nil, nil }
	local last = first[3]
	if last ~= nil then
		last[4] = edge
	end
	edge[3] = last
	first[3] = edge
	return edge
end

local function detach(edge: Node)
	local producer = edge[1]
	if producer == nil then
		return
	end
	resumeSet(producer)
	local first = producer.first
	local previous = edge[3]
	local following = edge[4]
	if edge == first then
		producer.first = following
		if following ~= nil then
			following[3] = previous
			if following[2] == nil then
				following.listenerGroup = edge.listenerGroup == true
			end
		end
	else
		if previous ~= nil then
			previous[4] = following
		end
		if following ~= nil then
			following[3] = previous
		elseif first ~= nil then
			first[3] = previous
		end
	end
	edge[3] = nil
	edge[4] = nil
	if observing > 0 and producer.first == nil then
		local observed = observations[producer]
		if observed then
			observed(false)
		end
	end
end

local function unsubscribe(producer: Node, consumer: Node, edge: Node?)
	if producer.first == consumer then
		resumeSet(producer)
		producer.first = nil
		if observing > 0 then
			local observed = observations[producer]
			if observed then
				observed(false)
			end
		end
		return
	end
	if edge ~= nil then
		detach(edge)
		return
	end
	local current = producer.first
	while current ~= nil do
		if current[2] == consumer then
			detach(current)
			return
		end
		current = current[4]
	end
end

local function trim(consumer: Node, from: number)
	local deps = consumer.deps
	local edges = consumer.edges
	if deps ~= nil then
		local count = consumer.depCount or 0
		if count < from then
			return
		end
		local vers = consumer.vers
		for index = count, from, -1 do
			local producer = deps[index]
			if producer ~= nil then
				unsubscribe(producer, consumer, if edges ~= nil then edges[index] else nil)
				deps[index] = nil
			end
			if vers ~= nil then
				vers[index] = nil
			end
			if edges ~= nil then
				edges[index] = nil
			end
		end
		if from == 1 then
			consumer[1] = nil
			consumer.ver1 = nil
		end
		consumer.depCount = from - 1
	elseif from <= 1 then
		local producer = consumer[1]
		if producer ~= nil then
			unsubscribe(producer, consumer, if edges ~= nil then edges[1] else nil)
			consumer[1] = nil
			consumer.ver1 = nil
			if edges ~= nil then
				edges[1] = nil
			end
		end
	end
end

local function markStale(producer: Node, state: number)
	local source: Node? = producer
	while source ~= nil do
		local from = source
		source = nil
		local edge = from.first
		if edge == nil then
			break
		end
		if edge.kind ~= nil then
			if statsOn.enabled then
				statsOn.recorder.edge(from, kindOf(from), edge)
			end
			local current = edge.state or CLEAN
			local kind = edge.kind
			local retry = current == RETRY
			if current < state or retry then
				edge.state = state
				if kind == 1 or kind == 2 then
					local version = edge.version
					if version ~= nil and version >= 0 then
						edge.version = -1 - version
					end
				end
				if current == CLEAN or retry then
					if kind == 1 then
						source = edge
					elseif kind == 2 then
						local cutoff = edge.cutoff
						if cutoff ~= nil then
							cutoff(edge)
						end
					else
						Reactor.enqueue(edge)
					end
				end
			end
			state = CHECK
			continue
		end
		if statsOn.enabled then
			local kind = kindOf(from)
			local recorded: Node? = edge
			while recorded ~= nil do
				statsOn.recorder.edge(from, kind, recorded[2] or recorded)
				recorded = recorded[4]
			end
		end

		local scheduled: Types.Reactor? = nil
		local grouped: Types.Reactor? = nil
		while edge ~= nil do
			local consumer = edge[2]
			local following = edge[4]
			if consumer == nil then
				local reactor = edge.reactor
				if reactor ~= scheduled then
					scheduled = reactor
					Reactor.enqueue(edge)
				end
			else
				local current = consumer.state or CLEAN
				local kind = consumer.kind
				local retry = current == RETRY
				if current < state or retry then
					consumer.state = state
					if kind == 1 or kind == 2 then
						local version = consumer.version
						if version ~= nil and version >= 0 then
							consumer.version = -1 - version
						end
					end
					if current == CLEAN or retry then
						if kind == 1 then
							if following == nil then
								source = consumer
							else
								markStale(consumer, CHECK)
							end
						elseif kind == 2 then
							local cutoff = consumer.cutoff
							if cutoff ~= nil then
								cutoff(consumer)
							end
						elseif kind == nil then
							local onStale = consumer.onStale
							if onStale ~= nil then
								onStale()
							end
							table.insert(invalidated, consumer)
						elseif state == DIRTY and kind == 4 then
							local reactor = consumer.reactor
							if consumer.deps ~= nil and (consumer.depCount or 0) > 1 then
								Reactor.enqueue(consumer)
							elseif reactor ~= grouped then
								grouped = reactor
								consumer.source = from
								Reactor.enqueue(consumer)
							end
						else
							Reactor.enqueue(consumer)
						end
					end
				end
			end
			edge = following
		end
		state = CHECK
	end
end

local function settleTouched()
	if #invalidated == 0 then
		Reactor.settleTouched()
		return
	end
	local failures: { string } = {}
	while #invalidated > 0 do
		local pending = invalidated
		invalidated = {}
		for _, node in pending do
			local invalidate = node.invalidate
			if invalidate ~= nil and not node.released then
				local ok, failure: unknown = pcall(invalidate, node)
				if not ok then
					table.insert(failures, tostring(failure))
				end
			end
		end
	end
	local ok, failure: unknown = pcall(Reactor.settleTouched)
	if not ok then
		table.insert(failures, tostring(failure))
	end
	if #failures > 0 then
		error(table.concat(failures, "\n"), 0)
	end
end

local function notANode(api: string, candidate: unknown): never
	local actual = Diagnostics.describe(candidate)
	return Diagnostics.raise(
		"reactive/not-a-node",
		("%s was given a %s where a cell or formula was expected"):format(api, actual),
		{
			actual = actual,
			expected = "a cell or a formula",
			contract = ("%s records a dependency on a node the graph owns, and only a cell or a formula is one"):format(
				api
			),
			fix = "a body is called, not read: write source(use) rather than use(source), or wrap it once with Compose.formula(source)",
		}
	)
end

local function noEvaluation()
	return Diagnostics.raise("reactive/no-evaluation", "use() was called outside a reactive body", {
		contract = "use reads a cell or formula and records a dependency, which only means "
			.. "something while a formula, watch, or bound property is evaluating",
		fix = "read it with :peek() outside a reactive body, or move the read inside one",
	})
end

local fastThread: thread? = nil
local fastFrame: Evaluation.Evaluation? = nil
local fastConsumer: Node? = nil
local fastReads: number? = nil
local fastDeps: { Node? }? = nil
local fastVers: { number? }? = nil
local dirtyRouters = 0

local function markRouterDirty()
	dirtyRouters += 1
end

local function markRouterClean()
	dirtyRouters -= 1
end

Evaluation.installFastSync(function(thread: thread?, consumer: Node?, frame: Evaluation.Evaluation?)
	if fastFrame ~= nil and fastFrame ~= frame then
		fastFrame.reads = fastReads
		fastFrame.consumer = fastConsumer
	end
	fastThread = thread
	fastFrame = frame
	fastConsumer = consumer
	fastReads = if frame ~= nil then frame.reads else nil
	fastDeps = if consumer ~= nil then consumer.deps else nil
	fastVers = if consumer ~= nil then consumer.vers else nil
end, function(consumer: Node)
	if fastConsumer == consumer then
		fastReads = nil
	end
end, function(_frame: Evaluation.Evaluation)
	if fastFrame ~= nil then
		fastFrame.reads = fastReads
		fastFrame.consumer = fastConsumer
	end
end)

local function use<T>(value: Types.ReadOnlyValue<T>): T
	local consumer = fastConsumer
	local running = runningThread()
	if consumer ~= nil and fastThread == running then
		local at = fastReads
		if at ~= nil then
			local following = at + 1
			local deps = fastDeps
			if deps ~= nil then
				if deps[following] == value then
					local node: Node = value
					local ver = node.version
					if ver ~= nil and ver >= 0 and dirtyRouters == 0 then
						fastReads = following
						local vers = fastVers
						if vers ~= nil then
							vers[following] = ver
						end
						local cached = value.cache
						if cached ~= nil then
							return cached.value
						end
						return Nodes.readCached(value)
					end
				end
			elseif following == 1 and consumer[1] == value then
				local node: Node = value
				local ver = node.version
				if ver ~= nil and ver >= 0 and dirtyRouters == 0 then
					fastReads = 1
					consumer.ver1 = ver
					local cached = value.cache
					if cached ~= nil then
						return cached.value
					end
					return Nodes.readCached(value)
				end
			end
		end
	end
	local frame = fastFrame
	if frame ~= nil then
		frame.reads = fastReads
		frame.consumer = fastConsumer
	end
	if consumer == nil or frame == nil or fastThread ~= running then
		frame = Evaluation.activeFrame()
		consumer = if frame ~= nil then frame.consumer else nil
	end
	if frame == nil then
		if type(value) ~= "table" or nodeOf(value).version == nil then
			return notANode("use", value)
		end
		noEvaluation()
		return Nodes.readCached(value)
	end
	if consumer == nil then
		if type(value) ~= "table" or nodeOf(value).version == nil then
			return notANode("use", value)
		end
		noEvaluation()
		return Nodes.readCached(value)
	end
	local active: Evaluation.Evaluation = frame
	local currentConsumer: Node = consumer
	local node: Node = value
	local isFast = currentConsumer == fastConsumer and active == fastFrame
	local at = active.reads
	if at == nil then
		if type(value) ~= "table" or node.version == nil then
			return notANode("use", value)
		end
		local ver = node.version
		if (ver ~= nil and ver < 0) or (dirtyRouters > 0 and node.refresh ~= nil) then
			local update = node.refresh
			if update then
				update(node)
			end
		end
		return Nodes.readCached(value)
	end
	local following = at + 1
	local deps = currentConsumer.deps
	local slot: number
	if deps ~= nil then
		if deps[following] == value then
			active.reads = following
			if isFast then
				fastReads = following
			end
			slot = following
		elseif at > 0 and deps[at] == value then
			slot = at
		else
			if type(value) ~= "table" or node.version == nil then
				return notANode("use", value)
			end
			active.reads = following
			if isFast then
				fastReads = following
			end
			trim(currentConsumer, following)
			deps[following] = node
			currentConsumer.depCount = following
			local edge = subscribe(node, currentConsumer)
			if edge ~= nil then
				local edges = currentConsumer.edges
				if edges == nil then
					local fresh: { [number]: Node? } = {}
					edges = fresh
					currentConsumer.edges = fresh
				end
				edges[following] = edge
			end
			slot = following
		end
	elseif following == 1 and currentConsumer[1] == value then
		active.reads = 1
		if isFast then
			fastReads = 1
		end
		slot = 1
	elseif at == 1 and currentConsumer[1] == value then
		slot = 1
	else
		if type(value) ~= "table" or node.version == nil then
			return notANode("use", value)
		end
		active.reads = following
		if isFast then
			fastReads = following
		end
		trim(currentConsumer, following)
		if following == 1 then
			currentConsumer[1] = node
			local edge = subscribe(node, currentConsumer)
			if edge ~= nil then
				local edges = currentConsumer.edges
				if edges == nil then
					local fresh: { [number]: Node? } = {}
					edges = fresh
					currentConsumer.edges = fresh
				end
				edges[1] = edge
			end
		else
			local freshDeps: { Node? } = { currentConsumer[1], node }
			local freshVers: { number? } = { currentConsumer.ver1, nil }
			currentConsumer.deps = freshDeps
			currentConsumer.vers = freshVers
			deps = freshDeps
			if isFast then
				fastDeps = freshDeps
				fastVers = freshVers
			end
			currentConsumer.depCount = 2
			local edge = subscribe(node, currentConsumer)
			if edge ~= nil then
				local edges = currentConsumer.edges
				if edges == nil then
					local fresh: { [number]: Node? } = {}
					edges = fresh
					currentConsumer.edges = fresh
				end
				edges[2] = edge
			end
		end
		slot = following
	end
	local ver = node.version
	if (ver ~= nil and ver < 0) or (dirtyRouters > 0 and node.refresh ~= nil) then
		local update = node.refresh
		if update ~= nil then
			update(node)
		end
	end
	if deps ~= nil then
		local vers = currentConsumer.vers
		if vers ~= nil then
			vers[slot] = node.version
		end
	else
		currentConsumer.ver1 = node.version
	end
	local cached = value.cache
	if cached == nil then
		return Nodes.readCached(value)
	end
	return cached.value
end

local function dependenciesMoved(consumer: Node): boolean
	local deps = consumer.deps
	if deps == nil then
		local producer = consumer[1]
		if producer ~= nil then
			local ver = producer.version
			if (ver ~= nil and ver < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
				local update = producer.refresh
				if update ~= nil then
					update(producer)
				end
			end
			if producer.version ~= consumer.ver1 then
				return true
			end
		end
		return false
	end
	local count = consumer.depCount or 0
	local vers = consumer.vers
	for index = 1, count do
		local producer = deps[index]
		if producer ~= nil then
			local ver = producer.version
			if (ver ~= nil and ver < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
				local update = producer.refresh
				if update ~= nil then
					update(producer)
				end
			end
			if producer.version ~= (if vers ~= nil then vers[index] else nil) then
				return true
			end
		end
	end
	return false
end

local function makeFormulaRefresh(
	defaultEquals: (unknown, unknown) -> boolean,
	compare: (unknown, unknown, unknown) -> boolean,
	disposed: () -> never,
	none: (Types.Use) -> unknown
): (Node) -> ()
	local RELEASED = 4
	local function refresh(self: Node)
		local state = self.state
		if state == RELEASED then
			disposed()
		end
		if state == CLEAN then
			return
		end
		if state == CHECK then
			self.state = RETRY
			local moved = false
			local deps = self.deps
			if deps == nil then
				local producer = self[1]
				if producer ~= nil then
					local ver = producer.version
					if (ver ~= nil and ver < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
						local update = producer.refresh
						if update ~= nil then
							update(producer)
						end
					end
					if producer.version ~= self.ver1 then
						moved = true
					end
				end
			else
				local count = self.depCount or 0
				local vers = self.vers
				for index = 1, count do
					local producer = deps[index]
					if producer ~= nil then
						local ver = producer.version
						if (ver ~= nil and ver < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
							local update = producer.refresh
							if update ~= nil then
								update(producer)
							end
						end
						if producer.version ~= (if vers ~= nil then vers[index] else nil) then
							moved = true
							break
						end
					end
				end
			end
			if not moved then
				if self.state ~= RELEASED then
					self.state = CLEAN
					local ver = self.version
					if ver ~= nil and ver < 0 then
						self.version = -1 - ver
					end
				end
				return
			end
		end

		self.state = if self.state == RELEASED then RELEASED else CLEAN
		local body = self.body or none
		local running = runningThread()
		local current = fastFrame
		local ok: boolean
		local incoming: unknown
		local reads: number
		if current ~= nil and fastThread == running and (fastConsumer == nil or fastConsumer.inherited == nil) then
			local prevOrder = current.order
			local prevConsumer, prevReads, prevDeps, prevVers = fastConsumer, fastReads, fastDeps, fastVers
			if prevOrder == 0 then
				evaluationCache.active += 1
				local order = evaluationCache.order + 1
				evaluationCache.order = order
				current.order = order
			end
			fastConsumer = self
			fastReads = 0
			local selfDeps = self.deps
			fastDeps = selfDeps
			fastVers = if selfDeps ~= nil then self.vers else nil
			if validationState.validating then
				ok, incoming = pcall(Evaluation.call, body, use)
			else
				ok, incoming = pcall(body, use)
			end
			if fastFrame == current then
				reads = fastReads or 0
			else
				reads = current.reads or 0
				current.consumer = prevConsumer
				current.reads = prevReads
			end
			if prevOrder == 0 then
				current.order = 0
				evaluationCache.active -= 1
			end
			fastThread = running
			fastFrame = current
			fastConsumer = prevConsumer
			fastReads = prevReads
			fastDeps = prevDeps
			fastVers = prevVers
		else
			if current ~= nil then
				current.reads = fastReads
				current.consumer = fastConsumer
			end
			local active, previousConsumer, previousOrder, previousReads = Evaluation.enterFrame(self, 0)
			if validationState.validating then
				ok, incoming = pcall(Evaluation.call, body, use)
			else
				ok, incoming = pcall(body, use)
			end
			reads = (if fastFrame == active then fastReads else active.reads) or 0
			Evaluation.leaveFrame(active, previousConsumer, previousOrder, previousReads)
		end
		if not ok then
			self.state = if self.released then RELEASED else RETRY
			error(incoming, 0)
		end
		if (if self.deps ~= nil then (self.depCount or 0) elseif self[1] ~= nil then 1 else 0) > reads then
			trim(self, reads + 1)
		end
		if self.state == RELEASED then
			disposed()
		end
		if statsOn.enabled then
			stats.bump "formulaRecomputations"
			statsOn.recorder.recompute(self)
		end
		local prior = self.value
		local equals = self.equals
		local unchanged: boolean
		if equals == nil then
			unchanged = if validationState.validating
				then Evaluation.call(defaultEquals, prior, incoming)
				else prior == incoming
		else
			local previousCache = self.cache
			unchanged = previousCache ~= nil and Evaluation.call(compare, equals, prior, incoming)
			if previousCache == nil then
				Dynamic.cache(self, incoming)
			end
		end
		if unchanged then
			local ver = self.version
			if ver ~= nil and ver < 0 then
				self.version = -1 - ver
			end
			if statsOn.enabled then
				stats.bump "formulaRecomputationsSuppressed"
				statsOn.recorder.suppressedRecompute(self)
			end
			return
		end
		self.value = incoming
		local version = clock.now + 1
		clock.now = version
		self.version = version
	end
	return refresh
end

local function evaluate<A, T>(consumer: Node, body: (A) -> T, argument: A): T
	if fastFrame ~= nil then
		fastFrame.reads = fastReads
		fastFrame.consumer = fastConsumer
	end
	local current, previousConsumer, previousOrder, previousReads = Evaluation.enterFrame(consumer, 0)
	local ok, result
	if validationState.validating then
		ok, result = pcall(Evaluation.call, body, argument)
	else
		ok, result = pcall(body, argument)
	end
	local reads = (if fastFrame == current then fastReads else current.reads) or 0
	Evaluation.leaveFrame(current, previousConsumer, previousOrder, previousReads)
	if not ok then
		if consumer.run == nil then
			consumer.state = RETRY
		end
		error(result, 0)
	end
	if (if consumer.deps ~= nil then (consumer.depCount or 0) elseif consumer[1] ~= nil then 1 else 0) > reads then
		trim(consumer, reads + 1)
	end
	return result
end

local function runEffect(consumer: Node)
	local producer = consumer.coalesced
	if type(producer) == "table" then
		resumeSet(producer)
	end
	if fastFrame ~= nil then
		fastFrame.reads = fastReads
		fastFrame.consumer = fastConsumer
	end
	local frame, previousConsumer, previousOrder, previousReads = Evaluation.enterFrame(consumer, 0)
	local effect = consumer.effect
	if effect then
		if validationState.validating then
			Evaluation.call(effect, use, consumer)
		else
			effect(use, consumer)
		end
	end
	local reads = (if fastFrame == frame then fastReads else frame.reads) or 0
	Evaluation.leaveFrame(frame, previousConsumer, previousOrder, previousReads)
	if (if consumer.deps ~= nil then (consumer.depCount or 0) elseif consumer[1] ~= nil then 1 else 0) > reads then
		trim(consumer, reads + 1)
	end
end

local function runEffectIn(frame: Evaluation.Evaluation, consumer: Node)
	local producer = consumer.coalesced
	if type(producer) == "table" then
		resumeSet(producer)
	end
	local prevThread, prevFrame, prevConsumer, prevReads, prevDeps, prevVers =
		fastThread, fastFrame, fastConsumer, fastReads, fastDeps, fastVers
	local scoped = consumer.inherited ~= nil
	if scoped then
		frame.consumer = consumer
		frame.reads = 0
		if evaluationCache.frame == frame then
			evaluationCache.consumer = consumer
		end
	end
	if fastFrame ~= nil and fastFrame ~= frame then
		fastFrame.reads = fastReads
		fastFrame.consumer = fastConsumer
	end
	fastThread = runningThread()
	fastFrame = frame
	fastConsumer = consumer
	fastReads = 0
	local cDeps = consumer.deps
	fastDeps = cDeps
	fastVers = if cDeps ~= nil then consumer.vers else nil
	local effect = consumer.effect
	if effect then
		if validationState.validating then
			Evaluation.call(effect, use, consumer)
		else
			effect(use, consumer)
		end
	end
	local reads: number
	if fastFrame == frame then
		reads = fastReads or 0
	else
		reads = frame.reads or 0
		frame.consumer = prevConsumer
		frame.reads = prevReads
	end
	if scoped then
		frame.consumer = prevConsumer
		frame.reads = prevReads
		if evaluationCache.frame == frame then
			evaluationCache.consumer = prevConsumer
		end
	end
	fastThread = prevThread
	fastFrame = prevFrame
	fastConsumer = prevConsumer
	fastReads = prevReads
	fastDeps = prevDeps
	fastVers = prevVers
	if (if consumer.deps ~= nil then (consumer.depCount or 0) elseif consumer[1] ~= nil then 1 else 0) > reads then
		trim(consumer, reads + 1)
	end
end

local function release(consumer: Node)
	if consumer.released then
		return
	end
	consumer.released = true
	if evaluationCache.active > 0 then
		Evaluation.clearReads(consumer)
	end
	trim(consumer, 1)
	consumer.state = DIRTY
end

local function subscriberCount(producer: Node): number
	local first = producer.first
	if first == nil then
		return 0
	end
	if first.kind ~= nil then
		return 1
	end
	local total = 0
	local edge: Node? = first
	while edge ~= nil do
		total += 1
		edge = edge[4]
	end
	return total
end

local function untracked<T>(body: () -> T): T
	if fastFrame ~= nil then
		fastFrame.reads = fastReads
		fastFrame.consumer = fastConsumer
	end
	local frame, previousConsumer, previousOrder, previousReads = Evaluation.enterFrame(nil)
	local ok, result = pcall(body)
	Evaluation.leaveFrame(frame, previousConsumer, previousOrder, previousReads)
	if not ok then
		error(result, 0)
	end
	return result
end

local function countNotification(producer: Node)
	if statsOn.enabled then
		local count = subscriberCount(producer)
		stats.bump("notifications", count)
		statsOn.recorder.wake(producer, kindOf(producer), count)
	end
end

local LISTENER = {}
LISTENER.__index = LISTENER
LISTENER.listenerGroup = true
Nodes.adopt(LISTENER)

local resume: Node? = nil

local function sweep(producer: Node, reactor: Types.Reactor?, version: number?, from: Node?)
	local edge = from
	while edge ~= nil do
		local following = edge[4]
		resume = following
		if edge[1] ~= nil and edge[2] == nil and edge.reactor == reactor then
			local listener = edge.listener
			if listener ~= nil and edge.version ~= version then
				edge.version = version
				if statsOn.enabled then
					stats.bump "watchRuns"
					statsOn.recorder.enterRun(edge)
				end
				if edge.subject ~= nil then
					listener(producer.value, edge)
				else
					listener(producer.value)
				end
			end
		end
		edge = following
	end
end

local function runListeners(leader: Node, producer: Node)
	local version = producer.version
	local from = producer.first
	if from == leader and leader[4] == nil then
		local listener = leader.listener
		if listener ~= nil and leader.version ~= version then
			leader.version = version
			if statsOn.enabled then
				stats.bump "watchRuns"
				statsOn.recorder.enterRun(leader)
			end
			if leader.subject ~= nil then
				listener(producer.value, leader)
			else
				listener(producer.value)
			end
		end
		return
	end
	local reactor = leader.reactor
	local failures: { string }? = nil
	while from ~= nil do
		local previous = resume
		resume = nil
		local ok, err: unknown = pcall(sweep, producer, reactor, version, from)
		local following = resume
		resume = previous
		if ok then
			break
		end
		local collected = failures or {}
		failures = collected
		table.insert(collected, tostring(err))
		from = following
	end
	if failures ~= nil then
		if #failures == 1 then
			error(failures[1], 0)
		end
		error(("Compose: %d direct bindings failed:\n  %s"):format(#failures, table.concat(failures, "\n  ")), 0)
	end
end

function LISTENER.run(leader: Node)
	local producer = leader[1]
	if producer == nil or producer.released then
		return
	end
	if (leader.version or 0) < 0 then
		resumeSet(producer)
	end
	local prodVer = producer.version
	if (prodVer ~= nil and prodVer < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
		local update = producer.refresh
		if update then
			update(producer)
		end
	end
	if producer.first == leader and leader[4] == nil and not statsOn.enabled then
		local listener = leader.listener
		local version = producer.version
		if listener ~= nil and leader.version ~= version then
			leader.version = version
			if leader.subject ~= nil then
				listener(producer.value, leader)
			else
				listener(producer.value)
			end
		end
		return
	end
	runListeners(leader, producer)
end

LISTENER.runIn = LISTENER.run

local CELL_LISTENER = {}
CELL_LISTENER.__index = CELL_LISTENER
CELL_LISTENER.listenerGroup = true
Nodes.adopt(CELL_LISTENER)

function CELL_LISTENER.run(leader: Node)
	local producer = leader[1]
	if producer == nil then
		return
	end
	local leaderVer = leader.version
	if leaderVer ~= nil and leaderVer < 0 then
		resumeSet(producer)
		leaderVer = leader.version
	end
	if producer.first == leader and leader[4] == nil and not statsOn.enabled then
		local listener = leader.listener
		local version = producer.version
		if listener ~= nil and leaderVer ~= version then
			leader.version = version
			if leader.subject ~= nil then
				listener(producer.value, leader)
			else
				listener(producer.value)
			end
		end
		return
	end
	runListeners(leader, producer)
end

type WriteFn = (subject: {}, key: string, value: unknown) -> ()
type ReadFn = (subject: {}, key: string) -> unknown
type ClassPair = { cell: {}, formula: {} }

local propClasses: { [Types.Reactor]: { [WriteFn]: ClassPair } } = {}
Weak.keys(propClasses)

local function makePropClasses(reactor: Types.Reactor, write: WriteFn): ClassPair
	local function listener(value: unknown, edge: Node?)
		if edge == nil then
			return
		end
		local subject, key = edge.subject, edge.fastKey
		if subject ~= nil and key ~= nil then
			write(subject, key, value)
		end
	end

	local cellClass = {}
	cellClass.__index = cellClass
	cellClass.listenerGroup = true
	cellClass.reactor = reactor
	cellClass.listener = listener
	cellClass.write = write
	Nodes.adopt(cellClass)

	function cellClass.run(leader: Node)
		local producer = leader[1]
		if producer == nil then
			return
		end
		local leaderVer = leader.version
		if leaderVer ~= nil and leaderVer < 0 then
			resumeSet(producer)
			leaderVer = leader.version
		end
		if producer.first == leader and leader[4] == nil and not statsOn.enabled then
			local version = producer.version
			if leaderVer ~= version then
				leader.version = version
				local subject, key = leader.subject, leader.fastKey
				if subject ~= nil and key ~= nil then
					write(subject, key, producer.value)
				end
			end
			return
		end
		runListeners(leader, producer)
	end

	local formulaClass = {}
	formulaClass.__index = formulaClass
	formulaClass.listenerGroup = true
	formulaClass.reactor = reactor
	formulaClass.listener = listener
	formulaClass.write = write
	Nodes.adopt(formulaClass)

	function formulaClass.run(leader: Node)
		local producer = leader[1]
		if producer == nil or producer.released then
			return
		end
		local leaderVer = leader.version
		if leaderVer ~= nil and leaderVer < 0 then
			resumeSet(producer)
			leaderVer = leader.version
		end
		local prodVer = producer.version
		if (prodVer ~= nil and prodVer < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
			local update = producer.refresh
			if update then
				update(producer)
			end
		end
		if producer.first == leader and leader[4] == nil and not statsOn.enabled then
			local version = producer.version
			if leaderVer ~= version then
				leader.version = version
				local subject, key = leader.subject, leader.fastKey
				if subject ~= nil and key ~= nil then
					write(subject, key, producer.value)
				end
			end
			return
		end
		runListeners(leader, producer)
	end

	return { cell = cellClass, formula = formulaClass }
end

local function propClassFor(reactor: Types.Reactor, write: WriteFn, isFormula: boolean): {}
	local byWrite = propClasses[reactor]
	if byWrite == nil then
		local fresh: { [WriteFn]: ClassPair } = {}
		Weak.keys(fresh)
		byWrite = fresh
		propClasses[reactor] = fresh
	end
	local pair = byWrite[write]
	if pair == nil then
		pair = makePropClasses(reactor, write)
		byWrite[write] = pair
	end
	return if isFormula then pair.formula else pair.cell
end

type MappedCache = { [WriteFn]: { pair: ClassPair, liveRead: ReadFn?, unwritten: unknown } }
local mappedClasses: { [Types.Reactor]: MappedCache } = {}
Weak.keys(mappedClasses)

local function makeMappedClasses(
	reactor: Types.Reactor,
	write: WriteFn,
	liveRead: ReadFn?,
	unwritten: unknown
): ClassPair
	local function applyMapped(raw: unknown, edge: Node)
		local node, name, transform = edge.subject, edge.fastKey, edge.transform
		if node == nil or name == nil or transform == nil then
			return
		end
		local current = transform(raw)
		local written = edge.written
		if written ~= unwritten and current == written and liveRead ~= nil then
			local read, live = pcall(liveRead, node, name)
			if read and live == current then
				return
			end
		end
		edge.written = current
		write(node, name, current)
	end

	local function listener(raw: unknown, edge: Node?)
		if edge ~= nil then
			applyMapped(raw, edge)
		end
	end

	local cellClass = {}
	cellClass.__index = cellClass
	cellClass.listenerGroup = true
	cellClass.reactor = reactor
	cellClass.listener = listener
	Nodes.adopt(cellClass)

	function cellClass.run(leader: Node)
		local producer = leader[1]
		if producer == nil then
			return
		end
		local leaderVer = leader.version
		if leaderVer ~= nil and leaderVer < 0 then
			resumeSet(producer)
			leaderVer = leader.version
		end
		if producer.first == leader and leader[4] == nil and not statsOn.enabled then
			local version = producer.version
			if leaderVer ~= version then
				leader.version = version
				applyMapped(producer.value, leader)
			end
			return
		end
		runListeners(leader, producer)
	end

	local formulaClass = {}
	formulaClass.__index = formulaClass
	formulaClass.listenerGroup = true
	formulaClass.reactor = reactor
	formulaClass.listener = listener
	Nodes.adopt(formulaClass)

	function formulaClass.run(leader: Node)
		local producer = leader[1]
		if producer == nil or producer.released then
			return
		end
		local leaderVer = leader.version
		if leaderVer ~= nil and leaderVer < 0 then
			resumeSet(producer)
			leaderVer = leader.version
		end
		local prodVer = producer.version
		if (prodVer ~= nil and prodVer < 0) or (dirtyRouters > 0 and producer.refresh ~= nil) then
			local update = producer.refresh
			if update then
				update(producer)
			end
		end
		if producer.first == leader and leader[4] == nil and not statsOn.enabled then
			local version = producer.version
			if leaderVer ~= version then
				leader.version = version
				applyMapped(producer.value, leader)
			end
			return
		end
		runListeners(leader, producer)
	end

	return { cell = cellClass, formula = formulaClass }
end

local function mappedClassFor(
	reactor: Types.Reactor,
	write: WriteFn,
	liveRead: ReadFn?,
	unwritten: unknown,
	isFormula: boolean
): {}
	local byWrite = mappedClasses[reactor]
	if byWrite == nil then
		local fresh: MappedCache = {}
		Weak.keys(fresh)
		byWrite = fresh
		mappedClasses[reactor] = fresh
	end
	local entry = byWrite[write]
	if entry == nil or entry.liveRead ~= liveRead or entry.unwritten ~= unwritten then
		entry = {
			pair = makeMappedClasses(reactor, write, liveRead, unwritten),
			liveRead = liveRead,
			unwritten = unwritten,
		}
		byWrite[write] = entry
	end
	return if isFormula then entry.pair.formula else entry.pair.cell
end

local function makeListener(reactor: Types.Reactor, producer: Node): Node
	local update = producer.refresh
	if update then
		update(producer)
	end
	local class = if update ~= nil and producer.refresh ~= nil then LISTENER else CELL_LISTENER
	local edge: Node = { producer, version = producer.version, reactor = reactor }
	Nodes.classify(edge, class)
	return edge
end

local function startListener(edge: Node)
	local producer, listener = edge[1], edge.listener
	if producer == nil or listener == nil then
		return
	end
	if statsOn.enabled then
		statsOn.recorder.born(edge)
		stats.bump "watchRuns"
		statsOn.recorder.enterRun(edge)
	end
	if edge.subject ~= nil then
		listener(producer.value, edge)
	else
		listener(producer.value)
	end
	append(producer, edge)
end

local function listenProp(reactor: Types.Reactor, producer: Node, write: WriteFn, subject: {}, key: string): Node
	local update = producer.refresh
	if update then
		update(producer)
	end
	local isFormula = update ~= nil and producer.refresh ~= nil
	local edge: Node = { producer, version = producer.version, subject = subject, fastKey = key }
	Nodes.classify(edge, propClassFor(reactor, write, isFormula))
	if statsOn.enabled then
		statsOn.recorder.born(edge)
		stats.bump "watchRuns"
		statsOn.recorder.enterRun(edge)
	end
	write(subject, key, producer.value)
	append(producer, edge)
	return edge
end

local function listenMapped(
	reactor: Types.Reactor,
	producer: Node,
	write: WriteFn,
	liveRead: ReadFn?,
	subject: {},
	key: string,
	transform: (unknown) -> unknown,
	unwritten: unknown
): Node
	local update = producer.refresh
	if update then
		update(producer)
	end
	local isFormula = update ~= nil and producer.refresh ~= nil
	local edge: Node = {
		producer,
		version = producer.version,
		subject = subject,
		fastKey = key,
		transform = transform,
		written = unwritten,
	}
	Nodes.classify(edge, mappedClassFor(reactor, write, liveRead, unwritten, isFormula))
	startListener(edge)
	return edge
end

local function listenEdge(
	reactor: Types.Reactor,
	producer: Node,
	listener: (value: unknown, edge: Node?) -> (),
	subject: {},
	key: string,
	transform: ((unknown) -> unknown)?,
	written: unknown
): Node
	local edge = makeListener(reactor, producer)
	edge.listener = listener
	edge.subject = subject
	edge.fastKey = key
	if transform ~= nil then
		edge.transform = transform
		edge.written = written
	end
	startListener(edge)
	return edge
end

local function unlisten(edge: Node)
	if edge[1] ~= nil then
		detach(edge)
		edge[1] = nil
	end
end

local function listen(reactor: Types.Reactor, producer: Node, listener: (unknown) -> ()): Dispose
	local edge = makeListener(reactor, producer)
	edge.listener = listener
	startListener(edge)
	return function()
		unlisten(edge)
	end
end

return {
	detachers = detachers,
	nodeOf = nodeOf,
	identityKey = identityKey,
	clock = clock,
	nextVersion = nextVersion,
	CLEAN = CLEAN,
	coalesce = coalesce,
	CHECK = CHECK,
	DIRTY = DIRTY,
	RETRY = RETRY,
	observe = observe,
	trim = trim,
	markStale = markStale,
	markRouterDirty = markRouterDirty,
	markRouterClean = markRouterClean,
	settleTouched = settleTouched,
	notANode = notANode,
	use = use,
	runEffect = runEffect,
	runEffectIn = runEffectIn,
	dependenciesMoved = dependenciesMoved,
	makeFormulaRefresh = makeFormulaRefresh,
	evaluate = evaluate,
	release = release,
	untracked = untracked,
	countNotification = countNotification,
	listen = listen,
	listenEdge = listenEdge,
	listenProp = listenProp,
	listenMapped = listenMapped,
	unlisten = unlisten,
}
