--!strict
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local storage = game:GetService("ReplicatedStorage")
local loadScreen: (Instance) -> GalleryScreen = require
local loadTheme: (Instance) -> ThemeModule = require
local loadDefinition: (Instance) -> Definition = require
local LiveEnvironment = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_environment)
local LiveGeometry = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_geometry)
local LiveInput = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_input)
type ShowcaseReport = typeof(require("@repo/tools/typecheck/live").ShowcaseReport)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type Area = typeof(require("@repo/tools/typecheck/live").Area)
type As = typeof(require("@repo/tools/typecheck/live").As)
type Get = typeof(require("@repo/tools/typecheck/live").Get)
type Maybe = typeof(require("@repo/tools/typecheck/live").Maybe)
type LoadScenario = typeof(require("@repo/tools/typecheck/live").LoadScenario)
type OpenExample = typeof(require("@repo/tools/typecheck/live").OpenExample)
type OpenOptions = typeof(require("@repo/tools/typecheck/live").OpenOptions)
type OpenScenario = typeof(require("@repo/tools/typecheck/live").OpenScenario)
type MotionLevel = typeof(require("@repo/examples/types").MotionLevel)
type Context = typeof(require("@repo/tools/typecheck/live").Context)
type DeviceOptions = typeof(require("@repo/tools/typecheck/live").DeviceOptions)
type GalleryContext = typeof(require("@repo/tools/typecheck/live").GalleryContext)
type GalleryOptions = typeof(require("@repo/tools/typecheck/live").GalleryOptions)
type MountEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type MountOptions = typeof(require("@repo/tools/typecheck/live").MountOptions)
type Record = typeof(require("@repo/tools/typecheck/live").Record)
type Test = typeof(require("@repo/tools/typecheck/live").Test)
type ThemeEntry = typeof(require("@repo/tools/typecheck/live").ThemeEntry)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type VerifyContext = typeof(require("@repo/tools/typecheck/live").VerifyContext)
type GalleryScreen = typeof(require("@repo/examples/gallery/client/screen"))
type ThemeModule = typeof(require("@repo/examples/types").ThemeModule)
type Definition = typeof(require("@repo/examples/types").Definition)
type Use = LiveEnvironment.Use

local StandardIcons = LiveEnvironment.StandardIcons
local robloxTypes = LiveEnvironment.robloxTypes
local findScript = LiveEnvironment.findScript
local encode = LiveEnvironment.encode
local environment = LiveEnvironment.environment
local demos = LiveEnvironment.demos
local extend = LiveEnvironment.extend
local rectOf = LiveGeometry.rectOf
local fits = LiveGeometry.fits
local visible = LiveGeometry.visible
local clipped = LiveGeometry.clipped
local offenders = LiveGeometry.offenders
local invoke = LiveInput.invoke

local baselineDevice = { current = "none" }

type Hold = { cleanup: () -> (), value: unknown }
type Holds = { get: () -> Hold?, set: (Hold) -> () }

local function buildCase(
	Facet: FacetModule,
	themes: { ThemeEntry },
	record: Record,
	context: VerifyContext?,
	holds: Holds
): Test
	local t = {}
	local cleanups: { () -> () } = {}
	t.Facet = Facet
	t.themes = themes
	t.environment = environment()
	t.invoke = invoke :: (Instance, string, unknown?) -> ShowcaseReport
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
	t.rect, t.fits, t.visible = rectOf, fits, visible
	t.clipped, t.offenders = clipped, offenders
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
			if baselineDevice.current == "keep" then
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
		holds.set({ cleanup = t.cleanup, value = value })
		record.held = true
	end
	function t.held(): unknown
		local hold = holds.get()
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

return { baselineDevice = baselineDevice, buildCase = buildCase }
