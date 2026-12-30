--!strict
local firstFrame = require("./first_frame")
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ControlTypes = require("./control_types")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local freeze = require("./freeze")
local OverlayProps = require("./overlay_props")
local specimenView = require("./specimen")
local AppTypes = require("./app_types")

export type Component = AppTypes.Component
export type AppOptions = AppTypes.AppOptions
export type AnchoredOptions = AppTypes.AnchoredOptions
export type ToastOptions = AppTypes.ToastOptions
export type ToastSpec = AppTypes.ToastSpec
export type ToastInput = AppTypes.ToastInput
export type Toast = AppTypes.Toast
export type MountOptions = AppTypes.MountOptions
export type App = AppTypes.App
type RobloxModule = { read createRuntime: typeof(require("../vendor/compose/src/roblox").createRuntime) }
type StyleLinkHost = { StyleLink: ({ StyleSheet: unknown }) -> Instance }

type ToastPresenter = (component: ToastInput, options: ToastOptions?) -> Toast
type Presentations = typeof(require("./app_presentations"))
local loadedPresentations: Presentations? = nil

local function presentations(): Presentations
	local module = loadedPresentations
	if module == nil then
		local loaded = require("./app_presentations")
		loadedPresentations = loaded
		return loaded
	end
	return module
end

local function liveClient(): boolean
	local ok, running = pcall(function(): boolean
		local service = assert(dataModel()):GetService("RunService")
		return service:IsRunning() and service:IsClient()
	end)
	return ok and running == true
end

local function playerGui(): Instance
	local game = dataModel()
	local players = game and game:GetService("Players")
	local player = players and players.LocalPlayer
	if player == nil then
		error("Facet app.mount: there is no PlayerGui here. Give a parent to Facet.app or to app.mount.", 3)
	end
	return player:WaitForChild("PlayerGui")
end

