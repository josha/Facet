--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local ThemeTypes = require("./theme_types")
local adaptive = require("./adaptive")
local motion = require("./motion")
local freeze = require("./freeze")
local gameplayHold = require("./gameplay_hold")
local displayScale = require("./theme_distance")
local safeArea = require("./safe_area")

local function enumName(value: unknown, fallback: string): string
	if typeof(value) == "EnumItem" then
		return value.Name
	end
	return fallback
end

return function(
	ctx: Shared.Context,
	watched: <N, T>(N?, (N) -> ComposeTypes.ReadOnlyValue<T>, T) -> ComposeTypes.ReadOnlyValue<T>
): (Env.EnvironmentSource?) -> Env.Environment
	local Compose = ctx.Compose
	local config = ctx.config
	local runtime = ctx.runtime
	local V2 = ctx.types.Vector2

	local function layoutSize(node: GuiBase2d): ComposeTypes.ReadOnlyValue<Vector2>
		assert(
			Compose.currentOwner() ~= nil,
			"Facet environment.layoutSize must run inside a component or Compose owner"
		)
		local measured = ctx.layoutSize(node)
		local held: Vector2? = nil
		return Compose.formula(function(use: ComposeTypes.Use): Vector2
			local size = use(measured)
			local previous = held
			local at: Instance? = node
			while at do
				local zoom: unknown = at:GetAttribute("FacetTransitionZoom")
				if previous and type(zoom) == "number" and zoom ~= 1 then
					return previous
				end
				at = at.Parent
			end
			held = size
			return size
		end)
	end
	local windowFocus = Compose.createSharedResource(function(): (ComposeTypes.ReadOnlyValue<boolean>, () -> ())
		local focused = Compose.cell(true)
		local owner = Compose.createRootOwner(function()
			local parent = config.inputParent
			local window = if parent and parent:IsA("PluginGui") then parent else config.userInputService
			if window then
				runtime.connect(window, "WindowFocusReleased", function()
					focused:set(false)
				end)
				runtime.connect(window, "WindowFocused", function()
					focused:set(true)
				end)
			end
		end, runtime.reactor)
		return focused, owner.dispose
	end)
	local function build(source: Env.EnvironmentSource?): Env.Environment
		local node: Instance? = source
		if node == nil then
			local world = config.services.Workspace
			node = if world then world.CurrentCamera else nil
		end
		local screenSize = if node and node:IsA("GuiBase2d")
			then watched(node, ctx.observe.AbsoluteSize, V2.zero)
			elseif node and node:IsA("Camera") then watched(node, ctx.observe.ViewportSize, V2.zero)
			else Compose.cell(V2.zero)
		local unit = if node and node:IsA("GuiBase2d") then ctx.layoutUnit(node) else nil
		local forced = if source == nil and config.environment then config.environment.viewportSize else nil
		local last: Vector2 = V2.zero
		local viewportSize: ComposeTypes.ReadOnlyValue<Vector2> = Compose.formula(
			function(use: ComposeTypes.Use): Vector2
				local size = ctx.read(forced, use)
				if size == nil then
					local native = use(screenSize)
					size = if unit and typeof(native) == "Vector2" then native / use(unit) else native
				end
				if typeof(size) == "Vector2" and size.X >= 2 and size.Y >= 2 then
					last = size
				end
				return last
			end
		)
		local function derived<T>(body: (ComposeTypes.Use) -> T): ComposeTypes.ReadOnlyValue<T>
			return Compose.formula(body)
		end
		local function matches<T>(source: ComposeTypes.ReadOnlyValue<T>, wanted: T): ComposeTypes.ReadOnlyValue<boolean>
			return derived(function(use: ComposeTypes.Use): boolean
				return use(source) == wanted
			end)
		end
		local viewportWidth = derived(function(use: ComposeTypes.Use): number
			return use(viewportSize).X
		end)
		local viewportHeight = derived(function(use: ComposeTypes.Use): number
			return use(viewportSize).Y
		end)
		local tenFoot = ctx.tenFoot()
		local sizeClass = derived(function(use: ComposeTypes.Use): Env.SizeClass
			local class: Env.SizeClass = adaptive.sizeClass(use(viewportWidth))
			return if class == "wide" and tenFoot(use) then "regular" else class
		end)
		local heightClass = derived(function(use: ComposeTypes.Use): Env.HeightClass
			local class: Env.HeightClass = adaptive.heightClass(use(viewportHeight))
			return if class == "tall" and tenFoot(use) then "medium" else class
		end)
		local function atLeast(target: Env.SizeClass): ComposeTypes.ReadOnlyValue<boolean>
			local wanted: Env.SizeClass = target
			assert(
				target == "compact" or target == "regular" or target == "wide",
				"Facet environment.atLeast expects compact, regular or wide"
			)
			return derived(function(use: ComposeTypes.Use): boolean
				local current = use(sizeClass)
				return adaptive.sizeClassAtLeast(current, wanted)
			end)
		end
		local gui = config.guiService
		local input = config.userInputService
		local primaryInput = ctx.effectiveInput()
		local mouse = watched(input, ctx.observe.MouseEnabled, false)
		local touch = watched(input, ctx.observe.TouchEnabled, false)
		local gamepad = watched(input, ctx.observe.GamepadEnabled, false)
		local keyboard = watched(input, ctx.observe.KeyboardEnabled, false)
		local interactionClasses = derived(function(use: ComposeTypes.Use): Env.InteractionClasses
			local classes: Env.InteractionClasses = {
				primary = "pointer",
				pointer = use(mouse) == true,
				touch = use(touch) == true,
				gamepad = use(gamepad) == true,
				keyboard = use(keyboard) == true,
			}
			local primary = primaryInput(use)
			classes.primary = if primary == "Touch"
				then "touch"
				elseif primary == "Gamepad" then "gamepad"
				else "pointer"
			if classes.primary == "pointer" then
				classes.pointer = true
			elseif classes.primary == "touch" then
				classes.touch = true
			else
				classes.gamepad = true
			end
			return freeze(classes)
		end)
		local effectiveInput = derived(function(use: ComposeTypes.Use): "Touch" | "Gamepad" | "KeyboardAndMouse"
			return primaryInput(use)
		end)
		local displayRaw = watched(gui, ctx.observe.ViewportDisplaySize, nil)
		local displaySize = derived(function(use: ComposeTypes.Use): Env.DisplaySize
			local name = enumName(use(displayRaw), "Medium")
			return if name == "Small" or name == "Large" then name else "Medium"
		end)
		local textRaw = watched(gui, ctx.observe.PreferredTextSize, nil)
		local preferredTextSize = derived(function(use: ComposeTypes.Use): string
			return enumName(use(textRaw), "Medium")
		end)
		local topbar = watched(gui, ctx.observe.TopbarInset, nil)
		local topbarInset = derived(function(use: ComposeTypes.Use): Rect
			local inset = use(topbar)
			return if typeof(inset) == "Rect" then inset else ctx.types.Rect.new()
		end)
		local topbarControlDiameter = derived(function(use: ComposeTypes.Use): number
			use(viewportSize)
			local nativeTenFoot = false
			if gui then
				local service = gui
				local ok, value = pcall(function()
					return service:IsTenFootInterface()
				end)
				nativeTenFoot = ok and value == true
			end
			return math.round(use(topbarInset).Height * (if nativeTenFoot then 0.5 else 0.75))
		end)
		local bars = safeArea.bars(ctx, input)
		local zoneRevision = safeArea.zoneRevision(ctx, gui)
		local safeInsets = derived(function(use: ComposeTypes.Use): Env.SafeInsets
			use(screenSize)
			use(viewportSize)
			use(topbar)
			use(zoneRevision)
			return safeArea.insets(ctx, gui, bars, use)
		end)
		local overscan = derived(function(use: ComposeTypes.Use): Env.SafeInsets
			local authored =
				ctx.read<<Env.SafeInsets | "none"?>>(config.environment and config.environment.overscanInsets, use)
			if authored == "none" or (authored == nil and not tenFoot(use)) then
				return freeze({ top = 0, left = 0, bottom = 0, right = 0 })
			end
			if type(authored) == "table" then
				return freeze(table.clone(authored))
			end
			local size = use(viewportSize)
			return adaptive.overscanInsets(size.X, size.Y)
		end)
		local level = motion.level(ctx)
		local isTenFoot = derived(function(use: ComposeTypes.Use): boolean
			return tenFoot(use)
		end)
		local metricScale = derived(function(use: ComposeTypes.Use): number
			local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(config.theme, use)
			return displayScale.resolutionScale(package) * (if use(isTenFoot) then adaptive.TEN_FOOT_SCALE else 1)
		end)
		local function textFactor(role: string, use: ComposeTypes.Use): number
			local path = `typography.{role}.size`
			local authored = ctx.metric(path, use, true)
			local chosen = ctx.metric(path, use)
			use(preferredTextSize)
			local engine = 1
			local service = config.services.TextService
			if service and authored > 0 then
				local ok, bounds = pcall(function()
					return service:GetTextSize("Mg", authored, ctx.types.Enum.Font.SourceSans, V2.new(100000, 100000))
				end)
				if ok and typeof(bounds) == "Vector2" and bounds.Y > 0 then
					engine = math.max(1, bounds.Y / authored)
				end
			end
			return engine * (if authored > 0 then chosen / authored else 1)
		end
		local function scaled(value: number | string, relativeTo: string?): ComposeTypes.ReadOnlyValue<number>
			assert(
				relativeTo == nil
					or (type(relativeTo) == "string" and pcall(ctx.metric, `typography.{relativeTo}.size`, nil, nil)),
				"Facet environment.scaled relativeTo must be a type role"
			)
			if type(value) == "string" then
				ctx.metric(value)
				return derived(function(use: ComposeTypes.Use): number
					local length = ctx.metric(value, use)
					return if relativeTo then length * textFactor(relativeTo, use) else length
				end)
			end
			assert(
				type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge,
				"Facet environment.scaled expects a finite number or a theme metric path"
			)
			return derived(function(use: ComposeTypes.Use): number
				local length = value * use(metricScale)
				return if relativeTo then length * textFactor(relativeTo, use) else length
			end)
		end
		local environment: Env.Environment = freeze({
			viewportSize = viewportSize,
			viewportWidth = viewportWidth,
			viewportHeight = viewportHeight,
			sizeClass = sizeClass,
			heightClass = heightClass,
			orientation = derived(function(use: ComposeTypes.Use): Env.Orientation
				local size = use(viewportSize)
				return adaptive.orientationFor(size.X, size.Y)
			end),
			isCompact = matches(sizeClass, "compact"),
			isRegular = matches(sizeClass, "regular"),
			isWide = matches(sizeClass, "wide"),
			isRegularOrWider = atLeast("regular"),
			isShort = matches(heightClass, "short"),
			isTall = matches(heightClass, "tall"),
			thumbTarget = derived(function(use: ComposeTypes.Use): number
				local size = use(viewportSize)
				local short = math.min(size.X, size.Y)
				return ctx.metric(if short <= 500 then "targetSizes.thumb" else "targetSizes.thumbLarge", use)
			end),
			isLandscape = derived(function(use: ComposeTypes.Use): boolean
				local size = use(viewportSize)
				return size.X > size.Y
			end),
			axis = derived(function(use: ComposeTypes.Use): "x" | "y"
				return adaptive.axisFor(use(viewportWidth))
			end),
			atLeast = atLeast,
			interactionClasses = interactionClasses,
			effectiveInput = effectiveInput,
			displaySize = displaySize,
			isTenFoot = isTenFoot,
			viewingDistanceSource = derived(function(use: ComposeTypes.Use): "authored" | "inferred"
				return if ctx.viewingDistance(use) == "automatic" then "inferred" else "authored"
			end),
			metricScale = metricScale,
			scaled = scaled,
			layoutSize = layoutSize,
			overscanInsets = overscan,
			navPlacement = derived(function(use: ComposeTypes.Use): adaptive.NavPlacement
				return adaptive.navPlacement({
					sizeClass = use(sizeClass),
					heightClass = use(heightClass),
					primary = use(interactionClasses).primary,
					displaySize = use(displaySize),
					tenFoot = use(isTenFoot),
				})
			end),
			safeInsets = safeInsets,
			topbarInset = topbarInset,
			topbarControlDiameter = topbarControlDiameter,
			gameplaySuspended = gameplayHold.suspended(ctx),
			ownsInput = gameplayHold.owned(ctx),
			windowFocused = windowFocus(),
			preferredTextSize = preferredTextSize,
			reducedMotion = derived(function(use: ComposeTypes.Use): boolean
				return level(use) ~= "normal"
			end),
			motionLevel = derived(function(use: ComposeTypes.Use): Shared.MotionLevel
				return level(use)
			end),
		})
		return environment
	end

	local current: Env.Environment? = nil
	local acquire = Compose.createSharedResource(function(): (Env.Environment, () -> ())
		local built: Env.Environment? = nil
		local scope = Compose.createRootOwner(function()
			built = build(nil)
		end, runtime.reactor)
		local environment = assert(built)
		current = environment
		return environment,
			function()
				if current == environment then
					current = nil
				end
				scope.dispose()
			end
	end)
	return function(source: Env.EnvironmentSource?): Env.Environment
		local owned = Compose.currentOwner() ~= nil
		if source == nil and not owned and current ~= nil then
			return current
		end
		assert(
			owned,
			"Facet UI.environment must run inside a component or Compose owner. Call it once at the top of the component and read its fields with use()."
		)
		if source == nil then
			return acquire()
		end
		return build(source)
	end
end
