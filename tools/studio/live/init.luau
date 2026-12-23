--!strict
type ShowcaseReport = typeof(require("@repo/tools/typecheck/live").ShowcaseReport)

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type RobloxTypes = typeof(require("@repo/tools/typecheck/aliases").RobloxTypes)
type Area = typeof(require("@repo/tools/typecheck/live").Area)
type As = typeof(require("@repo/tools/typecheck/live").As)
type Get = typeof(require("@repo/tools/typecheck/live").Get)
type Maybe = typeof(require("@repo/tools/typecheck/live").Maybe)
type LoadScenario = typeof(require("@repo/tools/typecheck/live").LoadScenario)
type OpenExample = typeof(require("@repo/tools/typecheck/live").OpenExample)
type OpenOptions = typeof(require("@repo/tools/typecheck/live").OpenOptions)
type OpenScenario = typeof(require("@repo/tools/typecheck/live").OpenScenario)
type MotionLevel = typeof(require("@repo/examples/types").MotionLevel)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Context = typeof(require("@repo/tools/typecheck/live").Context)
type DeviceOptions = typeof(require("@repo/tools/typecheck/live").DeviceOptions)
type Environment = typeof(require("@repo/tools/typecheck/live").Environment)
type GalleryContext = typeof(require("@repo/tools/typecheck/live").GalleryContext)
type GalleryExtras = typeof(require("@repo/tools/typecheck/live").GalleryExtras)
type GalleryOptions = typeof(require("@repo/tools/typecheck/live").GalleryOptions)
type MountEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type MountOptions = typeof(require("@repo/tools/typecheck/live").MountOptions)
type Offenders = typeof(require("@repo/tools/typecheck/live").Offenders)
type Record = typeof(require("@repo/tools/typecheck/live").Record)
type Rect = typeof(require("@repo/tools/typecheck/live").Rect)
type Test = typeof(require("@repo/tools/typecheck/live").Test)
type TextNode = typeof(require("@repo/tools/typecheck/live").TextNode)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
type VerifyModule = typeof(require("@verify/src/core"))
type VerifyContext = typeof(require("@repo/tools/typecheck/live").VerifyContext)
type VerifyReport = typeof(require("@repo/tools/typecheck/live").VerifyReport)
type GalleryScreen = typeof(require("@repo/examples/gallery/client/screen"))
type ThemeModule = typeof(require("@repo/examples/types").ThemeModule)
type Demo = typeof(require("@repo/examples/types").Demo)
type Definition = typeof(require("@repo/examples/types").Definition)
local function virtualInput(): VirtualInput
	local virtual = game:GetService("UserInputService"):CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"), "native virtual input is unavailable")
	return virtual
end

