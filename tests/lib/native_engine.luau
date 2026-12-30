--!strict
local NavigationProps = require("../../src/ui/navigation_props")
local Compose = require("../../src/vendor/compose/src/core")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
export type CatalogPage = {
	cellWidth: number,
	axes: { { key: string, values: { unknown } } },
	states: { { name: string, props: { [string]: unknown } } },
	base: ({ [string]: unknown }) -> { [string]: unknown },
	make: (FacetControls, { [string]: unknown }, { [string]: unknown }?) -> Instance,
	valid: ({ [string]: unknown }) -> boolean,
}

export type Modules = {
	read catalog: (unknown) -> { [string]: CatalogPage },
	read sheetDemo: (unknown, {}) -> NavigationProps.SheetSpec,
	read design: (unknown) -> typeof(require("../fixtures/design_host_modules")),
	read controls: (unknown) -> FacetControls,
	read textCell: (unknown) -> Compose.Value<string>,
	read cell: (unknown) -> Compose.Value<unknown>,
	read cachedCell: <T>({ [string]: unknown }, string, () -> Compose.Value<T>) -> Compose.Value<T>,
}

local Lute = require("@verify/src/lute")
local VerifyRoblox = require("@verify/src/roblox")
local Shared = require("../../src/ui/types")
local ComposeRoblox = require("../../src/vendor/compose/src/roblox")
local Headless = require("../../src/headless")
export type Signal<A... = ...unknown> = ComposeRoblox.Signal<A...> & {
	Fire: (self: unknown, A...) -> (),
}
export type Classes = typeof(require("@repo/tools/typecheck/aliases").Classes)
export type TextNode = TextLabel | TextButton | TextBox
type Object = Instance | VerifyRoblox.Instance
type InstanceMembers = {
	poke: (object: Object, key: string, value: unknown) -> (),
	fire: (object: Object, event: string, ...unknown) -> (),
	isAlive: (object: Object | VerifyRoblox.Object) -> boolean,
	nameOf: (object: Object) -> string,
	childrenOf: (object: Object) -> { Instance },
	propertyOf: (object: Object | VerifyRoblox.Object, key: string) -> unknown,
	connectionsOf: (signal: unknown) -> number,
	newSignal: <A...>() -> Signal<A...>,
	connectionsOfInstance: (object: Object) -> number,
	signalOf: (
		object: Object,
		event: string
	) -> { fire: (...unknown) -> (), connections: () -> number, fires: () -> number },
}
type function Retyped(base: type, members: type): type
	local result = types.copy(base)
	for key, property in members:properties() do
		result:setproperty(key, property.read)
	end
	return result
end
export type Environment = Retyped<VerifyRoblox.Environment, InstanceMembers>
type Reader = (node: TextNode) -> unknown
type WriteListener = (object: Instance, member: string, value: unknown) -> ()
export type Engine = {
	environment: Environment,
	new: <K>(className: K | "") -> index<Classes, K>,
	clock: () -> number,
	typeName: (unknown) -> string,
	destroy: (unknown) -> (),
	propertyChanged: (unknown, string) -> Signal<()>,
	datatypes: typeof(((nil :: unknown) :: ComposeRoblox.Engine).datatypes),
	readCFrame: typeof(((nil :: unknown) :: ComposeRoblox.Engine).readCFrame),
	heartbeat: Signal<number>,
	types: Shared.RobloxTypes,
	rejectedSelections: () -> { Instance },
	census: () -> { live: number, connections: number },
	stepPhase: (name: string, seconds: number) -> (),
	phase: ((name: string, priority: number?) -> Signal<number>)?,
	onWrite: (WriteListener) -> VerifyRoblox.Connection,
	layoutReadsInChange: () -> { string },
}
type Destroyable = typeof(require("@repo/tools/typecheck/aliases").Destroyable)

type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

