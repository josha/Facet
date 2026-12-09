--!strict
--!native

local Types = require "../reactive/types"
local Nodes = require "./nodes"
local Reactor = require "../reactive/reactor"
local watchModule = require "../reactive/watch"
local Graph = require "../reactive/graph"
local Dynamic = require "../dynamic"
local OwnerTypes = require "./types"

local inspecting = Nodes.inspecting

local inspectModule: typeof(require "./inspect")? = nil

local function inspector(): typeof(require "./inspect")
	local loaded = inspectModule or require "./inspect"
	inspectModule = loaded
	return loaded
end

type Dispose = Types.Dispose

export type Boundary = {
	report: (failure: unknown) -> (),
}

export type Owner = OwnerTypes.Owner<Reactor.Reactor>

export type Entry = Owner

local currentOwner: () -> Owner? = function(): Owner?
	return nil
end

local detached: Reactor.Reactor? = nil
local releaseHeld = watchModule.releaseHeld

local function noop() end

local function raiseAll(failures: { unknown })
	local count = #failures
	if count == 0 then
		return
	end
	if count == 1 then
		error(failures[1], 0)
	end
	local parts = { ("Compose: %d errors while disposing an owner:"):format(count) }
	for index, failure in failures do
		table.insert(parts, ("  [%d] %s"):format(index, tostring(failure)))
	end
	error(table.concat(parts, "\n"), 0)
end

local disposeOwner: (owner: Owner) -> ()

local function reactorOf(owner: Owner): Reactor.Reactor
	local current: Owner? = owner
	while current ~= nil do
		local reactor = current.reactor
		if reactor ~= nil then
			return reactor
		end
		current = current.parent
	end
	local fallback = detached or Reactor.create()
	detached = fallback
	return fallback
end

local function isOwner(candidate: unknown): boolean
	if type(candidate) ~= "table" then
		return false
	end
	return Dynamic.read(candidate, "release") == nil
		and (
			Dynamic.read(candidate, "reactor") ~= nil
			or Dynamic.read(candidate, "parent") ~= nil
			or Dynamic.read(candidate, "disposed") ~= nil
		)
end

local function heldSize(entry: Entry): number
	return if entry.batchRelease ~= nil then #entry else #entry // 2
end

local cursor = 0

local function releaseSingles(batch: Entry, release: (subject: unknown) -> (), keep: number)
	local index = cursor
	while index > keep do
		local subject = batch[index]
		batch[index] = nil
		index -= 1
		cursor = index
		release(subject)
	end
end

local function releasePairs(batch: Entry, keep: number)
	local index = cursor
	local floor = keep * 2 + 1
	while index >= floor do
		local releaseSubject, subject = batch[index], batch[index + 1]
		batch[index] = nil
		batch[index + 1] = nil
		index -= 2
		cursor = index
		if type(releaseSubject) == "function" then
			releaseSubject(subject)
		end
	end
end

local function releaseBatch(batch: Entry, keep: number, failures: { unknown }?): { unknown }?
	local outer = cursor
	local release = batch.batchRelease
	if release ~= nil then
		cursor = #batch
		while true do
			local ok, failure: unknown = pcall(releaseSingles, batch, release, keep)
			if ok then
				break
			end
			local list = failures or {}
			failures = list
			table.insert(list, failure)
		end
		cursor = outer
		if keep == 0 then
			batch.batchRelease = nil
		end
		return failures
	end
	cursor = #batch - 1
	while true do
		local ok, failure: unknown = pcall(releasePairs, batch, keep)
		if ok then
			break
		end
		local list = failures or {}
		failures = list
		table.insert(list, failure)
	end
	cursor = outer
	return failures
end

local function releaseEntry(entry: Entry, failures: { unknown })
	local release = entry.release
	if release == nil then
		if entry.parent == nil and entry.reactor == nil and entry[1] ~= nil then
			releaseBatch(entry, 0, failures)
			return
		end
		disposeOwner(entry)
		return
	end
	entry.release = nil
	local after = entry.after
	if after == nil then
		release()
		return
	end
	entry.after = nil
	local ok, failure: unknown = pcall(release)
	if not ok then
		table.insert(failures, failure)
	end
	local settled, later: unknown = pcall(after)
	if not settled then
		table.insert(failures, later)
	end
