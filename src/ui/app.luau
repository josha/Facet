--!strict
local firstFrame = require("./first_frame")
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ControlTypes = require("./control_types")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local Overlay = require("./overlay_types")
local freeze = require("./freeze")
local OverlayProps = require("./overlay_props")
local specimenView = require("./specimen")

export type Component = () -> ComposeTypes.Child
export type AppOptions = {
	types: Types.RobloxTypes?,
	services: Types.Services?,
	guiService: GuiService?,
	userInputService: UserInputService?,
	inputParent: Instance?,
	overlayParent: Instance?,
	toastParent: Types.Input<GuiBase2d?>?,
	toastMaxVisible: number?,
	toastQueueCapacity: number?,
	toastPaused: Types.Input<boolean>?,
	touchReservations: Types.Input<{ Types.TouchReservation }>?,
	controlSize: Types.Input<Types.ControlSize?>?,
	theme: Types.Input<ThemeTypes.ReadOnlyThemePackage>?,
	icons: Types.Input<{ [string]: ThemeTypes.IconEntry }>?,
	motionLevel: (Types.Input<Types.MotionLevel> | Types.Input<Types.MotionLevel?>)?,
	environment: Types.EnvironmentPreview?,
	keyboardNavigation: boolean?,
	escapeNavigation: boolean?,
	translator: Types.Input<Translator?>?,
	pressHaptic: (HapticEffect | Types.HapticKind)?,
	onError: ((unknown) -> ())?,
	strictBuild: boolean?,
	runtime: Types.Runtime?,
	parent: Instance?,
	name: string?,
	screen: Engine.ScreenGuiNativeProps?,
	sheet: ThemeTypes.ThemeOptions?,
	focusRing: boolean?,
	buttonGuides: Types.Input<boolean>?,
	suspendGameplay: boolean?,
}
export type AnchoredOptions = {
	source: Overlay.PopoverSource,
	edge: Overlay.Edge?,
	align: Overlay.Align?,
	gap: number?,
	crossOffset: number?,
	tail: boolean?,
	maxWidth: number?,
	maxHeight: number?,
	modal: boolean?,
	cancelPolicy: ("dismiss" | "none")?,
	onDismiss: ((Overlay.PopoverDismissReason) -> ())?,
}
export type ToastOptions = {
	isPresented: Types.ValueBoolean?,
	onPresentedChange: ((boolean, Overlay.ToastDismissReason?) -> ())?,
	key: string?,
	priority: number?,
	duration: number?,
	readFloor: number?,
	reading: Types.Input<Overlay.ToastReading>?,
	position: ("top" | "bottom")?,
	width: ("fill" | "hug")?,
	fade: boolean?,
	onDismiss: ((Overlay.ToastDismissReason) -> ())?,
}
export type ToastSpec = ToastOptions & {
	message: Types.ValueString?,
	title: Types.ValueString?,
	text: Types.ValueString?,
	icon: string?,
	status: string?,
	severity: string?,
	edge: ("top" | "bottom")?,
	action: Overlay.ToastAction?,
	closeButton: boolean?,
}
export type ToastInput = ((ControlTypes.Controls) -> Instance) | string | ToastSpec
export type Toast = { id: number, dismiss: () -> boolean }
export type MountOptions = { parent: Instance?, name: string?, screen: { [string]: unknown }? }
export type App = {
	runtime: Types.Runtime,
	UI: ControlTypes.Controls,
	mount: (component: Component, target: (Instance | MountOptions)?) -> (() -> (), ScreenGui),
	sheet: () -> StyleSheet,
	specimen: (parent: Instance?) -> (() -> (), ScreenGui),
	refusal: (control: string, spec: unknown) -> string?,
	construct: (control: string, spec: unknown) -> Instance,
	controlNames: () -> { string },
	prewarm: (names: { string }) -> () -> (),
	presentAnchored: (
		component: (ControlTypes.Controls) -> Instance,
		options: AnchoredOptions
	) -> (() -> (), ScreenGui),
	presentToast: (component: ToastInput, options: ToastOptions?) -> Toast,
	dispose: () -> (),
}
type RobloxModule = { read createRuntime: typeof(require("../vendor/compose/src/roblox").createRuntime) }
type StyleLinkHost = { StyleLink: ({ StyleSheet: unknown }) -> Instance }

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
				local enums = if settings.types then settings.types.Enum else Enum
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
				local enums = if settings.types then settings.types.Enum else Enum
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
					local enums = if settings.types then settings.types.Enum else Enum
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
		assert(type(component) == "function", "Facet app.presentAnchored: expected a component function")
		assert(
			type(options) == "table" and options.source ~= nil,
			"Facet app.presentAnchored: options.source is required"
		)
		local open = Compose.cell(true)
		local release: () -> () = function() end
		local released = false
		local spec: { [string]: unknown } = {}
		for key, value in (options :: unknown) :: { [string]: unknown } do
			spec[key] = value
		end
		spec.compact = "popover"
		spec.isPresented = open
		spec.onPresentedChange = function(value: boolean)
			open:set(value)
		end
		spec.onDismiss = function(reason: Overlay.PopoverDismissReason)
			if options.onDismiss then
				options.onDismiss(reason)
			end
			if not released then
				released = true
				release()
			end
		end
		spec.content = function(): Instance
			return component(UI)
		end
		spec.Name = "Anchored"
		local stop, screen = mount(function(): ComposeTypes.Child
			return UI.Popover((spec :: unknown) :: OverlayProps.PopoverSpec)
		end)
		release = stop
		local function close()
			if not released then
				released = true
				stop()
			end
		end
		return close, screen
	end
	local toasts = 0
	local toastLayer: ScreenGui? = nil
	local TOAST_STATUS_ICONS: { [string]: string } = freeze({
		info = "status.info",
		success = "status.success",
		warning = "status.warning",
		error = "status.error",
		danger = "status.error",
	})
	local function presentToast(component: ToastInput, options: ToastOptions?): Toast
		assert(
			type(component) == "function" or type(component) == "string" or type(component) == "table",
			"Facet app.presentToast: expected a component function, message string, or toast options table"
		)
		local spec: { [string]: unknown } = {}
		for key, value in (options or {}) :: { [string]: unknown } do
			spec[key] = value
		end
		local userDismiss: ((Overlay.ToastDismissReason) -> ())? = if options then options.onDismiss else nil
		if type(component) == "string" then
			spec.message = component
		elseif type(component) == "table" then
			if component.message ~= nil then
				spec.message = component.message
			elseif component.text ~= nil then
				spec.message = component.text
			elseif component.title ~= nil then
				spec.message = component.title
			end
			if component.icon ~= nil then
				spec.icon = component.icon
			end
			if component.action ~= nil then
				spec.action = component.action
			end
			if component.closeButton ~= nil then
				spec.closeButton = component.closeButton
			end
			if component.isPresented ~= nil then
				spec.isPresented = component.isPresented
			end
			if component.onPresentedChange ~= nil then
				spec.onPresentedChange = component.onPresentedChange
			end
			if component.key ~= nil then
				spec.key = component.key
			end
			if component.priority ~= nil then
				spec.priority = component.priority
			end
			if component.duration ~= nil then
				spec.duration = component.duration
			end
			if component.readFloor ~= nil then
				spec.readFloor = component.readFloor
			end
			if component.reading ~= nil then
				spec.reading = component.reading
			end
			if component.position ~= nil then
				spec.position = component.position
			elseif component.edge == "top" or component.edge == "bottom" then
				spec.position = component.edge
			end
			if component.width ~= nil then
				spec.width = component.width
			end
			if component.fade ~= nil then
				spec.fade = component.fade
			end
			if spec.icon == nil then
				local tone = component.status or component.severity
				if tone ~= nil and TOAST_STATUS_ICONS[tone] then
					spec.icon = TOAST_STATUS_ICONS[tone]
				end
			end
			if component.onDismiss ~= nil then
				userDismiss = component.onDismiss
			end
			assert(spec.message ~= nil, "Facet app.presentToast: toast table needs message (or text/title)")
		end
		local stop: () -> () = function() end
		local live = true
		local function finish()
			if live then
				live = false
				stop()
			end
		end
		spec.onDismiss = function(reason: Overlay.ToastDismissReason)
			if userDismiss then
				userDismiss(reason)
			end
			finish()
		end
		if type(component) == "function" then
			local build = component
			spec.content = function(): Instance
				local body = build(UI)
				assert(
					not (typeof(body) == "Instance" and body:GetAttribute("FacetOverlayPlaceholder") == true),
					"Facet app.presentToast: return toast content (such as UI.Text), not UI.Toast; app.presentToast already wraps the returned node in UI.Toast"
				)
				return body
			end
		end
		toasts += 1
		local id = toasts
		if toastLayer == nil or toastLayer.Parent == nil then
			local _, layer = mount(function(): ComposeTypes.Child
				return Host.Folder { Name = "Toasts" }
			end)
			layer.Name = (settings.name or "Facet") .. "Toasts"
			toastLayer = layer
		end
		stop = runtime.mountFragment(function(): { ComposeTypes.Child }
			spec.Name = `Toast{id}`
			return UI.provide(function(): { ComposeTypes.Child }
				return { UI.Toast((spec :: unknown) :: OverlayProps.ToastSpec) }
			end)
		end, assert(toastLayer))
		if not live then
			stop()
		end
		return freeze({
			id = id,
			dismiss = function(): boolean
				local was = live
				finish()
				return was
			end,
		})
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
