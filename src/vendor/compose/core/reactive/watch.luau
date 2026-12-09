--!strict
--!native

local Weak = require "../weak"
local Evaluation = require "./evaluation"
local stats = Evaluation.stats
local Dynamic = require "../dynamic"
local Graph = require "./graph"
local Nodes = require "./node"
local Types = require "./types"
local statsOn = stats.state

type Body = (use: Types.Use) -> ()
type Node = Types.Node
type Reactor = Types.Reactor
type Dispose = Types.Dispose

local CLEAN = Graph.CLEAN
local CHECK = Graph.CHECK
local DIRTY = Graph.DIRTY
local RETRY = Graph.RETRY

local enterScope: (Node) -> () = function(_node: Node) end
local leaveScope: (Node) -> () = function(_node: Node) end

local function installScope(enter: (Node) -> (), leave: (Node) -> ())
	enterScope, leaveScope = enter, leave
end

local function rerun(node: Node, frame: Evaluation.Evaluation?)
	if statsOn.enabled then
		stats.bump "watchRuns"
		statsOn.recorder.enterRun(node)
	end
	if node.state ~= CLEAN then
		node.state = CLEAN
	end
	if node.inherited ~= nil then
		enterScope(node)
	end
	if frame ~= nil then
		Graph.runEffectIn(frame, node)
	else
		Graph.runEffect(node)
	end
end

local function moved(node: Node): boolean
	node.state = RETRY
	local result = Graph.dependenciesMoved(node)
	if not result and node.state == RETRY then
		node.state = CLEAN
	end
	return result
end

local function guardedMoved(node: Node): boolean
	node.state = RETRY
	local checked, result = pcall(Graph.dependenciesMoved, node)
	if checked and not result then
		if node.state == RETRY then
			node.state = CLEAN
		end
		return false
	end
	return true
end

local WATCH = {}
WATCH.__index = WATCH
Nodes.adopt(WATCH)
WATCH.state = CLEAN
WATCH.kind = 3
WATCH.released = false
WATCH.queued = false

function WATCH.run(node: Node, frame: Evaluation.Evaluation?)
	if node.released then
		return
	end
	if node.state == CHECK and not moved(node) then
		return
	end
	rerun(node, frame)
end

WATCH.runIn = WATCH.run

local TERMINAL = {}
TERMINAL.__index = TERMINAL
Nodes.adopt(TERMINAL)
TERMINAL.state = CLEAN
TERMINAL.group = true
TERMINAL.kind = 4
TERMINAL.released = false
TERMINAL.queued = false

local resume: Node? = nil

local function sweep(leader: Node, producer: Node, from: Node?)
	local reactor = leader.reactor
	local frame, previousConsumer, previousOrder, previousReads = Evaluation.enterFrame(leader)
	local edge = from
	while edge ~= nil do
		local following = edge[4]
		resume = following
		local consumer = edge[2]
		if
			consumer ~= nil
			and consumer ~= leader
			and (consumer.deps == nil or (consumer.depCount or 0) <= 1)
			and consumer.state == DIRTY
			and consumer.reactor == reactor
			and not consumer.queued
			and not consumer.released
			and consumer.group
		then
			if statsOn.enabled then
				stats.bump "watchRuns"
				statsOn.recorder.enterRun(consumer)
			end
			if consumer.state ~= CLEAN then
				consumer.state = CLEAN
			end
			Graph.runEffectIn(frame, consumer)
		end
		edge = following
	end
	Evaluation.leaveFrame(frame, previousConsumer, previousOrder, previousReads)
end

