--!strict

type ExampleContext = typeof(require("@repo/examples/types").Context)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type Device = typeof(require("@repo/examples/types").Device)
type Size = typeof(require("@repo/examples/types").Size)
type ViewingDistance = typeof(require("@repo/examples/types").ViewingDistance)
type MotionLevel = typeof(require("@repo/examples/types").MotionLevel)
type CategoryLayout = typeof(require("@repo/examples/types").CategoryLayout)
type ThemeModule = typeof(require("@repo/examples/types").ThemeModule)
type Themes = typeof(require("@repo/tools/typecheck/aliases").FacetModule.themes)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local catalogue = require("./demo_picker")
local screen = {}
local DEVICES: { [string]: Device } = {
	phone = { width = 389, height = 762, displaySize = "Small", input = "Touch", rotates = true },
	tablet = { width = 768, height = 1024, displaySize = "Small", input = "Touch", rotates = true },
	tv = { width = 1920, height = 1080, displaySize = "Large", input = "Gamepad" },
	desktop = { displaySize = "Medium", input = "KeyboardAndMouse" },
}
screen.devices = DEVICES
screen.list = catalogue.list
screen.next = catalogue.next
screen.boot = catalogue.boot

function screen.configure(ctx: ExampleContext)
	local Compose = ctx.Compose
	ctx.overlayParent = ctx.Host.Frame "PreviewOverlays" {
		BackgroundTransparency = 1,
		Size = ctx.types.UDim2.fromOffset(0, 0),
		ZIndex = 100,
	}
	local themeName: Value<string> = ctx.themeName or Compose.cell("Neutral")
	ctx.themeName = themeName
	local automaticDistance: ViewingDistance? = "automatic"
	local viewingDistance: Value<ViewingDistance?> = Compose.cell(automaticDistance)
	ctx.viewingDistance = viewingDistance
	ctx.categoryPlacement = Compose.cell("automatic")
	local noLayout: CategoryLayout? = nil
	local categoryLayout: Value<CategoryLayout?> = Compose.cell(noLayout)
	ctx.categoryLayout = categoryLayout
	local devicePreview, orientationPreview = Compose.cell("automatic"), Compose.cell("portrait")
	ctx.devicePreview, ctx.orientationPreview = devicePreview, orientationPreview
	local device = Compose.formula(function(use: Use): Device?
		local chosen = DEVICES[use(devicePreview)]
		if chosen and chosen.rotates and use(orientationPreview) == "landscape" then
			return {
				width = chosen.height,
				height = chosen.width,
				displaySize = chosen.displaySize,
				input = chosen.input,
			}
		end
		return chosen
	end)
	ctx.device = device
	local display = ctx.viewport
	local gui = ctx.guiService
	local inset = Compose.cell(0)
	if gui then
		local function measure()
			pcall(function()
				inset:set(gui:GetGuiInset().Y)
			end)
		end
		measure()
		local connection = gui:GetPropertyChangedSignal("TopbarInset"):Connect(measure)
		Compose.cleanup(function()
			connection:Disconnect()
		end)
	end
	ctx.topInset = inset
	local noMetric: ReadOnlyValue<number>? = nil
	local metricScale: Value<ReadOnlyValue<number>?> = Compose.cell(noMetric)
	ctx.metricScale = metricScale
	local previewScale = Compose.formula(function(use: Use): number
		local chosen = use(device)
		if chosen and chosen.width and chosen.height and display then
			local size = use(display)
			return math.min(1, size.width / chosen.width, (size.height - use(inset)) / chosen.height)
		end
		return 1
	end)
	ctx.previewScale = previewScale
	if display then
		local previewViewport = Compose.formula(function(use: Use): Size
			local chosen = use(device)
			return if chosen
					and chosen.width
					and chosen.height
				then { width = chosen.width, height = chosen.height }
				else use(display)
		end)
		ctx.previewViewport = previewViewport
		ctx.sceneViewport = Compose.formula(function(use: Use): Size
			local size = use(previewViewport)
			local metric = use(metricScale)
			local chosen = use(device)
			local framed = chosen and chosen.width
			local scale = (if framed then 1 else use(previewScale)) * (if metric then use(metric) else 1)
			return { width = size.width / scale, height = size.height / scale }
		end)
	end
	local inputPreview, textPreview = Compose.cell("automatic"), Compose.cell("automatic")
	ctx.inputPreview, ctx.textPreview = inputPreview, textPreview
	local function previewInput(use: Use): string?
		local preview = use(inputPreview)
		if preview ~= "automatic" then
			return preview
		end
		local chosen = use(device)
		return chosen and chosen.input
	end
	local function forced(input: string): (Use) -> boolean?
		return function(use: Use): boolean?
			local preview = previewInput(use)
			return if preview == nil then nil else preview == input
		end
	end
	ctx.environment = {
		viewingDistance = viewingDistance,
		preferredInput = previewInput,
		touchEnabled = forced("Touch"),
		gamepadEnabled = forced("Gamepad"),
		mouseEnabled = forced("KeyboardAndMouse"),
		keyboardEnabled = forced("KeyboardAndMouse"),
		preferredTextSize = function(use: Use): string?
			local preview = use(textPreview)
			return if preview == "automatic" then nil else preview
		end,
		displaySize = function(use: Use): string?
			local chosen = use(device)
			return chosen and chosen.displaySize
		end,
		viewportSize = function(use: Use): Vector2?
			local chosen = use(device)
			return if chosen
					and chosen.width
					and chosen.height
				then ctx.types.Vector2.new(chosen.width, chosen.height)
				else nil
		end,
	}
	ctx.hoverPreview = forced("KeyboardAndMouse")
	local followDevice: MotionLevel? = nil
	local motionPreference: Value<MotionLevel?> = Compose.cell(followDevice)
	ctx.motionPreference = motionPreference
	local nativeReduced = Compose.cell(gui and gui.ReducedMotionEnabled == true or false)
	if gui then
		local connection = gui:GetPropertyChangedSignal("ReducedMotionEnabled"):Connect(function()
			nativeReduced:set(gui.ReducedMotionEnabled == true)
		end)
		Compose.cleanup(function()
			connection:Disconnect()
		end)
	end
	local function levelOf(use: Use): MotionLevel
		local chosen = use(motionPreference)
		if chosen == "none" then
			return "none"
		elseif chosen == "limited" or use(nativeReduced) then
			return "limited"
		end
		return "normal"
	end
	local initialLevel: MotionLevel = "normal"
	local motionLevel: Value<MotionLevel> = Compose.cell(initialLevel)
	Compose.watch(function(use: Use)
		motionLevel:set(levelOf(use))
	end)
	ctx.motionLevel = motionLevel
	ctx.reducedMotion = Compose.formula(function(use: Use): boolean
		return use(motionLevel) ~= "normal"
	end)
	local motionMode = Compose.cell("device")
	ctx.motionMode = motionMode
	Compose.watch(function(use: Use)
		motionMode:set(use(motionPreference) or "device")
	end)
