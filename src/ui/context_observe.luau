--!strict
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local preferredInput = require("./preferred_input")
local hostSelection = require("./host_selection")
local STYLED: ComposeTypes.ObserveOptions = { styled = true }

local GEOMETRY: { [string]: ComposeTypes.ObserveOptions } = {
	AbsoluteSize = { frame = true, poll = true },
	AbsolutePosition = { frame = true },
	AbsoluteContentSize = { frame = true },
	AbsoluteWindowSize = { frame = true, poll = true },
	AbsoluteCanvasSize = { frame = true },
	AbsoluteCellSize = { frame = true },
	AbsoluteCellCount = { frame = true },
	AbsoluteRotation = { frame = true },
	TextBounds = { frame = true, poll = true },
	TextFits = { frame = true },
}

local PREVIEWED: {
	[string]: {
		key: string,
		enum: ("PreferredInput" | "PreferredTextSize" | "DisplaySize")?,
		read: (Shared.EnvironmentPreview) -> unknown,
	},
} =
	{
		PreferredInput = {
			key = "preferredInput",
			enum = "PreferredInput",
			read = function(preview)
				return preview.preferredInput
			end,
		},
		TouchEnabled = {
			key = "touchEnabled",
			read = function(preview)
				return preview.touchEnabled
			end,
		},
		MouseEnabled = {
			key = "mouseEnabled",
			read = function(preview)
				return preview.mouseEnabled
			end,
		},
		GamepadEnabled = {
			key = "gamepadEnabled",
			read = function(preview)
				return preview.gamepadEnabled
			end,
		},
		KeyboardEnabled = {
			key = "keyboardEnabled",
			read = function(preview)
				return preview.keyboardEnabled
			end,
		},
		PreferredTextSize = {
			key = "preferredTextSize",
			enum = "PreferredTextSize",
			read = function(preview)
				return preview.preferredTextSize
			end,
		},
		ViewportDisplaySize = {
			key = "displaySize",
			enum = "DisplaySize",
			read = function(preview)
				return preview.displaySize
			end,
		},
	}
local previewKeys: { [string]: boolean } = { viewportSize = true, viewingDistance = true, overscanInsets = true }
for _, entry in PREVIEWED do
	previewKeys[entry.key] = true
end

local function validatePreview(preview: unknown)
	if preview == nil or preview == false then
		return
	end
	assert(type(preview) == "table", "Facet.controls: environment must be a table")
	for key in preview do
		assert(
			type(key) == "string" and previewKeys[key],
			`Facet.controls: unknown environment option '{tostring(key)}'`
		)
	end
end

export type Observation = {
	preview: Shared.EnvironmentPreview,
	observeStyled: (Instance, string) -> ComposeTypes.ReadOnlyValue<unknown>,
}