end

local function unlink(owner: Owner, entry: Entry)
	local previous = entry.previous
	local following = entry.following
	if previous ~= nil then
		previous.following = following
	else
		owner.head = following
	end
	if following ~= nil then
		following.previous = previous
	end
	entry.previous = nil
	entry.following = nil
end

local function attach(owner: Owner, entry: Entry)
	local first = owner.head
	entry.following = first
	if first ~= nil then
		first.previous = entry
	end
	owner.head = entry
end

local function link(owner: Owner, release: Dispose, after: Dispose?): Entry
	local entry: Entry = { release = release }
	if after ~= nil then
		entry.after = after
	end
	attach(owner, entry)
	return entry
end

export type RunScope = { child: Owner?, inherited: Owner? }

local function installCurrentOwner(current: () -> Owner?)
	currentOwner = current
end

local function runScopeOf(consumer: Types.Node): RunScope?
	if consumer.inherited ~= nil then
		return consumer
	end
	return nil
end

local function createOwner(inherited: Reactor.Reactor?, parent: Owner?): Owner
	return {
		parent = parent or currentOwner(),
		reactor = inherited or Reactor.create(),
	}
end

local function own(owner: Owner, dispose: Dispose, after: Dispose?): Dispose
	if owner.disposed then
		dispose()
		if after ~= nil then
			after()
		end
		return noop
	end
	local entry = link(owner, dispose, after)
	return function()
		if owner.disposed or entry.release == nil then
			return
		end
		unlink(owner, entry)
		if entry.after == nil then
			local target = entry.release
			entry.release = nil
			if target ~= nil then
				target()
			end
			return
		end
		local failures: { unknown } = {}
		releaseEntry(entry, failures)
		raiseAll(failures)
	end
end