export type Double = VerifyRoblox.Instance & {
	Activated: VerifyRoblox.Signal<>,
	DragEnd: VerifyRoblox.Signal<>,
	Completed: VerifyRoblox.Signal<unknown>,
	Pressed: VerifyRoblox.Signal<>,
	StateChanged: VerifyRoblox.Signal<unknown>,
	MouseEnter: VerifyRoblox.Signal<>,
	MouseLeave: VerifyRoblox.Signal<>,
	SelectionGained: VerifyRoblox.Signal<>,
}
export type Get = <K>(name: string, class: K | "", root: Instance?) -> index<Classes, K>
export type All = <K>(name: string, class: K | "", root: Instance?) -> { index<Classes, K> }
export type Fields = { read [string]: unknown }
type ExampleContext = typeof(require("@repo/examples/types").Context)
type Size = typeof(require("@repo/examples/types").Size)
type Control<T> = typeof(require("@repo/src/vendor/compose/src/core").cell<<T>>(nil :: never))
export type ContextFields = {
	read UI: typeof(require("@repo/tools/typecheck/aliases").FacetControls)?,
	read Host: typeof(require("@repo/tools/typecheck/aliases").RobloxHost)?,
	read Facet: typeof(require("@repo/tools/typecheck/aliases").FacetModule)?,
	read Compose: typeof(require("@repo/tools/typecheck/aliases").ComposeModule)?,
	read runtime: typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)?,
	read types: typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)?,
	read viewport: Control<Size>?,
	read inputTarget: Instance?,
	read worldTarget: Instance?,
	read guiService: GuiService?,
	read runService: RunService?,
	read heartbeat: RBXScriptSignal?,
}
export type Nodes = {
	read merge: <T>(base: T, extra: {}?) -> T,
	read extend: <T, E>(base: T, extra: E) -> T & E,
	read within: (root: Instance) -> { read get: Get, read all: All },
	read double: (node: Instance) -> Double,
	read mount: <K>(
		runtime: Runtime,
		build: () -> Instance,
		target: Instance,
		class: K | ""
	) -> (() -> (), index<Classes, K>),
	read as: <K>(node: unknown, class: K | "") -> index<Classes, K>,
	read maybe: <K>(node: unknown, class: K | "") -> index<Classes, K>?,
	read get: <K>(root: Instance?, name: string, class: K | "") -> index<Classes, K>,
	read all: <K>(root: Instance?, name: string, class: K | "") -> { index<Classes, K> },
	read find: (root: Instance?, name: string) -> Instance?,
	read action: (root: Instance?, name: string) -> InputAction?,
	read context: (fields: ContextFields) -> ExampleContext,
	read capture: <R, A...>(build: (A...) -> R) -> ((A...) -> R, () -> R),
	read service: <K>(fields: {}, class: K | "") -> index<Classes, K>,
	read named: <T>(T, {}) -> T,
	read translator: ({}) -> Translator,
	read bag: (unknown) -> { [string | number]: unknown },
	read fixtures: () -> Modules,
	read invoke: <A..., R...>(target: (A...) -> R..., ...unknown) -> R...,
	read fields: (value: unknown) -> { [string]: unknown },
	read method: (target: unknown, name: string) -> (...unknown) -> Instance,
	read insets: (padding: UIPadding) -> { [string]: UDim },
	read selectionBehavior: (node: GuiBase2d) -> { [string]: Enum.SelectionBehavior },
	read signal: <A...>(signal: Signal<A...>) -> RBXScriptSignal<A...>,
	read fire: (signal: RBXScriptSignal, ...unknown) -> (),
	read isDestroyed: (node: Instance) -> boolean,
}
export type Options = {
	layout: VerifyRoblox.UiLayoutOptions?,
	measureText: Reader?,
	textFits: Reader?,
	getStyled: ((node: Instance, property: string) -> unknown)?,
	styleOnlySignals: boolean?,
	selectionNeedsPlayerGui: boolean?,
	robloxScript: boolean?,
	lenientProperties: boolean?,
	guardLayoutReads: boolean?,
}

local snapshot = Lute.fixture.load()
local library = VerifyRoblox.reflectionSnapshot.library(snapshot)
local typeName = VerifyRoblox.typeName
local datatypes: { [string]: unknown } = table.clone((library :: unknown) :: { [string]: unknown })
datatypes.typeof = typeName
local types = (table.freeze(datatypes) :: unknown) :: Shared.RobloxTypes

local environments: { [Environment]: boolean } = setmetatable({}, { __mode = "k" })
local function owner<T>(probe: (Environment) -> T): T
	for environment in environments do
		local ok, value = pcall(probe, environment)
		if ok then
			return value
		end
	end
	error("the value was not created by a native engine fixture", 3)
end

