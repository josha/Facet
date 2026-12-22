--!strict

local Lute = require("@verify/src/lute")
local VerifyRoblox = require("@verify/src/roblox")
local Shared = require("../../src/ui/types")
local ComposeRoblox = require("../../src/vendor/compose/src/roblox")
local Headless = require("../../src/headless")
export type Signal<A... = ...unknown> = ComposeRoblox.Signal<A...> & {
	Fire: (self: any, A...) -> (),
}
type WriteListener = (any, string, any) -> ()
export type Engine = {
	environment: VerifyRoblox.Environment,
	new: (string) -> any,
	clock: () -> number,
	typeName: (unknown) -> string,
	destroy: (unknown) -> (),
	propertyChanged: (unknown, string) -> Signal<()>,
	datatypes: typeof(((nil :: unknown) :: ComposeRoblox.Engine).datatypes),
	readCFrame: typeof(((nil :: unknown) :: ComposeRoblox.Engine).readCFrame),
	heartbeat: Signal<number>,
	types: Shared.RobloxTypes,
	rejectedSelections: () -> { any },
	census: () -> { live: number, connections: number },
	stepPhase: (name: string, seconds: number) -> (),
	onWrite: (WriteListener) -> any,
	layoutReadsInChange: () -> { string },
}
export type Options = {
	layout: VerifyRoblox.UiLayoutOptions?,
	measureText: ((any) -> any)?,
	textFits: ((any) -> any)?,
	getStyled: ((any, string) -> any)?,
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

local environments: { [VerifyRoblox.Environment]: boolean } = {}
setmetatable(environments, { __mode = "k" })
local function owner<T>(probe: (VerifyRoblox.Environment) -> T): T
	for environment in pairs(environments) do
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

local function connections(signal: any): number
	return owner(function(environment)
		return environment.connectionsOf(signal)
	end)
end

local function new(options: Options?): (Engine, VerifyRoblox.FixtureBridge)
	local settings: Options = options or {}
	local environment: VerifyRoblox.Environment
	local computed: { [string]: any } = {}
	for _, class in { "TextLabel", "TextButton", "TextBox" } do
		if settings.measureText then
			computed[class .. ".TextBounds"] = { get = settings.measureText, writable = true }
		end
		if settings.textFits then
			computed[class .. ".TextFits"] = { get = settings.textFits, writable = true }
		end
	end
	local methods: { [string]: any } = {}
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
				local measured = computed[key]
				local inner: ((unknown) -> unknown)? = if measured then measured.get else nil
				computed[key] = {
					get = function(object: VerifyRoblox.Instance): unknown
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
	local world, made = Headless.world({ lute = Lute, roblox = VerifyRoblox } :: any, {
		layout = settings.layout,
		computed = computed,
		methods = methods,
		robloxScript = settings.robloxScript,
		lenientProperties = settings.lenientProperties,
		selectionNeedsPlayerGui = settings.selectionNeedsPlayerGui,
	})
	local bridge = (made :: any) :: VerifyRoblox.FixtureBridge
	environment = bridge.environment
	environments[environment] = true
	if settings.guardLayoutReads then
		local poke = environment.poke
		environment.poke = function(object: VerifyRoblox.Instance, key: string, value: unknown)
			if not LAYOUT_KEYS[key] then
				poke(object, key, value)
				return
			end
			table.insert(changing, `{environment.nameOf(object)}.{key}`)
			local ok, failure = pcall(poke, object, key, value)
			table.remove(changing)
			if not ok then
				error(failure, 0)
			end
		end
	end
	local engine: any = bridge.engine
	engine.new = world.new
	engine.environment = environment
	engine.census = world.census
	engine.stepPhase = world.stepPhase
	engine.rejectedSelections = function()
		local targets = {}
		for _, rejection in assert(bridge.ui).rejectedSelections() do
			table.insert(targets, rejection.target)
		end
		return targets
	end
	engine.onWrite = function(listener: WriteListener)
		return bridge.observe(function(event: any)
			if event.operation == "setProperty" or event.operation == "setParent" then
				listener(event.object, event.member or "Parent", event.value)
			end
		end)
	end
	engine.layoutReadsInChange = function(): { string }
		return table.clone(reads)
	end
	engine.types = table.clone(types)
	return engine :: Engine, bridge
end
return { new = new, connections = connections, types = types }