local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local LogService = game:GetService("LogService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local storage = game:GetService("ReplicatedStorage")
local loadFacet: (Instance) -> FacetModule = require
local loadVerify: (Instance) -> VerifyModule = require
local loadVerifyRoblox: (Instance) -> typeof(require("@verify/src/roblox")) = require
local loadScreen: (Instance) -> GalleryScreen = require
local loadTheme: (Instance) -> ThemeModule = require
local loadDefinition: (Instance) -> Definition = require
local loadCases: (Instance) -> { Case } = require
local loadStandardIcons: (ModuleScript) -> typeof(require("@repo/examples/standard_icons")) = require
local StandardIcons = loadStandardIcons(storage:WaitForChild("FacetStandardIcons") :: ModuleScript)

local Verify = loadVerify(storage:WaitForChild("FacetVerify"):WaitForChild("core"))
local VerifyRoblox = loadVerifyRoblox(storage:WaitForChild("FacetVerify"):WaitForChild("roblox"))

local live = { caseSelection = true }
type ReportOptions = {
	read runId: string?,
	read progressToken: string?,
	read device: string?,
	read keepGallery: boolean?,
	read only: string?,
	read ids: { string }?,
}

local function robloxTypes(): RobloxTypes
	return {
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Vector3 = Vector3,
		Color3 = Color3,
		CFrame = CFrame,
		RaycastParams = RaycastParams,
		Rect = Rect,
		Enum = Enum,
		Font = Font,
		NumberRange = NumberRange,
		BrickColor = BrickColor,
		TweenInfo = TweenInfo,
		Path2DControlPoint = Path2DControlPoint,
		NumberSequence = NumberSequence,
		NumberSequenceKeypoint = NumberSequenceKeypoint,
		ColorSequence = ColorSequence,
		ColorSequenceKeypoint = ColorSequenceKeypoint,
		FloatCurveKey = FloatCurveKey,
	}
end

local function findScript(kind: string, name: string, ...: string): ModuleScript
	local source: Instance = if kind == "example"
		then storage:WaitForChild("FacetExamples")
		elseif kind == "reference" then storage:WaitForChild("FacetReference")
		else storage:WaitForChild("FacetScenarios")
	local target: Instance = source:WaitForChild(name)
	for _, child in { ... } do
		target = target:WaitForChild(child)
	end
	assert(target:IsA("ModuleScript"), name .. " is not a ModuleScript")
	return target
end

local function traceback(message: string): string
	return debug.traceback(message, 2)
end

local function round(value: number): number | string
	if value ~= value or value == math.huge or value == -math.huge then
		return tostring(value)
	end
	return math.floor(value * 100 + 0.5) / 100
end

local function encode(value: unknown): unknown
	if typeof(value) == "Vector2" then
		return { round(value.X), round(value.Y) }
	elseif typeof(value) == "UDim2" then
		return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
	elseif typeof(value) == "UDim" then
		return { value.Scale, value.Offset }
	elseif typeof(value) == "EnumItem" then
		return tostring(value)
	elseif type(value) == "number" then
		return round(value)
	elseif type(value) == "table" then
		local out: { [unknown]: unknown } = {}
		for key, item in value do
			out[key] = encode(item)
		end
		return out
	elseif typeof(value) == "Instance" then
		return value:GetFullName()
	end
	return value
end

local function themeModules(Facet: FacetModule): { ThemeEntry }
	local list: { ThemeEntry } = {
		{
			name = "Neutral",
			package = assert((Facet.themes.define(StandardIcons.apply(Facet.themes.neutralPackage())))),
		},
	}
	local folder = storage:FindFirstChild("FacetThemes")
	local found: { ThemeEntry } = {}
	if folder then
		for _, module in folder:GetChildren() do
			if module:IsA("ModuleScript") then
				local ok, definition = pcall(require, module)
				if
					ok
					and type(definition) == "table"
					and not definition.testOnly
					and type(definition.build) == "function"
				then
					local built, package = pcall(definition.build, Facet.themes)
					if built and package then
						table.insert(found, { name = module.Name, package = StandardIcons.apply(package) })
					end
				end
			end
		end
	end
	table.sort(found, function(a: ThemeEntry, b: ThemeEntry)
		return a.name < b.name
	end)
	for _, entry in found do
		table.insert(list, entry)
	end
	return list
end

local function environment(): Environment
	local camera = workspace.CurrentCamera
	local inset = GuiService:GetGuiInset()
	return {
		viewport = { round(camera.ViewportSize.X), round(camera.ViewportSize.Y) },
		guiInset = { round(inset.X), round(inset.Y) },
		preferredTextSize = tostring(GuiService.PreferredTextSize),
		preferredTransparency = GuiService.PreferredTransparency,
		reducedMotion = GuiService.ReducedMotionEnabled,
		touch = game:GetService("UserInputService").TouchEnabled,
		preferredInput = tostring(game:GetService("UserInputService").PreferredInput),
		studio = RunService:IsStudio(),
		version = version(),
		stamp = workspace:GetAttribute("Facet_SourceStamp"),
	}
end

local function demos(screen: GalleryScreen): { Demo }
	local list = screen.list()
	local added = workspace:GetAttribute("Facet_Demos")
	if type(added) == "string" then
		for _, demo in HttpService:JSONDecode(added) do
			table.insert(list, demo)
		end
	end
	return list
end

local function extend(context: Context, extras: GalleryExtras): GalleryContext
	local fields = (context :: unknown) :: { [string]: unknown }
	fields.show, fields.dispatch, fields.environmentFacts = extras.show, extras.dispatch, extras.environmentFacts
	return fields :: GalleryContext
end

local baselineDevice = "none"

local function newCase(Facet: FacetModule, themes: { ThemeEntry }, record: Record, context: VerifyContext?): Test
	local t = {}
	local cleanups: { () -> () } = {}
	t.Facet = Facet
	t.themes = themes
	t.environment = environment()
	t.invoke = live.invoke :: (Instance, string, unknown?) -> ShowcaseReport
	function t.inputContexts(): { InputContext }
		local out: { InputContext } = {}
		local roots: { Instance } = {}
		local root = storage:FindFirstChild("FacetInput")
		if root then
			table.insert(roots, root)
		end
		local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
		if playerGui then
			table.insert(roots, playerGui)
		end
		for _, at in roots do
			for _, node in at:GetDescendants() do
				if node:IsA("InputContext") then
					table.insert(out, node)
				end
			end
		end
		return out
	end
	function t.check(name: string, ok: boolean?, detail: unknown?)
		table.insert(record.checks, { name = name, ok = ok == true, detail = encode(detail) })
		if context then
			local reporter: VerifyContext = context
			pcall(function()
				reporter:step(name, function()
					reporter:expect(ok == true):toBeTrueWith(HttpService:JSONEncode(encode(detail)))
				end)
			end)
		end
	end
	function t.near(name: string, actual: number, expected: number, tolerance: number?)
		local margin = tolerance or 1
		t.check(
			name,
			math.abs(actual - expected) <= margin,
			{ actual = actual, expected = expected, tolerance = margin }
		)
	end
	function t.note(name: string, value: unknown)
		record.notes[name] = encode(value)
	end
	function t.attach(name: string, value: unknown)
		if context then
			context:attach(name, "application/json", HttpService:JSONEncode(value))
		else
			t.note(name, value)
		end
	end
	function t.settle(frames: number?)
		for _ = 1, frames or 6 do
			RunService.RenderStepped:Wait()
		end
	end
	function t.stable(node: GuiBase2d?, frames: number?, limit: number?): number
		local last, calm, waited = nil, 0, 0
		while waited < (limit or 120) do
			RunService.RenderStepped:Wait()
			waited += 1
			local now = if node and node.Parent then `{node.AbsolutePosition}{node.AbsoluteSize}` else ""
			calm = if now == last then calm + 1 else 0
			last = now
			if calm >= (frames or 4) then
				break
			end
		end
		return waited
	end
	function t.find(root: Instance, name: string): Instance?
		if root.Name == name then
			return root
		end
		return root:FindFirstChild(name, true)
	end
	local function checked(value: Instance?, class: string, name: string): Instance
		local node = assert(value, `no {name}`)
		if not node:IsA(class) then
			error(`expected a {class}, got the {node.ClassName} {node.Name}`, 3)
		end
		return node
	end
	local function as(value: Instance?, class: string): Instance
		return checked(value, class, class)
	end
	local function get(root: Instance, name: string, class: string): Instance
		return checked(t.find(root, name), class, name)
	end
	local function maybe(value: Instance?, class: string): Instance?
		return if value then checked(value, class, class) else nil
	end
	local typedAs: As, typedGet: Get, typedMaybe: Maybe = as :: never, get :: never, maybe :: never
	t.as, t.get, t.maybe = typedAs, typedGet, typedMaybe
	function t.all(root: Instance, name: string): { Instance }
		local out: { Instance } = {}
		for _, node in root:GetDescendants() do
			if node.Name == name then
				table.insert(out, node)
			end
		end
		return out
	end
	function t.rect(node: GuiBase2d): Rect
		local at, size = node.AbsolutePosition, node.AbsoluteSize
		return { x = at.X, y = at.Y, w = size.X, h = size.Y, r = at.X + size.X, b = at.Y + size.Y }
	end
	function t.ruleValue(rule: StyleRule, property: string): unknown
		local value = rule:GetProperty(property)
		local sheet = rule:FindFirstAncestorWhichIsA("StyleSheet")
		if sheet and type(value) == "string" and string.sub(value, 1, 1) == "$" then
			local resolved = sheet:GetAttribute(string.sub(value, 2))
			if resolved ~= nil then
				return resolved
			end
		end
		return value
	end
	function t.inside(name: string, inner: Area, outer: Area, tolerance: number?)
		local a = if typeof(inner) == "table" then inner else t.rect(inner)
		local b = if typeof(outer) == "table" then outer else t.rect(outer)
		local margin = tolerance or 0.5
		t.check(
			name,
			a.x >= b.x - margin and a.y >= b.y - margin and a.r <= b.r + margin and a.b <= b.b + margin,
			{ inner = { a.x, a.y, a.w, a.h }, outer = { b.x, b.y, b.w, b.h } }
		)
	end
	function t.fits(label: TextNode): boolean
		local bounds, size = label.TextBounds, label.AbsoluteSize
		return label.ContentText ~= "" and bounds.X <= size.X + 0.5 and bounds.Y <= size.Y + 0.5
	end
	function t.visible(node: Instance): boolean
		local current: Instance? = node
		while current and not current:IsA("LayerCollector") do
			if current:IsA("GuiObject") and not current.Visible then
				return false
			end
			current = current.Parent
		end
		return current ~= nil and (current :: LayerCollector).Enabled
	end
	local function sized(use: Use, size: Vector2 | ReadOnlyValue<Vector2>): Vector2
		return if typeof(size) == "Vector2" then size else use(size)
	end
	local function mount(
		build: (FacetControls, RobloxHost, ComposeModule, MountEnvironment) -> Instance,
		options: MountOptions?
	): Frame
		local config: MountOptions = options or {}
		local Compose = Facet.Compose
		local runtime = Facet.Roblox.createRuntime()
		local Host = Facet.host(runtime)
		local package = config.theme or themes[1].package
		local root: Frame?
		local emulate = config.size ~= nil and config.emulate ~= false
		local stop = runtime.mount(function()
			local overlay = if emulate
				then Host.Frame "Screen" { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 1000 }
				else nil
			local theme = Compose.cell(package)
			local palette = Compose.cell(config.palette or package.style.defaultTheme)
			local viewport: ReadOnlyValue<{ width: number, height: number }> = if emulate
				then Compose.formula(function(use: Use)
					local value = sized(use, assert(config.size))
					return { width = value.X, height = value.Y }
				end)
				else Facet.Roblox.createViewport(workspace.CurrentCamera)
			local motionLevel: MotionLevel = config.motionLevel or "none"
			local UI = Facet.controls(runtime, {
				viewport = viewport,
				theme = theme,
				motionLevel = motionLevel,
				environment = config.environment,
				overlayParent = overlay,
			})
			local sheet = Facet.themes.createStyleSheet(runtime, theme, { theme = palette, transition = false })
			local environment: MountEnvironment = {
				runtime = runtime,
				viewport = viewport,
				theme = theme,
				palette = palette,
				types = robloxTypes(),
			}
			local content = build(UI, Host, Compose, environment)
			local stage = Host.Frame "Stage" {
				Size = function(use: Use)
					local size = config.size
					if size == nil then
						return UDim2.fromScale(1, 1)
					end
					local value = sized(use, size)
					return UDim2.fromOffset(value.X, value.Y)
				end,
				BackgroundTransparency = 1,
				content,
			}
			if overlay then
				overlay.Parent = stage
			end
			root = stage
			return Host.ScreenGui "FacetLive" {
				ResetOnSpawn = false,
				DisplayOrder = 50,
				ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
				sheet,
				Host.StyleLink { StyleSheet = Compose.static(sheet) },
				Host.Frame "Backdrop" {
					Size = UDim2.fromScale(1, 1),
					BorderSizePixel = 0,
					ZIndex = 0,
				},
				stage,
			}
		end, Players.LocalPlayer:WaitForChild("PlayerGui"))
		table.insert(cleanups, function()
			stop()
			runtime:dispose()
		end)
		t.settle(config.frames or 8)
		return assert(root)
	end
	t.mount = mount
	function t.context(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env: MountEnvironment): Context
		return {
			Facet = Facet,
			Compose = Compose,
			runtime = env.runtime,
			Host = Host,
			UI = UI,
			viewport = env.viewport,
			types = env.types,
			guiService = GuiService,
			runService = RunService,
			inputTarget = Players.LocalPlayer:WaitForChild("PlayerGui"),
			worldTarget = workspace,
			find = findScript,
			load = function(kind: string, name: string)
				return loadDefinition(findScript(kind, name))
			end,
		}
	end
	function t.clipped(node: GuiObject): Rect?
		local box: Rect = t.rect(node)
		local x: number, y: number, r: number, b: number = box.x, box.y, box.r, box.b
		local at = node.Parent
		while at and not at:IsA("LayerCollector") do
			if at:IsA("GuiObject") and (at.ClipsDescendants or at:IsA("ScrollingFrame")) then
				local clip: Rect = t.rect(at)
				x = math.max(x, clip.x)
				y = math.max(y, clip.y)
				r = math.min(r, clip.r)
				b = math.min(b, clip.b)
			end
			at = at.Parent
		end
		if r - x < 0.5 or b - y < 0.5 then
			return nil
		end
		return { x = x, y = y, w = r - x, h = b - y, r = r, b = b }
	end
	local function textClipped(node: TextNode): boolean
		local bounds, size = node.TextBounds, node.AbsoluteSize
		if bounds.X > size.X + 0.5 or bounds.Y > size.Y + 0.5 then
			return true
		end
		if node.TextFits or node:GetStyled("TextWrapped") ~= true then
			return false
		end
		local params = Instance.new("GetTextBoundsParams")
		params.Text = node.Text
		params.Font = node:GetStyled("FontFace")
		params.Size = node:GetStyled("TextSize")
		params.Width = size.X
		params.RichText = node.RichText
		local measured = game:GetService("TextService"):GetTextBoundsAsync(params)
		params:Destroy()
		return measured.X > size.X + 0.5 or measured.Y * node.LineHeight > size.Y + 0.5
	end
	local function row(...: unknown): { unknown }
		return { ... }
	end
	function t.offenders(root: Instance, bounds: Area, options: { read margin: number? }?): Offenders
		local config: { read margin: number? } = options or {}
		local limit = if typeof(bounds) == "table" then bounds else t.rect(bounds)
		local margin = config.margin or 0.5
		local out: Offenders = { lateral = {}, vertical = {}, clipped = {} }
		for _, node in root:GetDescendants() do
			if
				node:IsA("GuiObject")
				and t.visible(node)
				and node.AbsoluteSize.X > 0.5
				and node.AbsoluteSize.Y > 0.5
			then
				local seen = t.clipped(node)
				if seen then
					if seen.x < limit.x - margin or seen.r > limit.r + margin then
						table.insert(out.lateral, row(node.Name, seen.x, seen.r))
					end
					if seen.y < limit.y - margin or seen.b > limit.b + margin then
						table.insert(out.vertical, row(node.Name, seen.y, seen.b))
					end
					if
						(node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox"))
						and node.ContentText ~= ""
						and not node.TextScaled
						and node:GetStyled("TextTransparency") < 1
						and textClipped(node)
						and node:GetStyled("TextTruncate") == Enum.TextTruncate.None
					then
						table.insert(out.clipped, row(node.Name, node.ContentText, node.TextBounds, node.AbsoluteSize))
					end
				end
			end
		end
		return out
	end
	function t.gallery(options: GalleryOptions?): (Frame, GalleryContext)
		local config: GalleryOptions = options or {}
		local shown: GalleryContext? = nil
		local function build(_UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env: MountEnvironment): Frame
			local screen = loadScreen(storage:WaitForChild("Gallery"):WaitForChild("screen"))
			local folder = storage:FindFirstChild("FacetThemes")
			local packages = screen.themePackages(Facet.themes, if folder then folder:GetChildren() else {}, loadTheme)
			packages.Neutral = env.theme:peek()
			for name, package in packages do
				packages[name] = StandardIcons.apply(package)
			end
			local UI: FacetControls
			local context: Context = {
				Facet = Facet,
				Compose = Compose,
				runtime = env.runtime,
				Host = Host,
				UI = UI,
				viewport = env.viewport,
				types = env.types,
				worldTarget = workspace,
				selection = Compose.cell(config.demo or "all-controls"),
				demos = demos(screen),
				inputTarget = Players.LocalPlayer:WaitForChild("PlayerGui"),
				guiService = GuiService,
				runService = RunService,
				theme = env.theme,
				themeMode = env.palette,
				packages = packages,
				find = findScript,
				load = function(kind: string, name: string, ...: string)
					return loadDefinition(findScript(kind, name, ...))
				end,
			}
			screen.configure(context)
			local environment = assert(context.environment)
			local viewportSize = assert(environment.viewportSize)
			assert(type(viewportSize) == "function")
			local readSize = viewportSize
			environment.viewportSize = function(use: Use): Vector2?
				local chosen = readSize(use)
				if chosen ~= nil then
					return chosen
				end
				local size = use(env.viewport)
				return Vector2.new(size.width, size.height)
			end
			assert(context.motionPreference):set("none")
			if config.preferredTextSize then
				assert(context.textPreview):set(config.preferredTextSize)
			end
			UI = Facet.controls(env.runtime, {
				viewport = env.viewport,
				theme = env.theme,
				motionLevel = "none",
				environment = environment,
				overlayParent = context.overlayParent,
			})
			context.UI = UI
			local facts = UI.environment()
			shown = extend(context, {
				show = function(id: string)
					return screen.dispatch(context, "show", id)
				end,
				dispatch = function(command: string, argument: unknown)
					return screen.dispatch(context, command, argument)
				end,
				environmentFacts = facts,
			})
			local sheet = Facet.themes.createStyleSheet(env.runtime, env.theme, {
				theme = env.palette,
				transition = false,
				tenFoot = facts.isTenFoot,
			})
			return Host.Frame "Gallery" {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				sheet,
				Host.StyleLink { StyleSheet = Compose.static(sheet) },
				screen.build(context),
			}
		end
		local stage = mount(build, { size = config.size, theme = config.theme, frames = config.frames or 20 })
		return stage, assert(shown)
	end
	function t.device(options: DeviceOptions): Vector2
		local simulator = game:GetService("StudioDeviceSimulatorService")
		if options.device then
			simulator:SetDeviceAsync(options.device)
		end
		if options.orientation then
			simulator:SetOrientationAsync(options.orientation)
		end
		if options.width and options.height then
			simulator:SetResolutionAsync(options.width, options.height)
		end
		t.settle(options.frames or 30)
		local input = game:GetService("UserInputService")
		local last, steady = input.PreferredInput, 0
		for _ = 1, 180 do
			if options.input and input.PreferredInput ~= options.input then
				steady = 0
			elseif input.PreferredInput == last then
				steady += 1
			else
				steady = 0
			end
			last = input.PreferredInput
			if steady >= 15 then
				break
			end
			t.settle(1)
		end
		table.insert(cleanups, 1, function()
			if baselineDevice == "keep" then
				pcall(function()
					simulator:SetDeviceAsync(options.restore or "xbox")
				end)
			end
		end)
		return workspace.CurrentCamera.ViewportSize
	end
	local function open(kind: string, name: string, options: OpenOptions?): (Frame, unknown)
		local config: OpenOptions = options or {}
		local built: unknown = nil
		local stage = mount(function(UI, Host, Compose, env)
			local context = t.context(UI, Host, Compose, env)
			if config.patch then
				config.patch(context)
			end
			local result = loadDefinition(findScript(kind, name)).build(context)
			built = result
			return if type(result) == "function" then result() else result.screen()
		end, {
			size = config.size,
			theme = config.theme,
			motionLevel = config.motionLevel,
			environment = config.environment,
			frames = config.frames or 20,
		})
		return stage, built
	end
	local function scenario(name: string): Definition
		return loadDefinition(storage:WaitForChild("FacetScenarios"):WaitForChild(name))
	end
	local typedLoad: LoadScenario = scenario :: never
	t.scenario = typedLoad
	local function openScenario(name: string, options: OpenOptions?): (Frame, unknown)
		return open("scenario", name, options)
	end
	local function openExample(name: string, options: OpenOptions?): (Frame, unknown)
		return open("example", name, options)
	end
	local typedScenario: OpenScenario, typedExample: OpenExample = openScenario :: never, openExample :: never
	t.openScenario, t.openExample = typedScenario, typedExample
	function t.hold(value: unknown)
		shared.FacetLiveHold = { cleanup = t.cleanup, value = value }
		record.held = true
	end
	function t.held(): unknown
		local hold = shared.FacetLiveHold
		return hold and hold.value
	end
	function t.cleanup()
		local failures = {}
		for index = #cleanups, 1, -1 do
			local cleanup = assert(table.remove(cleanups))
			local ok, problem = pcall(function()
				cleanup()
				return nil
			end)
			if not ok then
				table.insert(failures, tostring(problem))
			end
		end
		assert(#failures == 0, table.concat(failures, "\n"))
	end
	return t
end

live.context = newCase
live.themes = themeModules

function live.cases(suite: string): { Case }
	local module = script:WaitForChild("suites"):FindFirstChild(suite)
	assert(module and module:IsA("ModuleScript"), "unknown live suite " .. suite)
	return loadCases(module)
end

local function reportEnvironment(suite: string): { [string]: string }
	local values: unknown = environment()
	assert(type(values) == "table")
	local fields: { [string]: string } = { suite = suite }
	for key, value in values do
		fields[tostring(key)] = if type(value) == "table" then HttpService:JSONEncode(value) else tostring(value)
	end
	return fields
end

local function baseline()
	local input = game:GetService("UserInputService")
	assert(
		not input.VREnabled,
		"Studio started play in VR, which disables GUI selection; set the Device Simulator to a non-VR device before the run"
	)
	if baselineDevice == "keep" then
		return
	end
	local simulated = false
	pcall(function()
		local simulator = game:GetService("StudioDeviceSimulatorService")
		if baselineDevice == "none" then
			simulator:StopSimulationAsync()
		else
			simulator:SetDeviceAsync(baselineDevice)
			simulated = true
		end
	end)
	local viewport, topbar, inset, steady =
		workspace.CurrentCamera.ViewportSize, GuiService.TopbarInset, GuiService:GetGuiInset(), 0
	for frame = 1, 240 do
		RunService.RenderStepped:Wait()
		local now = workspace.CurrentCamera.ViewportSize
		local band, origin = GuiService.TopbarInset, GuiService:GetGuiInset()
		local registered, enabled = pcall(function(): boolean
			return game:GetService("StarterGui"):GetCore("TopbarEnabled")
		end)
		local coreReady = simulated or registered and (enabled == false or band.Min.X > 0 and band.Width > 0)
		steady = if coreReady and now == viewport and band == topbar and origin == inset then steady + 1 else 0
		viewport, topbar, inset = now, band, origin
		if not simulated and input.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse and frame % 10 == 1 then
			steady = 0
			pcall(function()
				local virtual = virtualInput()
				virtual:SendMousePosition(Vector2.new(4 + frame % 7, 4))
			end)
		end
		if steady >= 30 then
			break
		end
	end
	assert(steady >= 30, "native viewport and CoreGui insets did not settle before the live case")
end

local ATTACHMENTS = (require :: (ModuleScript) -> typeof(require("@repo/tools/studio/live/attachment_limits")))(
	script:WaitForChild("attachment_limits") :: ModuleScript
)
local active: VerifyContext? = nil

local function attachNotes(context: VerifyContext, record: Record)
	if next(record.notes) ~= nil then
		context:attach("notes.json", "application/json", HttpService:JSONEncode(record.notes))
	end
end

local GAMEPAD_SUITES: { [string]: boolean } =
	{ focus_opened = true, focus_probe = true, focus_walk = true, gamepad_walk = true }

local GAMEPAD_CASES: { [string]: boolean } = {
	["needs_live_c/card-rail-distant-and-shelves"] = true,
	["needs_live_c/gallery-previews-keep-page-and-pad-routes"] = true,
	["needs_live_c/playlist-pad-reorder-and-tray-walk"] = true,
	["needs_live_c/radial-retiring-branch-refuses-selection"] = true,
	["ports_pickers/picker-menu-scroll-live"] = true,
}

local function inputCapability(): string
	local input = game:GetService("UserInputService")
	return if baselineDevice ~= "none" and input.GamepadEnabled then "input-gamepad" else "input-pointer"
end

local function inputRequirement(suite: string, case: Case): string
	local input = case.input
		or (
			if GAMEPAD_SUITES[suite]
					or GAMEPAD_CASES[`{suite}/{case.id}`]
					or string.sub(case.id, 1, 4) == "pad-"
				then "gamepad"
				else "pointer"
		)
	return "input-" .. input
end

function live.report(suite: string, options: ReportOptions?): VerifyReport
	local config: ReportOptions = options or {}
	local runId, progressToken = config.runId, config.progressToken
	local Facet = loadFacet(storage:WaitForChild("Facet"))
	local themes = themeModules(Facet)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local hidden: { ScreenGui } = {}
	local harness =
		Verify.createHarness({ now = os.clock, source = suite, prefixIds = false, attachments = ATTACHMENTS })
	baselineDevice = config.device or "none"
	baseline()
	harness:afterEach(function()
		for _, gui in hidden do
			gui.Enabled = true
		end
		table.clear(hidden)
	end)
	local keepGallery = if config.keepGallery ~= nil then config.keepGallery else suite ~= "layout_geometry"
	local capabilities = { "roblox-client", inputCapability() }
	local records = {}
	local selected = {}
	for _, case in live.cases(suite) do
		local run = case.run
		if not run then
			continue
		end
		if not config.only or string.find(case.id, config.only, 1, true) then
			table.insert(selected, case.id)
		end
		local requirements = { "roblox-client", inputRequirement(suite, case) }
		for _, requirement in case.requires or {} do
			table.insert(requirements, requirement)
		end
		harness:case(case.id, {
			id = case.id,
			requires = requirements,
			run = function(context: VerifyContext)
				local caseKeepGallery = if case.keepGallery == nil then keepGallery else case.keepGallery
				for _, gui in playerGui:GetChildren() do
					if
						gui:IsA("ScreenGui")
						and gui.Enabled
						and (
							(
								string.sub(gui.Name, 1, 12) == "FacetGallery"
								and not (if case.probe then false else caseKeepGallery)
							) or (string.sub(gui.Name, 1, 9) == "Facet_Lab" and suite ~= "lab")
						)
					then
						gui.Enabled = false
						table.insert(hidden, gui)
					end
				end
				local record: Record = { id = case.id, contracts = case.contracts or {}, checks = {}, notes = {} }
				table.insert(records, record)
				local t = newCase(Facet, themes, record, context)
				active = context
				context:defer(function()
					active = nil
					if not record.held then
						t.cleanup()
					end
				end)
				baseline()
				local ran, problem = xpcall(function(): boolean
					context:step(case.id, function()
						run(t)
					end)
					return true
				end, traceback)
				attachNotes(context, record)
				if not ran then
					error(problem, 0)
				end
				if case.probe then
					context:expect(next(record.notes) ~= nil):toBe(true)
				else
					context:expect(#record.checks):toBeGreaterThan(0)
				end
			end,
		})
	end
	assert(#selected > 0, "no live cases matched the selection")
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(suite),
		capabilities = capabilities,
		selection = { ids = config.ids or selected },
		progress = if runId and progressToken
			then VerifyRoblox.progressChannel.publisher(runId, progressToken, function(message, context)
				LogService:GetLogger(VerifyRoblox.progressChannel.LOGGER)
					:Info(message, context :: { [string]: unknown })
			end)
			else nil,
	})
	return report
end

function live.begin(suite: string, id: string, config: { device: string? }?): string
	live.release()
	baselineDevice = if config then config.device or "none" else baselineDevice
	local Facet = loadFacet(storage:WaitForChild("Facet"))
	local found: Case?
	for _, case in live.cases(suite) do
		if case.id == id then
			found = case
		end
	end
	local setup = if found then found.setup else nil
	assert(found and setup, "no interactive case " .. id)
	local chosen: Case = found
	local record: Record = { id = chosen.id, contracts = chosen.contracts or {}, checks = {}, notes = {}, steps = {} }
	local t = newCase(Facet, themeModules(Facet), record)
	do
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local hidden = {}
		for _, gui in playerGui:GetChildren() do
			if
				gui:IsA("ScreenGui")
				and gui.Enabled
				and (
					(string.sub(gui.Name, 1, 12) == "FacetGallery" and not chosen.keepGallery)
					or string.sub(gui.Name, 1, 9) == "Facet_Lab"
				)
			then
				gui.Enabled = false
				table.insert(hidden, gui)
			end
		end
		t.cleanup = (function(inner: () -> ())
			return function()
				local ok, problem = pcall(inner)
				for _, gui in hidden do
					gui.Enabled = true
				end
				table.clear(hidden)
				if not ok then
					error(problem, 0)
				end
			end
		end)(t.cleanup)
	end
	local ready = false
	local value
	local harness = Verify.createHarness({ source = suite, now = os.clock, prefixIds = false })
	harness:case(id, {
		id = id,
		run = function(context: VerifyContext)
			context:defer(function()
				if not ready then
					t.cleanup()
				end
			end)
			value = setup(t)
			shared.FacetLiveHold = { cleanup = t.cleanup, value = value }
			shared.FacetLiveSession = { suite = suite, case = chosen, record = record, t = t, value = value }
			ready = true
		end,
	})
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(suite),
		capabilities = { "roblox-client" },
	})
	assert(report.passed == 1, Verify.format(report))
	return Verify.format(report)
end

function live.step(name: string): string
	local session = assert(shared.FacetLiveSession, "call live.begin first")
	local before = #session.record.checks
	table.insert(session.record.steps, name)
	local ok, problem = xpcall(session.case.steps[name], traceback, session.t, session.value)
	if not ok then
		session.t.check(name .. " ran", false, tostring(problem))
	end
	local lines = {}
	for index = before + 1, #session.record.checks do
		local check = session.record.checks[index]
		table.insert(lines, `{if check.ok then "ok  " else "FAIL"} {check.name} {HttpService:JSONEncode(check.detail)}`)
	end
	return table.concat(lines, "\n")
end

function live.finish(): string
	local session = assert(shared.FacetLiveSession, "call live.begin first")
	shared.FacetLiveSession = nil
	local record: Record = session.record
	local harness = Verify.createHarness({
		now = os.clock,
		source = session.suite,
		prefixIds = false,
		attachments = ATTACHMENTS,
	})
	harness:case(record.id, {
		id = record.id,
		run = function(context: VerifyContext)
			context:defer(live.release)
			attachNotes(context, record)
			context:expect(#record.checks):toBeGreaterThan(0)
			for _, check in record.checks do
				pcall(function()
					context:step(check.name, function()
						context:expect(check.ok):toBeTrueWith(HttpService:JSONEncode(check.detail))
					end)
				end)
			end
		end,
	})
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(session.suite),
		capabilities = { "roblox-client" },
	})
	return HttpService:JSONEncode(Verify.decode(report))
