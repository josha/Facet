--!strict
--!native
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local adaptive = require("./adaptive")
local preferredInput = require("./preferred_input")
local support = require("./theme_support")
local controlEnvironment = require("./control_environment")

local alternativesCache: { [string]: { { string } } } = {}
local function classesIn(selector: string): { { string } }
	local cached = alternativesCache[selector]
	if cached then
		return cached
	end
	local alternatives: { { string } } = {}
	for _, part in string.split(selector, ",") do
		local classes: { string } = {}
		for class in string.gmatch(part, "%.([%w_%-]+)") do
			table.insert(classes, class)
		end
		table.insert(alternatives, classes)
	end
	alternativesCache[selector] = alternatives
	return alternatives
end

export type Preferences = {
	nativeTextSize: Engine.Input<unknown>?,
	transparency: Engine.Input<number>?,
	hover: Engine.Input<boolean>?,
	distant: Engine.Input<boolean>?,
}

local function preferences(
	Compose: typeof(ComposeTypes),
	settings: ThemeTypes.ThemeOptions,
	types: Engine.RobloxTypes,
	textPreference: boolean
): Preferences
	local function preference<T>(gui: GuiService, property: string, sample: () -> T): ComposeTypes.Value<T>
		local source = Compose.cell(sample())
		local connection = gui:GetPropertyChangedSignal(property):Connect(function()
			source:set(sample())
		end)
		Compose.cleanup(function()
			connection:Disconnect()
		end)
		return source
	end
	local nativeTextSize: Engine.Input<unknown>? = nil
	if textPreference then
		local game = dataModel()
		local gui = game and game:GetService("GuiService")
		if gui then
			nativeTextSize = preference(gui, "PreferredTextSize", function()
				return gui.PreferredTextSize
			end)
		end
	end
	local preferredTransparency = settings.preferredTransparency
	if preferredTransparency == nil then
		local game = dataModel()
		local gui = game and game:GetService("GuiService")
		if gui then
			preferredTransparency = preference(gui, "PreferredTransparency", function()
				return gui.PreferredTransparency
			end)
		end
	end
	local hover: Engine.Input<boolean>? = nil
	do
		local game = dataModel()
		local input = game and game:GetService("UserInputService")
		if input then
			local held = input.PreferredInput
			local stopNudges: (() -> ())? = nil
			local refresh: () -> ()
			local function pointing(): boolean
				local current = input.PreferredInput
				if preferredInput.withheld(input, current, types.Enum.PreferredInput.KeyboardAndMouse) then
					stopNudges = stopNudges or preferredInput.nudges(input, types.Enum, refresh)
				else
					held = current
					if stopNudges then
						stopNudges()
						stopNudges = nil
					end
				end
				return held ~= types.Enum.PreferredInput.Touch
			end
			local source = Compose.cell(false)
			hover = source
			refresh = function()
				source:set(pointing())
			end
			refresh()
			local connection = input:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
			Compose.cleanup(function()
				connection:Disconnect()
				if stopNudges then
					stopNudges()
				end
			end)
		end
	end
	local distant: Engine.Input<boolean>? = settings.tenFoot
	if distant == nil then
		local game = dataModel()
		local gui = game and game:GetService("GuiService")
		local input = game and game:GetService("UserInputService")
		if gui and input then
			local interface = false
			pcall(function()
				interface = gui:IsTenFootInterface()
			end)
			local function sample(): boolean
				return adaptive.isTenFoot({
					tenFootInterface = interface,
					displaySize = if typeof(gui.ViewportDisplaySize) == "EnumItem"
						then gui.ViewportDisplaySize.Name
						else nil,
					mouse = input.MouseEnabled,
					touch = input.TouchEnabled,
				})
			end
			local source = Compose.cell(sample())
			distant = source
			local function refresh()
				source:set(sample())
			end
			local connections = {
				gui:GetPropertyChangedSignal("ViewportDisplaySize"):Connect(refresh),
				input:GetPropertyChangedSignal("MouseEnabled"):Connect(refresh),
				input:GetPropertyChangedSignal("TouchEnabled"):Connect(refresh),
			}
			Compose.cleanup(function()
				for _, connection in connections do
					connection:Disconnect()
				end
			end)
		end
	end
	return {
		nativeTextSize = nativeTextSize,
		transparency = preferredTransparency,
		hover = hover,
		distant = distant,
	}
end

export type Demand = {
	driven: boolean,
	tracked: boolean,
	arrivals: ComposeTypes.Value<number>,
	wanted: (string) -> boolean,
}