return function(
	Compose: Types.ComposeModule,
	roblox: RobloxModule,
	controls: ControlTypes.Factory,
	themes: ThemeTypes.Themes,
	options: AppOptions?
): App
	local settings: AppOptions = options or {}
	local owned = settings.runtime == nil
	local runtime = settings.runtime or roblox.createRuntime()
	local enums = if settings.types then settings.types.Enum else Enum
	local live = liveClient()
	local buildMode = { strict = if settings.strictBuild ~= nil then settings.strictBuild else not live }
	local controlSettings = (table.clone(settings) :: unknown) :: Types.Config
	controlSettings.buildMode = buildMode
	local UI = controls(Compose, runtime, controlSettings)
	local Host = (runtime.constructors :: unknown) :: Engine.Host
	local Links = (runtime.constructors :: unknown) :: StyleLinkHost
	local stops: { () -> () } = {}
	local disposed = false
	local shared: StyleSheet? = nil
	local function sharedSheet(target: Instance?): StyleSheet
		local known = shared
		if known then
			return known
		end
		local home = settings.parent
		if home == nil then
			local ok, found = pcall(playerGui)
			home = if ok then found else target
		end
		if home == nil then
			error("Facet app.sheet: there is no PlayerGui here. Give a parent to Facet.app.", 3)
		end
		local made: StyleSheet? = nil
		local sheetHome = assert(home)
		local wrapPersistent = false
		if sheetHome:IsA("PlayerGui") then
			local owner = sheetHome.Parent
			local scripts = if owner ~= nil then owner:FindFirstChildOfClass("PlayerScripts") else nil
			if scripts ~= nil then
				sheetHome = scripts
			elseif live then
				wrapPersistent = true
			end
		end
		local stopSheet = runtime.mount(function(): ComposeTypes.Node
			local supplied: ThemeTypes.ThemeOptions = settings.sheet or {}
			local sheetOptions = table.clone(supplied)
			if sheetOptions.types == nil then
				sheetOptions.types = settings.types
			end
			if sheetOptions.motionLevel == nil then
				sheetOptions.motionLevel = settings.motionLevel
			end
			if sheetOptions.tenFoot == nil then
				sheetOptions.tenFoot = UI.environment().isTenFoot
			end
			local sheet = themes.createStyleSheet(runtime, settings.theme, sheetOptions)
			made = sheet
			if wrapPersistent then
				local holder: Engine.ScreenGuiNativeProps = {
					Name = "FacetStyles",
					ResetOnSpawn = false,
					ZIndexBehavior = enums.ZIndexBehavior.Sibling,
					sheet,
				}
				return Host.ScreenGui(holder)
			end
			return sheet
		end, sheetHome)
		table.insert(stops, 1, function()
			shared = nil
			stopSheet()
		end)
		local sheet = assert(made)
		shared = sheet
		return sheet
	end
	local function mount(component: Component, place: (Instance | MountOptions)?): (() -> (), ScreenGui)
		assert(not disposed, "Facet app.mount: the app is disposed")
		assert(type(component) == "function", "Facet app.mount: expected a component function")
		local options: MountOptions = {}
		local parent: Instance? = nil
		if type(place) == "table" and getmetatable(place :: {}) == nil then
			options = place :: MountOptions
			parent = options.parent
		elseif place ~= nil then
			parent = place :: Instance
		end
		local target = parent or settings.parent or playerGui()
		local sheet = sharedSheet(target)
		local screen: ScreenGui? = nil
		local stop = runtime.mount(function(): ComposeTypes.Node
			return UI.provide(function(): ComposeTypes.Node
				local props: { [unknown]: unknown } = {}
				for _, source in { settings.screen or {}, options.screen or {} } do
					for key, value in source :: { [unknown]: unknown } do
						assert(type(key) == "string", "Facet app: screen takes native ScreenGui properties only")
						props[key] = value
					end
				end
				props.Name = options.name or props.Name or settings.name or "Facet"
				if props.ScreenInsets == nil and props.IgnoreGuiInset == nil then
					props.ScreenInsets = enums.ScreenInsets.CoreUISafeInsets
				end
				if props.SafeAreaCompatibility == nil then
					props.SafeAreaCompatibility = enums.SafeAreaCompatibility.None
				end
				if props.ResetOnSpawn == nil then
					props.ResetOnSpawn = false
				end
				if props.ZIndexBehavior == nil then
					props.ZIndexBehavior = enums.ZIndexBehavior.Sibling
				end
				props[1] = Links.StyleLink { StyleSheet = Compose.static(sheet) }
				props[2] = component()
				if target:IsA("PlayerGui") and settings.focusRing ~= false then
					props[3] = UI.focusRing(target)
				end
				local root = Host.ScreenGui(props :: Engine.ScreenGuiNativeProps)
				screen = root
				if live then
					Compose.cleanup(firstFrame.watch(runtime, root))
				end
				return root
			end)
		end, target)
		if live then
			firstFrame.mounted(runtime, assert(screen))
		end
		local stopped = false
		local function release()
			if not stopped then
				stopped = true
				local index = table.find(stops, release)
				if index then
					table.remove(stops, index)
				end
				stop()
			end
		end
		table.insert(stops, release)
		return release, assert(screen)
	end
	local members = (UI :: unknown) :: { [string]: unknown }
	local function refusal(control: string, spec: unknown): string?
		assert(not disposed, "Facet app.refusal: the app is disposed")
		local construct = ((UI :: unknown) :: { [string]: (unknown) -> Instance })[control]
		if construct == nil then
			error(`Facet app.refusal: there is no control named '{tostring(control)}'`, 2)
		end
		local previous = buildMode.strict
		buildMode.strict = true
		local ok, failure = pcall(function()
			Compose.withRootOwner(function()
				Host.ScreenGui { construct(spec) }
			end)
		end)
		buildMode.strict = previous
		if ok then
			return nil
		end
		local text = tostring(failure)
		return string.match(text, "^[^\n]-:%d+: (.*)$") or text
	end
	local function construct(control: string, spec: unknown): Instance
		assert(not disposed, "Facet app.construct: the app is disposed")
		local member = if type(control) == "string" and string.match(control, "^%u") ~= nil
			then members[control]
			else nil
		if type(member) ~= "function" then
			error(`Facet app.construct: there is no control named '{tostring(control)}'`, 2)
		end
		return (member :: (unknown) -> Instance)(spec)
	end
	local function controlNames(): { string }
		local names: { string } = {}
		for name in members do
			table.insert(names, name)
		end
		table.sort(names)
		return names
	end
	local function prewarm(names: { string }): () -> ()
		assert(not disposed, "Facet app.prewarm: the app is disposed")
		assert(type(names) == "table", "Facet app.prewarm: expected a list of control names")
		local queue = table.clone(names)
		local index = 0
		local stop: (() -> ())? = nil
		local function cancel()
			local current = stop
			stop = nil
			if current then
				current()
			end
		end
		local function step()
			index += 1
			local name = queue[index]
			if name == nil or disposed then
				cancel()
				return
			end
			local _ = members[name]
		end
		local frames = runtime.host.frames
		if frames then
			stop = frames.onFrame(step)
			table.insert(stops, cancel)
		else
			for _ in queue do
				step()
			end
		end
		return cancel
	end
	local function presentAnchored(
		component: (ControlTypes.Controls) -> Instance,
		options: AnchoredOptions
	): (() -> (), ScreenGui)
		return presentations().anchored(Compose, UI, mount, function(spec: { [unknown]: unknown }): Instance
			return UI.Popover((spec :: unknown) :: OverlayProps.PopoverSpec)
		end, component, options)
	end
	local toastPresenter: ToastPresenter? = nil
	local function presentToast(component: ToastInput, options: ToastOptions?): Toast
		local present = toastPresenter
		if present == nil then
			local made: ToastPresenter = presentations().toastPresenter(UI, runtime, mount, function(): Instance
				return Host.Folder { Name = "Toasts" }
			end, function(spec: { [unknown]: unknown }): Instance
				return UI.Toast((spec :: unknown) :: OverlayProps.ToastSpec)
			end, settings)
			toastPresenter = made
			return made(component, options)
		end
		return present(component, options)
	end
	local function dispose()
		if disposed then
			return
		end
		disposed = true
		for index = #stops, 1, -1 do
			stops[index]()
		end
		if owned then
			runtime:dispose()
		end
	end
	return freeze({
		runtime = runtime,
		UI = UI,
		mount = mount,
		sheet = function(): StyleSheet
			assert(not disposed, "Facet app.sheet: the app is disposed")
			return sharedSheet(nil)
		end,
		specimen = function(parent: Instance?): (() -> (), ScreenGui)
			return mount(function(): ComposeTypes.Child
				return specimenView(UI, Compose)
			end, parent)
		end,
		refusal = refusal,
		construct = construct,
		controlNames = controlNames,
		prewarm = prewarm,
		presentAnchored = presentAnchored,
		presentToast = presentToast,
		dispose = dispose,
	})
end
