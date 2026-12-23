--!strict

export type Object = {
	IsA: (self: Object, className: string) -> boolean,
	GetPropertyChangedSignal: (self: Object, property: string) -> unknown,
}

export type PhaseSignal = { Fire: (self: PhaseSignal, delta: number) -> () }

export type Engine = {
	destroy: (object: unknown) -> (),
	phase: ((name: string, priority: number?) -> PhaseSignal)?,
}

export type Environment = {
	createEngineInstance: (className: string) -> Object,
	poke: (object: Object, key: string, value: unknown) -> (),
	step: (seconds: number) -> (),
	isAlive: (object: Object) -> boolean,
	childrenOf: (object: Object) -> { Object },
	nameOf: (object: Object) -> string,
	newSignal: () -> PhaseSignal,
	onClone: (listener: (original: Object, copy: Object) -> ()) -> unknown,
}

export type Accounting = { objects: number, connections: number }

export type Bridge = {
	environment: Environment,
	engine: Engine,
	accounting: () -> Accounting,
}

export type Library = {
	Vector2: { zero: unknown, new: (x: number, y: number) -> unknown },
	Enum: { UserInputType: { None: unknown } },
	[string]: unknown,
}

export type ClassDouble = {
	properties: { [string]: unknown }?,
	methods: { [string]: unknown }?,
	events: { string }?,
}

export type FixtureOptions = {
	classes: { [string]: ClassDouble },
	defaultProperty: (className: string, key: string) -> unknown,
	handlerErrors: string,
	functionDoubles: boolean,
	undeclaredReads: string,
	undeclaredWrites: boolean,
	computed: { [string]: unknown },
	layout: unknown,
	ui: {
		measureBounds: boolean?,
		measureText: boolean?,
		selection: string,
		requirePlayerGui: boolean,
		methods: { [string]: unknown },
	},
}

export type Verify<Snapshot> = {
	lute: { fixture: { load: () -> Snapshot, bridge: (snapshot: Snapshot, options: FixtureOptions) -> Bridge } },
	roblox: {
		reflectionSnapshot: { library: (snapshot: Snapshot) -> Library },
		typeName: (value: unknown) -> string,
	},
}

export type Options = {
	layout: unknown?,
	computed: { [string]: unknown }?,
	methods: { [string]: unknown }?,
	robloxScript: boolean?,
	lenientProperties: boolean?,
	selectionNeedsPlayerGui: boolean?,
}

export type Census = { live: number, connections: number }
export type Services = { GuiService: Object, UserInputService: Object }

export type World = {
	read engine: Engine,
	read environment: Environment,
	read types: Library,
	read services: () -> Services,
	read new: (className: string) -> Object,
	read step: (seconds: number, frames: number?) -> (),
	read stepPhase: (name: string, seconds: number) -> (),
	read census: () -> Census,
}

export type Cell = { set: (self: Cell, value: boolean) -> () }
export type Runtime = { dispose: (self: Runtime) -> () }
export type App = {
	UI: unknown,
	mount: (component: () -> unknown) -> () -> (),
	dispose: () -> (),
}
export type Facet = {
	Compose: { cell: (initial: boolean) -> Cell },
	Roblox: { createRuntime: (engine: unknown) -> Runtime },
	app: (options: { [string]: unknown }) -> App,
}

export type Screen = (UI: unknown, presented: Cell, app: App) -> unknown
export type AppOverrides = { onError: ((problem: unknown) -> ())?, [string]: unknown }
export type MountOptions = {
	settle: number?,
	frames: number?,
	app: AppOverrides?,
}
export type MountResult = {
	name: string,
	ok: boolean,
	failures: { string },
	leaked: Census,
}
export type MountReport = {
	read ok: boolean,
	read results: { MountResult },
	read failures: { string },
	read text: string,
}

local BEFORE_CLOCK = table.freeze({ "RenderStep", "PreRender", "PreAnimation", "PreSimulation", "PostSimulation" })

local function emptyResults(): { unknown }
	return {}
end

local function unpressed(): boolean
	return false
end

local function emptyText(): string
	return ""
end

local function noOffsets(): { [string]: number }
	return { top = 0, left = 0, bottom = 0, right = 0 }
end