end

local PAD_KEYS: { [string]: Enum.KeyCode } = {
	DPadDown = Enum.KeyCode.Three,
	DPadLeft = Enum.KeyCode.Two,
	DPadRight = Enum.KeyCode.Four,
	ButtonA = Enum.KeyCode.Nine,
	ButtonB = Enum.KeyCode.Zero,
	ButtonX = Enum.KeyCode.Eight,
	ButtonY = Enum.KeyCode.Seven,
	ButtonL1 = Enum.KeyCode.R,
	ButtonR1 = Enum.KeyCode.O,
	ButtonL2 = Enum.KeyCode.E,
	ButtonR2 = Enum.KeyCode.P,
	Stick2Up = Enum.KeyCode.I,
	Stick2Left = Enum.KeyCode.J,
	Stick2Down = Enum.KeyCode.K,
	Stick2Right = Enum.KeyCode.L,
	StickUp = Enum.KeyCode.W,
	StickLeft = Enum.KeyCode.A,
	StickDown = Enum.KeyCode.S,
	StickRight = Enum.KeyCode.D,
}

function live.click(node: GuiObject, frames: number?)
	local virtual = virtualInput()
	local inset = game:GetService("GuiService"):GetGuiInset()
	local at = node.AbsolutePosition + node.AbsoluteSize / 2 + inset
	virtual:SendMousePosition(at)
	for _ = 1, 2 do
		RunService.RenderStepped:Wait()
	end
	virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, true)
	for _ = 1, 2 do
		RunService.RenderStepped:Wait()
	end
	virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, false)
	for _ = 1, frames or 4 do
		RunService.RenderStepped:Wait()
	end