end

function screen.preview(ctx: ExampleContext, content: Instance, bounds: GuiObject): Frame
	local overlayParent = assert(ctx.overlayParent)
	local root = ctx.Host.Frame "PreviewRoot" {
		Size = ctx.types.UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		content,
		overlayParent,
	}
	local function measure()
		local size = bounds.AbsoluteSize
		local at = bounds.AbsolutePosition - root.AbsolutePosition
		overlayParent.Size = ctx.types.UDim2.fromOffset(size.X, size.Y)
		overlayParent.Position = ctx.types.UDim2.fromOffset(at.X, at.Y)
	end
	local watched: { { node: GuiObject, property: string } } = {
		{ node = bounds, property = "AbsoluteSize" },
		{ node = bounds, property = "AbsolutePosition" },
		{ node = root, property = "AbsolutePosition" },
	}
	for _, entry in watched do
		local connection = entry.node:GetPropertyChangedSignal(entry.property):Connect(measure)
		ctx.Compose.cleanup(function()
			connection:Disconnect()
		end)
	end
	measure()
	return root
end

function screen.themePackages(
	themes: Themes,
	modules: { Instance },
	load: (ModuleScript) -> ThemeModule
): { [string]: ThemePackage }
	local packages: { [string]: ThemePackage } = {}
	for _, module in modules do
		if module:IsA("ModuleScript") then
			local ok, definition = pcall(load, module)
			if
				ok
				and type(definition) == "table"
				and not definition.testOnly
				and type(definition.build) == "function"
			then
				local built, package = pcall(definition.build, themes)
				if built and package then
					packages[module.Name] = package
				end
			end
		end
	end
	return packages