local function holdIn(batch: Entry, releaseSubject: OwnerTypes.Release, subject: OwnerTypes.Subject)
	local release = batch.batchRelease
	if release == releaseSubject then
		batch[#batch + 1] = subject
		return
	elseif release ~= nil then
		for index = #batch, 1, -1 do
			batch[index * 2] = batch[index]
			batch[index * 2 - 1] = release
		end
		batch.batchRelease = nil
	end
	local size = #batch
	batch[size + 1] = releaseSubject
	batch[size + 2] = subject
end

local function holdSubject(owner: Owner, releaseSubject: OwnerTypes.Release, subject: OwnerTypes.Subject)
	if owner.disposed then
		releaseSubject(subject)
		return
	end
	local head = owner.head
	if head == nil then
		if owner[1] == nil then
			owner[1] = subject
			owner.batchRelease = releaseSubject
			return
		end
		holdIn(owner, releaseSubject, subject)
		return
	end
	if head.parent ~= nil or head.reactor ~= nil or head.release ~= nil or head[1] == nil then
		attach(owner, { subject, batchRelease = releaseSubject })
		return
	end
	holdIn(head, releaseSubject, subject)
end

local function removeFromBatch(batch: Entry, subject: OwnerTypes.Subject): boolean
	local count = #batch
	if count == 0 then
		return false
	end
	if batch.batchRelease ~= nil then
		for index = count, 1, -1 do
			if batch[index] == subject then
				table.remove(batch, index)
				if #batch == 0 then
					batch.batchRelease = nil
				end
				return true
			end
		end
		return false
	end
	for index = count, 2, -2 do
		if batch[index] == subject then
			table.move(batch, index + 1, count, index - 1)
			batch[count] = nil
			batch[count - 1] = nil
			return true
		end
	end
	return false
end

local function unholdSubject(owner: Owner, subject: OwnerTypes.Subject)
	if owner.disposed then
		return
	end
	local entry = owner.head
	while entry ~= nil do
		if entry.parent == nil and entry.reactor == nil and entry.release == nil then
			if removeFromBatch(entry, subject) then
				if entry[1] == nil then
					unlink(owner, entry)
				end
				return
			end
		end
		entry = entry.following
	end
	if owner[1] ~= nil then
		removeFromBatch(owner, subject)
	end
end

local function heldCount(owner: Owner): number
	local head = owner.head
	if head == nil then
		return if owner[1] ~= nil then heldSize(owner) else 0
	end
	if head.parent ~= nil or head.reactor ~= nil or head.release ~= nil then
		return 0
	end
	return heldSize(head)
end

local function rollbackHeld(owner: Owner, keep: number)
	local head = owner.head
	local target: Entry? = nil
	if head == nil then
		if owner[1] ~= nil then
			target = owner
		end
	elseif head.parent == nil and head.reactor == nil and head.release == nil and head[1] ~= nil then
		target = head
	end
	if target == nil then
		return
	end
	local held = heldSize(target)
	if held <= keep then
		return
	end
	local failures: { unknown } = {}
	releaseBatch(target, keep, failures)
	if target ~= owner and target[1] == nil then
		unlink(owner, target)
	end
	raiseAll(failures)
end

local function adopt(owner: Owner, dispose: Dispose)
	if owner.disposed then
		dispose()
		return
	end
	link(owner, dispose, nil)
end

local function checkpoint(owner: Owner): Entry?
	return owner.head
end

local function rollbackTo(owner: Owner, token: Entry?)
	local failures: { unknown } = {}
	local pending = owner.head

	local function releaseRest()
		while true do
			local entry = pending
			if entry == nil or entry == token then
				break
			end
			pending = entry.following
			unlink(owner, entry)
			releaseEntry(entry, failures)
		end
	end

	while pending ~= nil and pending ~= token do
		local ok, failure: unknown = pcall(releaseRest)
		if not ok then
			table.insert(failures, failure)
		end
	end
	raiseAll(failures)
end

local function takeOwner(owner: Owner): Entry?
	owner.disposed = true
	local parent = owner.parent
	if parent ~= nil and not parent.disposed and (owner.previous ~= nil or parent.head == owner) then
		unlink(parent, owner)
	end
	owner.parent = nil

	local pending = owner.head
	owner.head = nil
	return pending
end

local function releaseTree(following: { Entry? }, marks: { number }, inline: { Entry? }, failures: { unknown })
	while #marks > 0 do
		local depth = #marks
		local entry = following[depth]
		if entry ~= nil then
			following[depth] = entry.following
			entry.previous = nil
			entry.following = nil
			if entry.parent ~= nil or entry.reactor ~= nil then
				if not entry.disposed then
					local childInline = if entry[1] ~= nil then entry else nil
					local childHead = takeOwner(entry)
					if childHead == nil then
						if childInline ~= nil then
							releaseBatch(childInline, 0, failures)
						end
					else
						marks[depth + 1] = #failures
						following[depth + 1] = childHead
						inline[depth + 1] = childInline
					end
				end
			else
				releaseEntry(entry, failures)
			end
		else
			local held = inline[depth]
			if held ~= nil then
				inline[depth] = nil
				if held[1] ~= nil then
					releaseBatch(held, 0, failures)
				end
			end
			local mark = marks[depth]
			if depth > 1 and #failures - mark > 1 then
				local nested: { unknown } = {}
				for index = mark + 1, #failures do
					table.insert(nested, failures[index])
					failures[index] = nil
				end
				local ok, failure: unknown = pcall(raiseAll, nested)
				if not ok then
					table.insert(failures, failure)
				end
			end
			marks[depth] = nil
			following[depth] = nil
		end
	end
end

disposeOwner = function(owner: Owner)
	if owner.disposed then
		return
	end
	local hasInline = owner[1] ~= nil
	local pending = takeOwner(owner)
	if pending == nil then
		if not hasInline then
			return
		end
		local failures = releaseBatch(owner, 0, nil)
		if failures ~= nil then
			raiseAll(failures)
		end
		return
	end
	if
		not hasInline
		and pending.following == nil
		and pending.parent == nil
		and pending.reactor == nil
		and pending.release == nil
		and pending[1] ~= nil
	then
		local failures = releaseBatch(pending, 0, nil)
		if failures ~= nil then
			raiseAll(failures)
		end
		return
	end
	local failures: { unknown } = {}
	local following: { Entry? } = { pending }
	local marks: { number } = { 0 }
	local inline: { Entry? } = { if hasInline then owner else nil }
	repeat
		local ok, failure: unknown = pcall(releaseTree, following, marks, inline, failures)
		if not ok then
			table.insert(failures, failure)
		end
	until #marks == 0
	raiseAll(failures)
end

local function isDisposed(owner: Owner): boolean
	return owner.disposed == true
end

local function size(owner: Owner): number
	local total = if owner[1] ~= nil then heldSize(owner) else 0
	local entry = owner.head
	while entry ~= nil do
		if entry.parent == nil and entry.reactor == nil and entry.release == nil then
			total += heldSize(entry)
		else
			total += 1
		end
		entry = entry.following
	end
	return total
end

local function guardWith(owner: Owner, boundary: Boundary)
	owner.boundary = boundary
end

local function createChild(owner: Owner): Owner
	local child: Owner = { parent = owner }
	if owner.disposed then
		disposeOwner(child)
	else
		attach(owner, child)
	end
	if inspecting.active then
		inspector().child(owner, child)
	end
	local boundary = owner.boundary
	if boundary ~= nil then
		child.boundary = boundary
	end
	return child
end

local function startWatch<A, B>(
	owner: Owner,
	factory: (reactor: Reactor.Reactor, first: A, second: B) -> Dispose,
	first: A,
	second: B,
	after: Dispose?
): Dispose
	if after == nil then
		return own(owner, factory(reactorOf(owner), first, second))
	end
	local ok, dispose = pcall(factory, reactorOf(owner), first, second)
	if not ok then
		after()
		error(dispose, 0)
	end
	return own(owner, dispose, after)
end

local function guarded(boundary: Boundary?, body: (Types.Use) -> ()): (Types.Use) -> ()
	if boundary == nil then
		return body
	end
	return function(use: Types.Use)
		local ok, failure: unknown = pcall(body, use)
		if not ok then
			boundary.report(failure)
		end
	end
end

local function watchStatic<T>(
	owner: Owner,
	producer: Types.ReadOnlyValue<T>,
	body: (value: T) -> (),
	after: Dispose?
): Dispose
	if inspecting.active then
		inspector().watch(owner)
	end
	local boundary = owner.boundary
	if boundary == nil then
		return startWatch(owner, watchModule.watchStatic, producer, body, after)
	end
	return startWatch(
		owner,
		watchModule.watchGuarded,
		guarded(boundary, function(use: Types.Use)
			body(use(producer))
		end),
		nil,
		after
	)
end

local function listenPropHeld(
	owner: Owner,
	producer: Types.Node,
	write: (subject: {}, key: string, value: unknown) -> (),
	subject: {},
	key: string
): Types.Node
	if inspecting.active then
		inspector().watch(owner)
	end
	local edge = Graph.listenProp(reactorOf(owner), producer, write, subject, key)
	holdSubject(owner, releaseHeld, edge)
	return edge
end

local function listenMappedHeld(
	owner: Owner,
	producer: Types.Node,
	write: (subject: {}, key: string, value: unknown) -> (),
	liveRead: ((subject: {}, key: string) -> unknown)?,
	subject: {},
	key: string,
	transform: (unknown) -> unknown,
	unwritten: unknown
): Types.Node
	if inspecting.active then
		inspector().watch(owner)
	end
	local edge = Graph.listenMapped(reactorOf(owner), producer, write, liveRead, subject, key, transform, unwritten)
	holdSubject(owner, releaseHeld, edge)
	return edge
end

local function listenHeld(
	owner: Owner,
	producer: Types.Node,
	body: (value: unknown, edge: Types.Node?) -> (),
	subject: {},
	key: string,
	transform: ((unknown) -> unknown)?,
	written: unknown?
): Types.Node
	if inspecting.active then
		inspector().watch(owner)
	end
	local edge = Graph.listenEdge(reactorOf(owner), producer, body, subject, key, transform, written)
	holdSubject(owner, releaseHeld, edge)
	return edge
end

local function propEffectHeld(
	owner: Owner,
	source: (use: Types.Use) -> ...unknown,
	write: (subject: {}, key: string, value: unknown) -> (),
	liveRead: ((subject: {}, key: string) -> unknown)?,
	subject: {},
	key: string,
	unwritten: unknown
): Types.Node?
	if inspecting.active then
		inspector().watch(owner)
	end
	local node = watchModule.propEffectNode(reactorOf(owner), source, write, liveRead, subject, key, unwritten)
	if node == nil then
		return nil
	end
	holdSubject(owner, releaseHeld, node)
	return node
end

local function effectHeld(owner: Owner, body: (use: Types.Use) -> ()): Types.Node?
	if inspecting.active then
		inspector().watch(owner)
	end
	local boundary = owner.boundary
	local run = guarded(boundary, body)
	local node = watchModule.terminalNode(reactorOf(owner), run, boundary ~= nil)
	if node.effect == nil then
		return nil
	end
	holdSubject(owner, releaseHeld, node)
	return node
end

local function watchTerminal(owner: Owner, body: (use: Types.Use) -> (), after: Dispose?): Dispose
	if inspecting.active then
		inspector().watch(owner)
	end
	return startWatch(owner, watchModule.watchTerminal, guarded(owner.boundary, body), nil, after)
end

local function releaseScope(node: Types.Node)
	local child = node.child
	if child ~= nil then
		node.child = nil
		disposeOwner(child)
	end
end

watchModule.installScope(releaseScope, releaseScope)

local function watch(owner: Owner, body: (use: Types.Use) -> (), label: string?, after: Dispose?): Dispose
	if inspecting.active then
		inspector().watch(owner)
	end
	local boundary = owner.boundary
	local run = guarded(boundary, body)
	if after == nil then
		return own(owner, watchModule.watchScoped(reactorOf(owner), run, label, owner, boundary ~= nil))
	end
	local ok, dispose = pcall(watchModule.watchScoped, reactorOf(owner), run, label, owner, boundary ~= nil)
	if not ok then
		after()
		error(dispose, 0)
	end
	return own(owner, dispose, after)
end

local function disposer(owner: Owner): Dispose
	return function()
		disposeOwner(owner)
	end
end

local function scopeOwner(record: RunScope): Owner
	local child = record.child
	if child then
		return child
	end
	local created = createChild(assert(record.inherited))
	record.child = created
	return created
end

local roots = createOwner()

local function holdRoot(dispose: Dispose): Dispose
	return own(roots, dispose)
end

local function rootSize(): number
	return size(roots)
end

local function disposeRoots()
	disposeOwner(roots)
	roots = createOwner()
end

return {
	createOwner = createOwner,
	holdRoot = holdRoot,
	rootSize = rootSize,
	disposeRoots = disposeRoots,
	reactorOf = reactorOf,
	isOwner = isOwner,
	raiseAll = raiseAll,
	installCurrentOwner = installCurrentOwner,
	runScopeOf = runScopeOf,
	scopeOwner = scopeOwner,
	disposer = disposer,
	api = {
		own = own,
		adopt = adopt,
		watch = watch,
		watchStatic = watchStatic,
		watchTerminal = watchTerminal,
		createChild = createChild,
		dispose = disposeOwner,
		isDisposed = isDisposed,
		size = size,
		checkpoint = checkpoint,
		rollbackTo = rollbackTo,
		guardWith = guardWith,
	},
	own = own,
	adopt = adopt,
	holdSubject = holdSubject,
	unholdSubject = unholdSubject,
	listenHeld = listenHeld,
	listenPropHeld = listenPropHeld,
	listenMappedHeld = listenMappedHeld,
	propEffectHeld = propEffectHeld,
	effectHeld = effectHeld,
	heldCount = heldCount,
	rollbackHeld = rollbackHeld,
	watch = watch,
	watchStatic = watchStatic,
	watchTerminal = watchTerminal,
	createChild = createChild,
	dispose = disposeOwner,
	isDisposed = isDisposed,
	size = size,
	checkpoint = checkpoint,
	rollbackTo = rollbackTo,
	guardWith = guardWith,
}
