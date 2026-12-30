--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")
local adaptive = require("./adaptive")
local support = require("./theme_support")

local function always<T>(value: T): () -> T
	return function()
		return value
	end
end

return function(
	ctx: Shared.Context,
	config: Shared.Config,
	themes: Theme.Themes,
	preview: Shared.EnvironmentPreview,
	metricAt: (unknown, string) -> number?,
	setDistance: ((ComposeTypes.Use?) -> boolean) -> ()
)
	local Compose = ctx.Compose
	function ctx.pointerOnly(): (ComposeTypes.Use?) -> boolean
		local input = config.userInputService
		if input == nil then
			return function()
				return false
			end
		end
		local mouse, touch, gamepad =
			ctx.observe.MouseEnabled(input), ctx.observe.TouchEnabled(input), ctx.observe.GamepadEnabled(input)
		return function(use: ComposeTypes.Use?): boolean
			return ctx.readSource(mouse, use) == true
				and ctx.readSource(touch, use) ~= true
				and ctx.readSource(gamepad, use) ~= true
		end
	end
	function ctx.viewingDistance(use: ComposeTypes.Use?): adaptive.ViewingDistance
		local value = ctx.read(preview.viewingDistance, use)
		assert(
			value == nil or value == "automatic" or value == "near" or value == "ten-foot",
			"Facet environment viewingDistance must be automatic, near or ten-foot"
		)
		return (value or "automatic") :: adaptive.ViewingDistance
	end
	function ctx.tenFoot(): (ComposeTypes.Use?) -> boolean
		local gui, input = config.guiService, config.userInputService
		local interface = false
		if gui then
			local ok, answer = pcall(function()
				return (gui :: GuiService):IsTenFootInterface()
			end)
			interface = ok and answer == true
		end
		local watchable = function(service: Instance?): boolean
			return service ~= nil and service.GetPropertyChangedSignal ~= nil
		end
		local watchGui = if gui and watchable(gui) then gui else nil
		local watchInput = if input and watchable(input) then input else nil
		local display = if watchGui then ctx.observe.ViewportDisplaySize(watchGui) else nil
		local mouse = if watchInput then ctx.observe.MouseEnabled(watchInput) else nil
		local touch = if watchInput then ctx.observe.TouchEnabled(watchInput) else nil
		local preferred = if watchInput then ctx.observe.PreferredInput(watchInput) else nil
		local overlay = config.overlayParent
		local stageSize = if overlay and overlay:IsA("GuiBase2d") then ctx.observe.AbsoluteSize(overlay) else nil
		local readViewport = ctx.read<<Vector2?>>
		return function(use: ComposeTypes.Use?): boolean
			local size = if display then ctx.readSource(display, use) else nil
			local report = if preferred then ctx.readSource(preferred, use) else nil
			local inputName = if typeof(report) == "EnumItem"
				then report.Name
				elseif type(report) == "string" then report
				else nil
			local vp = readViewport(preview.viewportSize, use)
			local vpWidth: number? = if vp ~= nil and vp.X > 0 then vp.X else nil
			local vpHeight: number? = if vp ~= nil and vp.Y > 0 then vp.Y else nil
			if vp == nil and stageSize ~= nil then
				local measured = ctx.readSource(stageSize, use)
				vpWidth, vpHeight = measured.X, measured.Y
			end
			return adaptive.isTenFoot({
				viewingDistance = ctx.viewingDistance(use),
				tenFootInterface = interface,
				displaySize = if typeof(size) == "EnumItem" then size.Name else nil,
				mouse = if mouse then ctx.readSource(mouse, use) == true else false,
				touch = if touch then ctx.readSource(touch, use) == true else false,
				preferredInput = inputName,
				viewportWidth = vpWidth,
				viewportHeight = vpHeight,
			})
		end
	end
	local readTheme = ctx.read<<Theme.ReadOnlyThemePackage>>
	local authored = config.theme
	local distance: (ComposeTypes.Use?) -> boolean
	ctx.runtime:watch(function()
		local distant = Compose.formula(ctx.tenFoot())
		distance = function(use: ComposeTypes.Use?): boolean
			return if use then use(distant) else distant:peek()
		end
		setDistance(distance)
		if authored ~= nil then
			local theme = authored
			config.theme = Compose.formula(function(use: ComposeTypes.Use): Theme.ReadOnlyThemePackage
				local package = readTheme(theme, use)
				return if distance(use) then themes.forDistance(package, "ten-foot") else package
			end, support.sameBesidesPalettes)
		end
	end)
	function ctx.hitFloor(): (ComposeTypes.Use?) -> number
		local pointerOnly = ctx.pointerOnly()
		return function(use: ComposeTypes.Use?): number
			local minimum = ctx.metric("targetSizes.minimum", use)
			local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
			local pointer = metricAt(if package then package.metrics else nil, "targetSizes.pointer")
			if pointer == nil or pointer >= minimum or not pointerOnly(use) then
				return minimum
			end
			return pointer
		end
	end
	function ctx.effectiveInput(): (ComposeTypes.Use?) -> "Touch" | "Gamepad" | "KeyboardAndMouse"
		local input = config.userInputService
		local function watch<T>(
			observe: (UserInputService) -> ComposeTypes.ReadOnlyValue<T>
		): ComposeTypes.ReadOnlyValue<T>?
			if input == nil then
				return nil
			end
			local ok, value = pcall(observe, input)
			return if ok then value else nil
		end
		local preferred, mouse, touch, gamepad =
			watch(ctx.observe.PreferredInput),
			watch(ctx.observe.MouseEnabled),
			watch(ctx.observe.TouchEnabled),
			watch(ctx.observe.GamepadEnabled)
		local function on(source: ComposeTypes.ReadOnlyValue<boolean>?, use: ComposeTypes.Use?): boolean
			return source ~= nil and ctx.readSource(source, use) == true
		end
		return function(use: ComposeTypes.Use?): "Touch" | "Gamepad" | "KeyboardAndMouse"
			local report = if preferred then ctx.readSource(preferred, use) else nil
			local name = if typeof(report) == "EnumItem" then (report :: EnumItem).Name else report
			if name == "Touch" or name == "Gamepad" then
				return name
			elseif on(mouse, use) then
				return "KeyboardAndMouse"
			elseif on(touch, use) then
				return "Touch"
			elseif on(gamepad, use) then
				return "Gamepad"
			end
			return "KeyboardAndMouse"
		end
	end
	function ctx.thumbFloor(target: ComposeTypes.ReadOnlyValue<number>): (ComposeTypes.Use?) -> number
		if config.userInputService == nil then
			return function()
				return 0
			end
		end
		local effective, floor = ctx.effectiveInput(), ctx.touchFloor()
		return function(use: ComposeTypes.Use?): number
			if effective(use) ~= "Touch" then
				return floor(use)
			end
			return if use then use(target) else target:peek()
		end
	end
	function ctx.touchFloor(): (ComposeTypes.Use?) -> number
		if config.userInputService == nil then
			return function()
				return 0
			end
		end
		local effective = ctx.effectiveInput()
		return function(use: ComposeTypes.Use?): number
			if effective(use) == "KeyboardAndMouse" then
				return 0
			end
			return ctx.metric("targetSizes.minimum", use)
		end
	end
	ctx.runtime:watch(function()
		local function share<T>(compute: (ComposeTypes.Use?) -> T): (ComposeTypes.Use?) -> T
			local value = Compose.formula(function(use: ComposeTypes.Use): T
				return compute(use)
			end)
			return function(use: ComposeTypes.Use?): T
				return if use then use(value) else value:peek()
			end
		end
		ctx.effectiveInput = always(share(ctx.effectiveInput()))
		ctx.pointerOnly = always(share(ctx.pointerOnly()))
		ctx.tenFoot = always(distance)
		ctx.hitFloor = always(share(ctx.hitFloor()))
		local touchFloor = share(ctx.touchFloor())
		ctx.touchFloor = always(touchFloor)
		ctx.touchFloorActive = always(ctx.Compose.formula(function(use: ComposeTypes.Use): boolean
			return touchFloor(use) > 0
		end))
	end)
end