end

function screen.setTheme(ctx: ExampleContext, name: string): boolean
	local package = assert(ctx.packages)[name]
	if not package then
		return false
	end
	local themeName, themeMode, theme = assert(ctx.themeName), assert(ctx.themeMode), assert(ctx.theme)
	ctx.runtime:batch(function()
		themeName:set(name)
		themeMode:set(package.style.defaultTheme)
		theme:set(package)
	end)
	return true
end

function screen.resetAll(ctx: ExampleContext)
	local devicePreview, orientationPreview = assert(ctx.devicePreview), assert(ctx.orientationPreview)
	local inputPreview, textPreview = assert(ctx.inputPreview), assert(ctx.textPreview)
	local viewingDistance = assert(ctx.viewingDistance)
	ctx.runtime:batch(function()
		devicePreview:set("automatic")
		orientationPreview:set("portrait")
		inputPreview:set("automatic")
		textPreview:set("automatic")
		viewingDistance:set("automatic")
	end)
end

export type Report = {
	ok: boolean,
	current: string,
	mounted: string?,
	error: string?,
	theme: string,
	palette: string,
	demo: unknown,
	panel: string?,
}

function screen.dispatch(ctx: ExampleContext, command: string, argument: unknown): Report
	local ok = false
	local demos = ctx.demos or catalogue.list()
	local selection = assert(ctx.selection)
	local word = if type(argument) == "string" then argument else nil
	if command == "show" then
		for _, demo in demos do
			if demo.id == argument then
				selection:set(demo.id)
				ok = true
				break
			end
		end
	elseif command == "next" or command == "showNext" then
		local index = 1
		for position, demo in demos do
			if demo.id == selection:peek() then
				index = position
				break
			end
		end
		local step = if type(argument) == "number" then argument else 1
		selection:set(demos[(index - 1 + step) % #demos + 1].id)
		ok = true
	elseif command == "theme" then
		ok = screen.setTheme(ctx, word or "")
	elseif command == "device" then
		ok = word == "automatic" or word ~= nil and DEVICES[word] ~= nil
		if ok and word then
			assert(ctx.devicePreview):set(word)
		end
	elseif command == "input" then
		ok = word == "automatic" or word == "KeyboardAndMouse" or word == "Touch" or word == "Gamepad"
		if ok and word then
			assert(ctx.inputPreview):set(word)
		end
	elseif command == "orientation" then
		ok = word == "portrait" or word == "landscape"
		if ok and word then
			assert(ctx.orientationPreview):set(word)
		end
	elseif command == "panel" and ctx.requestPanel then
		ok = argument == nil or word == "demos" or word == "settings"
		if ok then
			ctx.requestPanel(word)
		end
	elseif command == "tab" and ctx.currentSelect then
		ok = word ~= nil and ctx.currentSelect(word) == true
	elseif command == "report" then
		ok = true
	end
	local panelOpen, panelSection = ctx.panelOpen, ctx.panelSection
	return {
		ok = ok,
		current = selection:peek(),
		mounted = assert(ctx.active):peek(),
		error = if ok then assert(ctx.errorMessage):peek() else "Unknown gallery command or choice",
		theme = assert(ctx.themeName):peek(),
		palette = assert(ctx.themeMode):peek(),
		demo = if command == "report" and ctx.currentReport then ctx.currentReport() else nil,
		panel = if panelOpen and panelSection and panelOpen:peek() then panelSection:peek() else nil,
	}
end

return screen