local function classDoubles(
	library: Library,
	environment: () -> Environment,
	robloxScript: boolean
): { [string]: ClassDouble }
	local Vector2 = library.Vector2
	type Entry = { Key: string, Source: string, Values: { [string]: string } }
	local localization: { [unknown]: { Entry } } = setmetatable({}, { __mode = "ks" })
	local inputMethods: { [string]: unknown } = {
		GetMouseLocation = function(): unknown
			return Vector2.new(-1, -1)
		end,
		IsKeyDown = unpressed,
		IsMouseButtonPressed = unpressed,
		IsGamepadButtonDown = unpressed,
		GetKeysPressed = emptyResults,
		GetMouseButtonsPressed = emptyResults,
		GetNavigationGamepads = emptyResults,
		GetConnectedGamepads = emptyResults,
		GetGamepadState = emptyResults,
		GetImageForKeyCode = emptyText,
		GetStringForKeyCode = emptyText,
		GetLastInputType = function(): unknown
			return library.Enum.UserInputType.None
		end,
	}
	local hitMethods: { [string]: unknown } = { GetGuiObjectsAtPosition = emptyResults }
	local guiProperties: { [string]: unknown } = {
		PreferredTransparency = 1,
		GuiNavigationEnabled = true,
		AutoSelectGuiEnabled = true,
		TouchControlsEnabled = true,
	}
	local guiMethods: { [string]: unknown } = {
		GetGuiInset = function(): (unknown, unknown)
			return Vector2.zero, Vector2.zero
		end,
		GetInsetArea = function()
			error("the unit fixture has no measured inset area", 0)
		end,
	}
	local classes: { [string]: ClassDouble } = {
		Instance = {
			methods = {
				isDestroyed = function(object: Object): boolean
					return not environment().isAlive(object)
				end,
			},
		},
		LocalizationTable = {
			methods = {
				SetEntries = function(object: unknown, entries: { Entry })
					localization[object] = entries
				end,
				GetTranslator = function(object: unknown, locale: string)
					return {
						FormatByKey = function(_self: unknown, key: string, arguments: { [string]: unknown }): string
							for _, entry in assert(localization[object]) do
								if entry.Key == key then
									return (
										string.gsub(
											entry.Values[locale] or entry.Source,
											"{([%w_]+)}",
											function(name: string): string
												return tostring(arguments[name])
											end
										)
									)
								end
							end
							error("Unknown localization key: " .. key)
						end,
					}
				end,
			},
		},
		UserInputService = { methods = inputMethods },
		BasePlayerGui = { methods = hitMethods },
		LayerCollector = { methods = hitMethods },
		GuiService = { properties = guiProperties, methods = guiMethods },
	}
	if robloxScript then
		local gui = table.clone(guiProperties)
		gui.SelectedCoreObject = false
		local guiCalls = table.clone(guiMethods)
		guiCalls.GetSafeZoneOffsets = noOffsets
		classes.GuiService = { properties = gui, methods = guiCalls, events = { "SafeZoneOffsetsChanged" } }
		classes.UserInputService = {
			methods = inputMethods,
			properties = {
				StatusBarSize = Vector2.zero,
				BottomBarSize = Vector2.zero,
				NavBarSize = Vector2.zero,
				RightBarSize = Vector2.zero,
			},
		}
	end
	return classes
end

local function world<Snapshot>(verify: Verify<Snapshot>, options: Options?): (World, Bridge)
	local settings: Options = options or {}
	local snapshot = verify.lute.fixture.load()
	local library = verify.roblox.reflectionSnapshot.library(snapshot)
	local Vector2 = library.Vector2
	local types = table.clone(library)
	types.typeof = verify.roblox.typeName
	local made: Environment? = nil
	local function environment(): Environment
		return assert(made, "Facet headless: the engine is not ready")
	end
	local methods: { [string]: unknown } = {
		["Instance.GetStyled"] = function(object: { [string]: unknown }, property: string): unknown
			return object[property]
		end,
		["Instance.GetStyledPropertyChangedSignal"] = function(object: Object, property: string): unknown
			return object:GetPropertyChangedSignal(property)
		end,
		["UIPageLayout.JumpTo"] = function(object: Object, page: unknown)
			environment().poke(object, "CurrentPage", page)
		end,
	}
	if settings.methods then
		for name, method in settings.methods do
			methods[name] = method
		end
	end
	local measured: boolean? = nil
	if settings.layout == nil then
		measured = false
	end
	local bridge = verify.lute.fixture.bridge(snapshot, {
		classes = classDoubles(library, environment, settings.robloxScript == true),
		defaultProperty = function(_className: string, key: string): unknown
			return if key == "AbsoluteSize"
					or key == "AbsolutePosition"
					or key == "AbsoluteContentSize"
				then Vector2.zero
				else nil
		end,
		handlerErrors = "raise",
		functionDoubles = true,
		undeclaredReads = "nil",
		undeclaredWrites = settings.lenientProperties == true,
		computed = settings.computed or {},
		layout = settings.layout,
		ui = {
			measureBounds = measured,
			measureText = measured,
			selection = "ignore",
			requirePlayerGui = settings.selectionNeedsPlayerGui == true,
			methods = methods,
		},
	})
	local live = bridge.environment
	made = live
	live.onClone(function(_original: Object, copy: Object)
		if copy:IsA("ViewportFrame") then
			live.poke(copy, "CurrentCamera", nil)
		end
	end)
	local function new(className: string): Object
		local object = live.createEngineInstance(className)
		if object:IsA("GuiBase2d") then
			live.poke(object, "AbsoluteSize", Vector2.zero)
			live.poke(object, "AbsolutePosition", Vector2.zero)
		end
		return object
	end
	type Phase = { name: string, priority: number, signal: PhaseSignal }
	local phases: { Phase } = {}
	bridge.engine.phase = function(name: string, priority: number?): PhaseSignal
		local order = priority or 0
		for _, phase in phases do
			if phase.name == name and phase.priority == order then
				return phase.signal
			end
		end
		local created: Phase = { name = name, priority = order, signal = live.newSignal() }
		local at = #phases + 1
		for index, phase in phases do
			if phase.priority > order then
				at = index
				break
			end
		end
		table.insert(phases, at, created)
		return created.signal
	end
	local function stepPhase(name: string, seconds: number)
		for _, phase in table.clone(phases) do
			if phase.name == name then
				phase.signal:Fire(seconds)
			end
		end
	end
	local services: Services? = nil
	return table.freeze({
		engine = bridge.engine,
		environment = live,
		types = types,
		services = function(): Services
			local known = services
			if known then
				return known
			end
			local created: Services = { GuiService = new("GuiService"), UserInputService = new("UserInputService") }
			services = created
			return created
		end,
		new = new,
		step = function(seconds: number, frames: number?)
			local count = math.max(1, frames or 1)
			local delta = seconds / count
			for _ = 1, count do
				for _, name in BEFORE_CLOCK do
					stepPhase(name, delta)
				end
				live.step(delta)
				stepPhase("Heartbeat", delta)
			end
		end,
		stepPhase = stepPhase,
		census = function(): Census
			local accounting = bridge.accounting()
			return { live = accounting.objects, connections = accounting.connections }
		end,
	}),
		bridge