function TERMINAL.run(leader: Node, frame: Evaluation.Evaluation?)
	local producer = leader.source
	if producer ~= nil then
		leader.source = nil
	end
	if not leader.released then
		if leader.state ~= CHECK or moved(leader) then
			rerun(leader, frame)
		end
	end
	if producer == nil then
		return
	end
	local first = producer.first
	if first == nil or first.kind ~= nil or first[4] == nil then
		return
	end
	local consumer, at, reads = Evaluation.snapshot()
	local from = producer.first
	local failures: { string }? = nil
	while from ~= nil do
		local previous = resume
		resume = nil
		local ok, err: unknown = pcall(sweep, leader, producer, from)
		local following = resume
		resume = previous
		if ok then
			break
		end
		Evaluation.leave(consumer, at, reads)
		local collected = failures or {}
		failures = collected
		table.insert(collected, tostring(err))
		from = following
	end
	if failures ~= nil then
		if #failures == 1 then
			error(failures[1], 0)
		end
		error(("Compose: %d fused bindings failed:\n  %s"):format(#failures, table.concat(failures, "\n  ")), 0)
	end
end

function TERMINAL.runIn(node: Node, frame: Evaluation.Evaluation)
	if node.source ~= nil or node.state == CHECK then
		TERMINAL.run(node, frame)
		return
	end
	if node.released then
		return
	end
	if statsOn.enabled then
		stats.bump "watchRuns"
		statsOn.recorder.enterRun(node)
	end
	if node.state ~= CLEAN then
		node.state = CLEAN
	end
	Graph.runEffectIn(frame, node)
end

local GUARDED = {}
GUARDED.__index = GUARDED
Nodes.adopt(GUARDED)
GUARDED.state = CLEAN
GUARDED.kind = 3
GUARDED.released = false
GUARDED.queued = false

function GUARDED.run(node: Node, frame: Evaluation.Evaluation?)
	if node.released then
		return
	end
	if node.state == CHECK and not guardedMoved(node) then
		return
	end
	rerun(node, frame)
end

GUARDED.runIn = GUARDED.run

local function begin(reactor: Reactor, body: Body, class: {}, label: string?, scope: Types.Owner?): Node
	local node: Node = {
		reactor = reactor,
		effect = body,
	}
	if scope ~= nil then
		node.inherited = scope
	end
	Nodes.classify(node, class)
	if statsOn.enabled then
		statsOn.recorder.born(node, label)
	end
	local consumer, at, reads = Evaluation.snapshot()
	local ok, err: unknown = pcall(rerun, node, nil)
	if not ok then
		Evaluation.leave(consumer, at, reads)
		Graph.release(node)
		if node.child ~= nil then
			leaveScope(node)
		end
		error(err, 0)
	end
	if node.dep1 == nil and (node.depCount or 0) == 0 and not node.queued then
		node.effect = nil
	end
	return node
end

local function releaseEdge(node: Types.Node)
	if node.listener ~= nil then
		Graph.unlisten(node)
	elseif not node.released and node.state ~= nil then
		Graph.release(node)
		node.queued = false
	end
end

local function releaseHeld(subject: unknown)
	local node = Nodes.asNode(subject)
	if node ~= nil then
		releaseEdge(node)
	end
end

local function start(reactor: Reactor, body: Body, class: {}, label: string?, scope: Types.Owner?): Dispose
	local node = begin(reactor, body, class, label, scope)
	return function()
		if node.released then
			return
		end
		Graph.release(node)
		node.queued = false
		if node.child ~= nil then
			leaveScope(node)
		end
	end
end

local function watchGuarded(reactor: Reactor, body: Body, label: string?): Dispose
	return start(reactor, body, GUARDED, label)
end

local function watchScoped(reactor: Reactor, body: Body, label: string?, scope: Types.Owner, guarded: boolean): Dispose
	return start(reactor, body, if guarded then GUARDED else WATCH, label, scope)
end

local function watchTerminal(reactor: Reactor, body: Body): Dispose
	return start(reactor, body, TERMINAL, nil)
end

type WriteFn = (subject: {}, key: string, value: unknown) -> ()
type ReadFn = (subject: {}, key: string) -> unknown
type PropEffectEntry = { class: {}, liveRead: ReadFn?, unwritten: unknown }

local propEffectClasses: { [Reactor]: { [WriteFn]: PropEffectEntry } } = {}
Weak.keys(propEffectClasses)

local function propEffectClassFor(reactor: Reactor, write: WriteFn, liveRead: ReadFn?, unwritten: unknown): {}
	local byWrite = propEffectClasses[reactor]
	if byWrite == nil then
		local fresh: { [WriteFn]: PropEffectEntry } = {}
		Weak.keys(fresh)
		propEffectClasses[reactor] = fresh
		byWrite = fresh
	end
	local cached = byWrite[write]
	if cached ~= nil and cached.liveRead == liveRead and cached.unwritten == unwritten then
		return cached.class
	end
	local class = {}
	class.__index = class
	Nodes.adopt(class)
	class.reactor = reactor
	class.state = CLEAN
	class.group = true
	class.kind = 4
	class.released = false
	class.queued = false
	class.run = TERMINAL.run
	class.runIn = TERMINAL.runIn
	class.effect = function(use: Types.Use, node: Node?)
		if node == nil then
			return
		end
		local body = node.body
		local subject = node.subject
		local key = node.fastKey
		if body == nil or subject == nil or key == nil then
			return
		end
		local current = body(use)
		local written = node.written
		if written ~= unwritten and current == written and liveRead ~= nil then
			local read, live = pcall(liveRead, subject, key)
			if read and live == current then
				return
			end
		end
		node.written = current
		write(subject, key, current)
	end
	byWrite[write] = { class = class, liveRead = liveRead, unwritten = unwritten }
	return class
end

local function propEffectNode(
	reactor: Reactor,
	source: (use: Types.Use) -> ...unknown,
	write: WriteFn,
	liveRead: ReadFn?,
	subject: {},
	key: string,
	unwritten: unknown
): Node?
	local node: Node = {
		body = source,
		subject = subject,
		fastKey = key,
		written = unwritten,
	}
	Nodes.classify(node, propEffectClassFor(reactor, write, liveRead, unwritten))
	if statsOn.enabled then
		statsOn.recorder.born(node, nil)
	end
	local consumer, at, reads = Evaluation.snapshot()
	local ok, err: unknown = pcall(rerun, node, nil)
	if not ok then
		Evaluation.leave(consumer, at, reads)
		Graph.release(node)
		error(err, 0)
	end
	if node.dep1 == nil and (node.depCount or 0) == 0 and not node.queued then
		return nil
	end
	return node
end

local function terminalNode(reactor: Reactor, body: Body, guarded: boolean?): Node
	return begin(reactor, body, if guarded then GUARDED else TERMINAL, nil)
end

local function watchStatic<T>(reactor: Reactor, value: Types.ReadOnlyValue<T>, body: (value: T) -> ()): Dispose
	return Graph.listen(reactor, Graph.nodeOf(value), Dynamic.listener(body))
end

local function sample<T>(body: () -> T): T
	return Graph.untracked(body)
end

return {
	watchGuarded = watchGuarded,
	watchScoped = watchScoped,
	installScope = installScope,
	watchStatic = watchStatic,
	terminalNode = terminalNode,
	propEffectNode = propEffectNode,
	releaseHeld = releaseHeld,
	releaseEdge = releaseEdge,
	watchTerminal = watchTerminal,
	sample = sample,
}