end

function live.press(names: { string }, frames: number?): string
	local UserInputService = game:GetService("UserInputService")
	local virtual = virtualInput()
	local seen: { string } = {}
	local connection = UserInputService.InputBegan:Connect(function(input)
		table.insert(seen, `{input.UserInputType.Name}:{input.KeyCode.Name}`)
	end)
	local moved = UserInputService.InputChanged:Connect(function(input)
		if
			(input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2)
			and input.Position.Magnitude > 0.5
		then
			table.insert(seen, `{input.UserInputType.Name}:{input.KeyCode.Name}:{input.Position.X},{input.Position.Y}`)
		end
	end)
	local selections: { string } = {}
	local undelivered: { string } = {}
	for _, name in names do
		local first = #seen + 1
		local key = PAD_KEYS[name] or (Enum.KeyCode:FromName(name) :: Enum.KeyCode)
		virtual:SendKey(true, key, false)
		for _ = 1, frames or 3 do
			RunService.RenderStepped:Wait()
		end
		virtual:SendKey(false, key, false)
		for _ = 1, frames or 8 do
			RunService.RenderStepped:Wait()
		end
		if PAD_KEYS[name] then
			local delivered = false
			for index = first, #seen do
				delivered = delivered or string.sub(seen[index], 1, 9) == "Gamepad1:"
			end
			if not delivered then
				table.insert(undelivered, name)
			end
		end
		local selected = GuiService.SelectedObject
		table.insert(selections, `{name}>{if selected then selected.Name else "nil"}`)
	end
	connection:Disconnect()
	moved:Disconnect()
	assert(
		#undelivered == 0,
		"native controller input was not delivered; enable Studio Virtual controller: "
			.. table.concat(undelivered, ", ")
	)
	local session = shared.FacetLiveSession
	if session then
		local notes = session.record.notes
		notes.deliveredInput = notes.deliveredInput or {}
		for _, entry in seen do
			table.insert(notes.deliveredInput, entry)
		end
		notes.pressedSelections = notes.pressedSelections or {}
		for _, entry in selections do
			table.insert(notes.pressedSelections, entry)
		end
	end
	return HttpService:JSONEncode({ input = seen, selections = selections })