return function(ctx: Shared.Context, config: Shared.Config, services: Shared.Services): Observation
	local Compose, runtime, Enum = ctx.Compose, ctx.runtime, ctx.types.Enum
	local framed = services.RunService ~= nil and dataModel() ~= nil
	local sharedObservations: {
		[Instance]: { [string]: ComposeTypes.AcquireSharedResource<ComposeTypes.ReadOnlyValue<unknown>> },
	} = setmetatable(
		{},
		{ __mode = "ks" }
	)
	local preview: Shared.EnvironmentPreview = config.environment or {}
	validatePreview(config.environment)
	local function previewed(
		property: string,
		engine: ComposeTypes.ReadOnlyValue<unknown>
	): ComposeTypes.ReadOnlyValue<unknown>
		local entry = PREVIEWED[property]
		local source = if entry then entry.read(preview) else nil
		if source == nil then
			return engine
		end
		local enumName = entry.enum
		return Compose.formula(function(use: ComposeTypes.Use): unknown
			local value = ctx.read(source, use)
			if value == nil then
				return use(engine)
			end
			if enumName and type(value) == "string" then
				local item = assert(
					if enumName == "PreferredInput"
						then Enum.PreferredInput:FromName(value)
						elseif enumName == "PreferredTextSize" then Enum.PreferredTextSize:FromName(value)
						else Enum.DisplaySize:FromName(value),
					`Facet.controls: environment {entry.key} '{value}' is not a {enumName}`
				)
				return item
			end
			return value
		end)
	end
	local pointed = false
	ctx.selectionInput = function(): "Keyboard" | "Gamepad" | "Pointer"
		local keys = config.userInputService
		if keys == nil then
			return "Pointer"
		end
		local ok, last = pcall(function()
			return keys:GetLastInputType()
		end)
		if ok and last == Enum.UserInputType.Keyboard then
			return "Keyboard"
		elseif ok and last and string.find(last.Name, "^Gamepad") then
			return "Gamepad"
		end
		return if keys.PreferredInput == Enum.PreferredInput.Gamepad and not pointed then "Gamepad" else "Pointer"
	end
	local function observe(node: Instance, property: string): ComposeTypes.ReadOnlyValue<unknown>
		local selection = property == "SelectedObject"
		local seam = selection and node == config.guiService
		local preferred = property == "PreferredInput" and node == config.userInputService
		local singleton = not selection
			and not preferred
			and (node == config.userInputService or node == config.guiService)
		if not selection and not preferred and not singleton then
			return previewed(property, runtime.observe(node, property, if framed then GEOMETRY[property] else nil))
		end
		local input = if preferred then config.userInputService else nil
		local byProperty = sharedObservations[node]
		if byProperty == nil then
			byProperty = {}
			sharedObservations[node] = byProperty
		end
		local acquire = byProperty[property]
		if not acquire then
			if singleton then
				acquire = Compose.createSharedResource(function(): (ComposeTypes.ReadOnlyValue<unknown>, (() -> ())?)
					local cell: ComposeTypes.ReadOnlyValue<unknown>? = nil
					local scope = Compose.createRootOwner(function()
						cell = runtime.observe(node, property, if framed then GEOMETRY[property] else nil)
						Compose.cleanup(function()
							byProperty[property] = nil
							if next(byProperty) == nil then
								sharedObservations[node] = nil
							end
						end)
					end, runtime.reactor)
					return assert(cell), scope.dispose
				end)
			else
				acquire = Compose.createSharedResource(function(): (ComposeTypes.ReadOnlyValue<unknown>, (() -> ())?)
					local cell: ComposeTypes.Value<unknown>? = nil
					local scope = Compose.createRootOwner(function()
						local observation = assert(runtime.host.observation)
						local source = if selection then nil else runtime.observe(node, property)
						local function read(): unknown
							return if seam then ctx.selection.get() else observation.readProperty(node, property)
						end
						local initial = if source then source:peek() else read()
						local value = Compose.cell(initial)
						local keyService = config.userInputService
						if selection and keyService and keyService.GetLastInputType then
							pointed = false
							runtime.connect(keyService, "LastInputTypeChanged", function(kind: Enum.UserInputType)
								pointed = kind == Enum.UserInputType.Touch or string.find(kind.Name, "^Mouse") ~= nil
							end)
						end
						local stopNudges: (() -> ())? = nil
						local function clearNudges()
							if stopNudges then
								stopNudges()
								stopNudges = nil
							end
						end
						local publish: (unknown, boolean?) -> ()
						publish = function(current: unknown, changed: boolean?)
							local keys, gui = config.userInputService, config.guiService
							if
								selection
								and gui
								and keys
								and keys.PreferredInput == Enum.PreferredInput.Touch
								and current ~= nil
							then
								ctx.selection.set(nil)
								current = nil
							elseif
								preferred
								and gui
								and current == Enum.PreferredInput.Touch
								and ctx.selection.get() ~= nil
							then
								ctx.selection.set(nil)
							end
							if
								input and preferredInput.withheld(input, current, Enum.PreferredInput.KeyboardAndMouse)
							then
								stopNudges = stopNudges
									or preferredInput.nudges(input, Enum, function()
										publish(assert(source):peek())
									end)
								return
							end
							clearNudges()
							value:set(current)
							if selection and changed ~= false then
								for _, hook in ctx.selectionHooks do
									hook(current)
								end
							end
						end
						if selection then
							local function refresh()
								publish(read())
							end
							Compose.cleanup(
								if seam
									then ctx.selection.changed(refresh)
									else observation.observeProperty(node, property, refresh)
							)
							publish(initial, false)
						else
							Compose.watch(function(use: ComposeTypes.Use)
								publish(use(assert(source)))
							end)
						end
						Compose.cleanup(clearNudges)
						Compose.cleanup(function()
							byProperty[property] = nil
							if next(byProperty) == nil then
								sharedObservations[node] = nil
							end
						end)
						cell = value
					end, runtime.reactor)
					return assert(cell), scope.dispose
				end)
			end
			byProperty[property] = acquire
		end
		return previewed(property, assert(acquire)())
	end
	local function observers(watch: (Instance, string) -> ComposeTypes.ReadOnlyValue<unknown>): Shared.Observe
		local bound: { [string]: (Instance) -> ComposeTypes.ReadOnlyValue<unknown> } = {}
		setmetatable(bound, {
			__index = function(_, property: string): (Instance) -> ComposeTypes.ReadOnlyValue<unknown>
				local read = function(node: Instance): ComposeTypes.ReadOnlyValue<unknown>
					return watch(node, property)
				end
				bound[property] = read
				return read
			end,
		})
		return bound :: Shared.Observe
	end
	ctx.selectionHooks = {}
	ctx.observe = observers(observe)
	local queued: { [() -> ()]: boolean } = {}
	local stopQueue: (() -> ())? = nil
	local function flush()
		local due = queued
		queued = {}
		local stop = stopQueue
		stopQueue = nil
		if stop then
			stop()
		end
		for work in due do
			work()
		end
	end
	ctx.afterLayout = function(work: () -> ()): () -> ()
		local frames = runtime.host.frames
		if not framed or frames == nil then
			return work
		end
		local live = true
		local function run()
			if live then
				work()
			end
		end
		Compose.cleanup(function()
			live = false
			queued[run] = nil
			local stop = stopQueue
			if stop ~= nil and next(queued) == nil then
				stopQueue = nil
				stop()
			end
		end)
		return function()
			if not live or queued[run] then
				return
			end
			queued[run] = true
			if stopQueue == nil then
				stopQueue = frames.onFrame(flush)
			end
		end
	end
	ctx.selection = hostSelection(ctx, function(gui: GuiService): ComposeTypes.ReadOnlyValue<GuiObject?>
		return ctx.observe.SelectedObject(gui)
	end)
	local function observeStyled(node: Instance, property: string): ComposeTypes.ReadOnlyValue<unknown>
		return runtime.observe(node, property, STYLED)
	end
	ctx.observeStyled = observers(observeStyled)
	return { preview = preview, observeStyled = observeStyled }
end