local function demand(
	Compose: typeof(ComposeTypes),
	runtime: ComposeTypes.Runtime,
	settings: ThemeTypes.ThemeOptions
): Demand
	local tagService: CollectionService? = settings.collectionService
	if tagService == nil then
		local game = dataModel()
		tagService = game and game:GetService("CollectionService")
	end
	local tagTracker: support.TagTracker? = if tagService == nil
			and controlEnvironment(Compose).read()[runtime] ~= nil
		then support.ensureTagTracker(runtime)
		else nil
	local demandDriven = tagService ~= nil or tagTracker ~= nil
	local present: { [string]: boolean } = {}
	local awaited: { [string]: RBXScriptConnection } = {}
	local awaitedTags: { [string]: boolean } = {}
	local arrivals = Compose.cell(0)
	local trackerListener: ((string) -> ())? = nil
	if tagTracker ~= nil then
		local function onTag(class: string)
			if awaitedTags[class] and not present[class] then
				present[class] = true
				awaitedTags[class] = nil
				arrivals:set(arrivals:peek() + 1)
			end
		end
		trackerListener = onTag
		table.insert(tagTracker.listeners, onTag)
	end
	local function inUse(service: CollectionService, class: string): boolean
		if present[class] then
			return true
		end
		if not awaited[class] then
			if #service:GetTagged(class) > 0 then
				present[class] = true
				return true
			end
			awaited[class] = service:GetInstanceAddedSignal(class):Connect(function()
				local connection = awaited[class]
				if connection and not present[class] then
					present[class] = true
					connection:Disconnect()
					arrivals:set(arrivals:peek() + 1)
				end
			end)
		end
		return false
	end
	local function inUseTracked(tracker: support.TagTracker, class: string): boolean
		if present[class] then
			return true
		end
		if tracker.tags[class] then
			present[class] = true
			return true
		end
		awaitedTags[class] = true
		return false
	end
	local function classInUse(class: string): boolean
		if tagService ~= nil then
			return inUse(tagService, class)
		end
		return tagTracker == nil or inUseTracked(tagTracker, class)
	end
	local function wanted(selector: string): boolean
		if not demandDriven then
			return true
		end
		for _, classes in classesIn(selector) do
			local complete = true
			for _, class in classes do
				if not classInUse(class) then
					complete = false
					break
				end
			end
			if complete then
				return true
			end
		end
		return false
	end
	Compose.cleanup(function()
		for _, connection in awaited do
			connection:Disconnect()
		end
		table.clear(awaited)
		if tagTracker ~= nil and trackerListener ~= nil then
			local position = table.find(tagTracker.listeners, trackerListener)
			if position ~= nil then
				table.remove(tagTracker.listeners, position)
			end
		end
	end)
	return { driven = demandDriven, tracked = tagTracker ~= nil, arrivals = arrivals, wanted = wanted }
end

local function trackSubtree(Compose: typeof(ComposeTypes), runtime: ComposeTypes.Runtime, sheet: StyleSheet)
	local descendantConnection: RBXScriptConnection? = nil
	local function watchParent()
		if descendantConnection ~= nil then
			descendantConnection:Disconnect()
			descendantConnection = nil
		end
		local parent = sheet.Parent
		if parent ~= nil then
			support.noteSubtreeTags(runtime, parent)
			descendantConnection = parent.DescendantAdded:Connect(function(descendant: Instance)
				support.noteTagsOn(runtime, descendant)
			end)
		end
	end
	local parentConnection = sheet:GetPropertyChangedSignal("Parent"):Connect(watchParent)
	Compose.cleanup(function()
		parentConnection:Disconnect()
		if descendantConnection ~= nil then
			descendantConnection:Disconnect()
			descendantConnection = nil
		end
	end)
end

local function preload(settings: ThemeTypes.ThemeOptions, assets: { read [string]: ThemeTypes.Asset })
	local content: { string } = {}
	for _, asset in assets do
		local id = asset.content or asset.contentId
		if type(id) == "string" and id ~= "" and asset.preload ~= "lazy" then
			table.insert(content, id)
		end
	end
	if #content > 0 then
		local provider: ContentProvider? = settings.contentProvider
		if provider == nil then
			local game: DataModel? = dataModel()
			if game then
				provider = game:GetService("ContentProvider")
			end
		end
		if provider then
			local target = provider
			if task then
				task.spawn(target.PreloadAsync, target, content)
			else
				target:PreloadAsync(content)
			end
		end
	end
end

return { preferences = preferences, demand = demand, trackSubtree = trackSubtree, preload = preload }