end

function live.release()
	local hold = shared.FacetLiveHold
	shared.FacetLiveHold = nil
	if hold then
		hold.cleanup()
	end
end

function live.save(name: string, json: string, dir: string?): number
	assert(active, "live.save needs a running case")
	active:attach(`{dir or "live"}/{name}.json`, "application/json", json)
	return #json
end

function live.case(source: string, id: string, body: () -> ()): string
	local harness =
		Verify.createHarness({ now = os.clock, source = source, prefixIds = false, attachments = ATTACHMENTS })
	harness:case(id, {
		id = id,
		run = function(context: VerifyContext)
			active = context
			context:defer(function()
				active = nil
			end)
			body()
		end,
	})
	local report = harness:run({
		executor = "roblox-studio",
		environment = reportEnvironment(source),
		capabilities = { "roblox-client" },
	})
	return HttpService:JSONEncode(Verify.decode(report))
end

local function collect(...: unknown): { [number]: unknown, n: number }
	return table.pack(...)
end

function live.signal(name: string, body: () -> ...unknown): ...unknown
	local context = assert(active, "live.signal needs a running case")
	local results: { [number]: unknown, n: number }
	context:step(name, function()
		results = collect(body())
	end)
	return table.unpack(results, 1, results.n)
end

local invokeSerial = 0

function live.invoke(target: Instance, command: string, argument: unknown?): unknown
	if target:IsA("BindableFunction") then
		local ok, result = pcall(function()
			return target:Invoke(command, argument)
		end)
		if ok then
			return result
		end
		if string.find(tostring(result), "cannot invoke", 1, true) == nil then
			error(result, 0)
		end
	end
	invokeSerial += 1
	local id = tostring(invokeSerial)
	local replyKey = "FacetReply_" .. id
	target:SetAttribute(replyKey, nil)
	target:SetAttribute("FacetRequest", HttpService:JSONEncode({ id = id, command = command, argument = argument }))
	local deadline = os.clock() + 60
	local raw = target:GetAttribute(replyKey)
	while raw == nil and os.clock() < deadline do
		RunService.Heartbeat:Wait()
		raw = target:GetAttribute(replyKey)
	end
	target:SetAttribute(replyKey, nil)
	assert(type(raw) == "string", `live.invoke timed out waiting for {target.Name}.{command}`)
	local reply = HttpService:JSONDecode(raw)
	if reply.ok ~= true then
		error(tostring(reply.value), 0)
	end
	return reply.value
end

return live