local LAYOUT_PROPERTIES: { [string]: { string } } = {
	GuiBase2d = { "AbsolutePosition", "AbsoluteSize", "AbsoluteRotation" },
	UIGridStyleLayout = { "AbsoluteContentSize" },
	UIGridLayout = { "AbsoluteCellSize", "AbsoluteCellCount" },
	ScrollingFrame = { "AbsoluteCanvasSize", "AbsoluteWindowSize" },
	TextLabel = { "TextBounds", "TextFits" },
	TextButton = { "TextBounds", "TextFits" },
	TextBox = { "TextBounds", "TextFits" },
}
local LAYOUT_KEYS: { [string]: boolean } = {}
for _, properties in LAYOUT_PROPERTIES do
	for _, property in properties do
		LAYOUT_KEYS[property] = true
	end
end

local function connections(signal: unknown): number
	return owner(function(environment)
		return environment.connectionsOf(signal)
	end)
end

local function new(options: Options?): (Engine, VerifyRoblox.FixtureBridge)
	local settings: Options = options or {}
	local environment: Environment
	local readers: { [string]: Reader } = {}
	for _, class in { "TextLabel", "TextButton", "TextBox" } do
		if settings.measureText then
			readers[class .. ".TextBounds"] = settings.measureText
		end
		if settings.textFits then
			readers[class .. ".TextFits"] = settings.textFits
		end
	end
	local computed: { [string]: unknown } = {}
	for key, read in readers do
		computed[key] = { get = read, writable = true }
	end
	local methods: { [string]: unknown } = {}
	if settings.getStyled then
		methods["Instance.GetStyled"] = settings.getStyled
	end
	if settings.styleOnlySignals then
		methods["GuiObject.GetStyledPropertyChangedSignal"] = function()
			return environment.newSignal()
		end
	end
	local changing: { string } = {}
	local reads: { string } = {}
	if settings.guardLayoutReads then
		assert(settings.layout == nil, "the layout read guard needs pokes, not the layout engine")
		for className, properties in LAYOUT_PROPERTIES do
			for _, property in properties do
				local key = className .. "." .. property
				local inner = readers[key]
				computed[key] = {
					get = function(object: TextNode): unknown
						local active = changing[#changing]
						if active ~= nil then
							table.insert(reads, `{environment.nameOf(object)}.{property} read in the {active} signal`)
						end
						return if inner then inner(object) else nil
					end,
					writable = true,
				}
			end
		end
	end
	local verify = ({ lute = Lute, roblox = VerifyRoblox } :: unknown) :: Headless.Verify<unknown>
	local world, made = Headless.world(verify, {
		layout = settings.layout,
		computed = computed,
		methods = methods,
		robloxScript = settings.robloxScript,
		lenientProperties = settings.lenientProperties,
		selectionNeedsPlayerGui = settings.selectionNeedsPlayerGui,
	})
	local bridge = (made :: unknown) :: VerifyRoblox.FixtureBridge
	environment = (bridge.environment :: unknown) :: Environment
	environments[environment] = true
	if settings.guardLayoutReads then
		local simulated = bridge.environment
		local poke = simulated.poke
		simulated.poke = function(object: VerifyRoblox.Instance, key: string, value: unknown)
			if not LAYOUT_KEYS[key] then
				poke(object, key, value)
				return
			end
			table.insert(changing, `{simulated.nameOf(object)}.{key}`)
			local ok, failure = pcall(poke, object, key, value)
			table.remove(changing)
			if not ok then
				error(failure, 0)
			end
		end
	end
	local engine = (bridge.engine :: unknown) :: Engine
	local made = world.new :: unknown
	engine.new = made :: typeof(engine.new)
	engine.environment = environment
	engine.census = world.census
	engine.stepPhase = world.stepPhase
	engine.rejectedSelections = function(): { Instance }
		local targets: { Instance } = {}
		for _, rejection in assert(bridge.ui).rejectedSelections() do
			table.insert(targets, (rejection.target :: unknown) :: Instance)
		end
		return targets
	end
	engine.onWrite = function(listener: WriteListener): VerifyRoblox.Connection
		return bridge.observe(function(event)
			if event.operation == "setProperty" or event.operation == "setParent" then
				listener((event.object :: unknown) :: Instance, event.member or "Parent", event.value)
			end
		end)
	end
	engine.layoutReadsInChange = function(): { string }
		return table.clone(reads)
	end
	engine.types = table.clone(types)
	return engine, bridge
end
local function checked(value: unknown, class: string, level: number): unknown
	if value == nil then
		error(`expected a {class}, got nil`, level + 1)
	end
	local node = VerifyRoblox.assertInstance(value)
	if not node:IsA(class) then
		error(`expected a {class}, got the {node.ClassName} {tostring(node.Name)}`, level + 1)
	end
	return value
end

local function maybe(value: unknown, class: string): unknown
	return if value == nil then nil else checked(value, class, 2)
end

local function as(value: unknown, class: string): unknown
	return checked(value, class, 2)
end

local function find(root: Instance?, name: string): Instance?
	if root == nil or root.Name == name then
		return root
	end
	for _, child in root:GetChildren() do
		local found = find(child, name)
		if found then
			return found
		end
	end
	return nil
end

local function present(root: Instance?, name: string, class: string, level: number): unknown
	local node = find(root, name)
	if node == nil then
		error(`{name} is not in the tree`, level + 1)
	end
	return checked(node, class, level + 1)
end

local function get(root: Instance?, name: string, class: string): unknown
	return present(root, name, class, 2)
end

local function all(root: Instance?, name: string, class: string): { unknown }
	local found: { unknown } = {}
	if root == nil then
		return found
	end
	if root.Name == name then
		table.insert(found, checked(root, class, 2))
	end
	for _, node in root:GetDescendants() do
		if node.Name == name then
			table.insert(found, checked(node, class, 2))
		end
	end
	return found
end

local function action(root: Instance?, name: string): InputAction?
	if root == nil then
		return nil
	end
	for _, node in root:GetDescendants() do
		if node:IsA("InputContext") and node.Name == "Facet" .. name and node.Enabled then
			local found = node:FindFirstChild(name)
			assert(found == nil or found:IsA("InputAction"), `{name} is not an InputAction`)
			return found
		end
	end
	return nil
end

local function fire(signal: Signal, ...: unknown)
	signal:Fire(...)
end

local function isDestroyed(node: Destroyable): boolean
	return node:isDestroyed()
end

local function mount(runtime: Runtime, build: () -> Instance, target: Instance, class: string): (() -> (), unknown)
	local stop, node = runtime.mount(build, target)
	return stop, checked(node, class, 2)
end

local function extend(base: { [string]: unknown }, extra: Fields?): { [string]: unknown }
	local fields: Fields = extra or {}
	for key, value in fields do
		base[key] = value
	end
	return base
end

local function double(node: Double): Double
	return node
end

local function within(screen: Instance)
	return {
		get = function(name: string, class: string, root: Instance?): unknown
			return present(root or screen, name, class, 2)
		end,
		all = function(name: string, class: string, root: Instance?): { unknown }
			return all(root or screen, name, class)
		end,
	}
end

local function capture(build: (...unknown) -> unknown): ((...unknown) -> unknown, () -> unknown)
	local built: { result: unknown }? = nil
	return function(...: unknown): unknown
		local result = build(...)
		built = { result = result }
		return result
	end, function(): unknown
		return assert(built, "nothing was built").result
	end
end

local function insets(padding: UIPadding): { [string]: UDim }
	return {
		Left = padding.PaddingLeft,
		Right = padding.PaddingRight,
		Top = padding.PaddingTop,
		Bottom = padding.PaddingBottom,
	}
end

local function selectionBehavior(node: GuiBase2d): { [string]: Enum.SelectionBehavior }
	return {
		Up = node.SelectionBehaviorUp,
		Down = node.SelectionBehaviorDown,
		Left = node.SelectionBehaviorLeft,
		Right = node.SelectionBehaviorRight,
	}
end

local function same(value: unknown): unknown
	return value
end

local function method(target: { [string]: unknown }, name: string): unknown
	return assert(target[name], `no {name}`)
end

local function fields(value: unknown): unknown
	assert(type(value) == "table", "expected fixture fields")
	return value
end

local function invoke(target: (...unknown) -> ...unknown, ...: unknown): ...unknown
	return target(...)
end

local nodes = {
	named = invoke,
	translator = same,
	bag = fields,
	fixtures = function()
		return require("./fixture_modules")
	end,
	invoke = invoke,
	fields = fields,
	capture = capture,
	insets = insets,
	selectionBehavior = selectionBehavior,
	context = same,
	service = same,
	signal = same,
	method = method,
	merge = extend,
	extend = extend,
	within = within,
	double = double,
	mount = mount,
	as = as,
	maybe = maybe,
	get = get,
	all = all,
	find = find,
	action = action,
	fire = fire,
	isDestroyed = isDestroyed,
}

return { new = new, connections = connections, types = types, nodes = (table.freeze(nodes) :: unknown) :: Nodes }
