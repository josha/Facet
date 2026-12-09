--!strict
--!native

local Diagnostics = require "../diagnostics"
local Graph = require "./graph"
local Nodes = require "./node"
local Types = require "./types"
local cellModule = require "./cell"
local Owner = require "../ownership/owner"

type Node = Types.Node
type Value<T> = Types.Value<T>
type Equals<T> = Types.Equals<T>
type Body<T> = Types.Body<T>

local DIRTY = Graph.DIRTY
local RELEASED = 4
local detachers = Nodes.detachers

local function disposed(): never
	return Diagnostics.raise("reactive/disposed-formula", "a disposed formula cannot be read", {
		contract = "formula disposal permanently releases its dependencies",
		fix = "keep reads within the formula lifetime, or create a new formula",
	})
end

local function none(_use: Types.Use): unknown
	return nil
end

local FORMULA = {}
FORMULA.__index = FORMULA
FORMULA.kind = 1
FORMULA.released = false
FORMULA.retry = false

local refresh = Graph.makeFormulaRefresh(cellModule.defaultEquals, cellModule.compare, disposed, none)
FORMULA.refresh = refresh

function FORMULA.peek<T>(self: Types.Cache<T>): T
	refresh(self)
	local cached = self.cache
	if cached == nil then
		return Nodes.readCached(self)
	end
	return cached.value
end

local function readOnly(_self: unknown): ()
	return Diagnostics.raise("reactive/read-only", "a formula cannot be set", {
		contract = "a formula derives its value from what it reads",
		fix = "set a cell the formula reads, or use a cell instead",
	})
end

FORMULA.set = readOnly
FORMULA.update = readOnly

Nodes.adopt(FORMULA)

local function dispose(self: Node)
	local owner = self.owner
	if owner ~= nil then
		self.owner = nil
		Owner.unholdSubject(owner, self)
	end
	local detach = detachers[self]
	if detach then
		detachers[self] = nil
		detach()
	end
	self.state = RELEASED
	local ver = self.version
	if ver ~= nil and ver >= 0 then
		self.version = -1 - ver
	end
	Graph.release(self)
	self.state = RELEASED
	self.body = nil
	self.cache = nil
	self.value = nil
	self.equals = nil
end

local function cutoff(self: Node)
	local node = self
	if self.released or self.first == nil then
		return
	end
	local ver = self.version or 0
	local before = if ver < 0 then -1 - ver else ver
	local ok = pcall(refresh, node)
	if not ok or self.version ~= before then
		Graph.markStale(self, Graph.DIRTY)
	end
end

function FORMULA.dispose<T>(self: Value<T>)
	dispose(Nodes.nodeOf(self))
end

local function releaseOwnedFormula(subject: unknown)
	local node = Nodes.asNode(subject)
	if node ~= nil and node.state ~= RELEASED then
		node.owner = nil
		dispose(node)
	end
end

local function formula<T>(body: Body<T>, equals: Equals<T>?, owner: Owner.Owner?): Value<T>
	local node: Types.NodeData<T> = {
		version = -1,
		state = DIRTY,
		body = body,
	}
	if equals ~= nil then
		node.equals = equals
		node.cutoff = cutoff
		node.kind = 2
	else
		node.cache = node
	end
	local value = setmetatable(node, FORMULA)
	if owner ~= nil then
		node.owner = owner
		Owner.holdSubject(owner, releaseOwnedFormula, value)
	end
	return value
end

return formula