end

local function describe(failure: unknown): string
	return if type(failure) == "string" then failure else tostring(failure)
end

local function mountOne(facet: Facet, at: World, name: string, build: Screen, options: MountOptions): MountResult
	local failures: { string } = {}
	local settle = options.settle or 1
	local frames = options.frames or 8
	local services = at.services()
	local before = at.census()
	local parent = at.new("Folder")
	local runtime = facet.Roblox.createRuntime(at.engine)
	local appOptions: { [string]: unknown } = { services = services, motionLevel = "none" }
	if options.app then
		for key, value in options.app do
			appOptions[key] = value
		end
	end
	appOptions.runtime = runtime
	appOptions.types = at.types
	appOptions.parent = parent
	local report = if options.app then options.app.onError else nil
	appOptions.onError = function(problem: unknown)
		table.insert(failures, `{name}: a surface failed to build: {describe(problem)}`)
		if report then
			report(problem)
		end
	end
	local app: App? = nil
	local ran, failure = pcall(function()
		local made = facet.app(appOptions)
		app = made
		local presented = facet.Compose.cell(false)
		local stop = made.mount(function(): unknown
			local built = build(made.UI, presented, made)
			if built == nil then
				error("the screen function returned nothing; return the Instance that it builds", 0)
			end
			return built
		end)
		local stepped, stepFailure = pcall(function()
			at.step(settle, frames)
			presented:set(true)
			at.step(settle, frames)
			presented:set(false)
			at.step(settle, frames)
		end)
		stop()
		if not stepped then
			error(stepFailure, 0)
		end
	end)
	if not ran then
		table.insert(failures, `{name}: the screen failed: {describe(failure)}`)
	end
	if app then
		local disposed, disposeFailure = pcall(app.dispose)
		if not disposed then
			table.insert(failures, `{name}: app.dispose failed: {describe(disposeFailure)}`)
		end
	end
	local released, releaseFailure = pcall(runtime.dispose, runtime)
	if not released then
		table.insert(failures, `{name}: runtime:dispose failed: {describe(releaseFailure)}`)
	end
	local left: { string } = {}
	for _, child in at.environment.childrenOf(parent) do
		table.insert(left, at.environment.nameOf(child))
	end
	if #left > 0 then
		table.insert(failures, `{name}: {#left} object(s) stayed under the mount parent: {table.concat(left, ", ")}`)
	end
	at.engine.destroy(parent)
	local after = at.census()
	local leaked: Census = { live = after.live - before.live, connections = after.connections - before.connections }
	if leaked.live ~= 0 then
		table.insert(failures, `{name}: {leaked.live} object(s) were still alive after teardown`)
	end
	if leaked.connections ~= 0 then
		table.insert(failures, `{name}: {leaked.connections} connection(s) were still connected after teardown`)
	end
	return { name = name, ok = #failures == 0, failures = failures, leaked = leaked }
end

local function mountEach(facet: Facet, at: World, screens: { [string]: Screen }, options: MountOptions?): MountReport
	local settings: MountOptions = options or {}
	local names: { string } = {}
	for name in screens do
		table.insert(names, name)
	end
	table.sort(names)
	local results: { MountResult } = {}
	local failures: { string } = {}
	local lines: { string } = {}
	for _, name in names do
		local result = mountOne(facet, at, name, screens[name], settings)
		table.insert(results, result)
		if result.ok then
			table.insert(lines, `ok {name}`)
		else
			for _, failure in result.failures do
				table.insert(failures, failure)
				table.insert(lines, `FAILED {failure}`)
			end
		end
	end
	if #names == 0 then
		table.insert(failures, "no screens: pass { Name = function(UI, presented) ... end }")
		table.insert(lines, `FAILED {failures[1]}`)
	end
	return table.freeze({
		ok = #failures == 0,
		results = results,
		failures = failures,
		text = table.concat(lines, "\n"),
	})
end

return table.freeze({
	world = world,
	mountEach = mountEach,
})
