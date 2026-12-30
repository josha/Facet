--!strict
local context = require("@self/context")
local Types = require("@self/control_types")
local freeze = require("@self/freeze")
local controlEnvironment = require("@self/control_environment")
local themeSupport = require("@self/theme_support")

type Group = { names: { string }, install: () -> () }

local function group(names: { string }, install: () -> ()): Group
	return { names = names, install = install }
end

local function once<T>(make: () -> T): () -> T
	local made = false
	local value: T
	return function(): T
		if not made then
			value = make()
			made = true
		end
		return value
	end
end

return function(Compose: Types.ComposeModule, runtime: Types.Runtime, options: Types.Config?): Types.Controls
	local environment = controlEnvironment(Compose)
	if options == nil then
		local inherited = environment.read()[runtime]
		if inherited ~= nil then
			return inherited
		end
	end
	local ctx = context(Compose, runtime, options)
	local installed: { [string]: unknown } = {}
	local UI = (installed :: unknown) :: Types.Controls
	local controls: Types.Controls
	installed.provide = function<R...>(body: () -> R...): R...
		if game == nil then
			themeSupport.ensureTagTracker(runtime)
		end
		local inherited = table.clone(environment.read())
		inherited[runtime] = controls
		return environment.provide(inherited, body)
	end

	local surfaces = once(function()
		return require("@self/nav_modal")(ctx)
	end)
	local inputKit = once(function()
		return require("@self/input_kit")(ctx)
	end)
	local media = once(function()
		return require("@self/media_shared")(ctx)
	end)
	local surfaceParts = once(function()
		return require("@self/nav_surface_parts")(ctx)
	end)
	local pageLayers = once(function()
		return require("@self/nav_page_layers")(ctx)
	end)
	local lists = once(function()
		return require("@self/collections")(ctx, UI)
	end)
	local function deferredHelp(anchor: GuiObject, value: unknown, plate: unknown)
		surfaces()
		local show = ctx.showHelp
		if type(show) == "function" and show ~= deferredHelp then
			(show :: (GuiObject, unknown, unknown) -> ())(anchor, value, plate)
		end
	end
	ctx.showHelp = deferredHelp

	local loaders: { [string]: () -> () } = {}
	local groups: { Group } = {
		group({ "worldSurface" }, function()
			require("@self/world_surface")(ctx, UI)
		end),
		group({
			"VStack",
			"HStack",
			"Screen",
			"ZStack",
			"Group",
			"ScrollView",
			"Grid",
			"AdaptiveStack",
			"ViewThatFits",
			"ErrorBoundary",
			"Divider",
			"Spacer",
			"fill",
		}, function()
			require("@self/layout")(ctx, UI)
		end),
		group({ "Region", "Composition" }, function()
			require("@self/composition")(ctx, UI)
		end),
		group({ "Button" }, function()
			require("@self/input_button")(ctx, UI, inputKit())
		end),
		group({ "Toggle" }, function()
			require("@self/input_toggle")(ctx, UI, inputKit())
		end),
		group({ "TextInput", "NumberInput" }, function()
			require("@self/text_field")(ctx, UI)
		end),
		group({ "Stepper" }, function()
			require("@self/input_stepper")(ctx, UI, inputKit())
		end),
		group({ "feedback", "adjustable" }, function()
			require("@self/input_actions")(ctx, UI, inputKit())
		end),
		group({ "Slider" }, function()
			require("@self/slider")(ctx, UI, inputKit())
		end),
		group({ "LevelPicker", "Rating" }, function()
			require("@self/input_level")(ctx, UI, inputKit())
		end),
		group({ "Chip" }, function()
			require("@self/input_chip")(ctx, UI, inputKit())
		end),
		group({ "ShortcutHint" }, function()
			require("@self/input_shortcut_hint")(ctx, UI, inputKit())
		end),
		group({ "ButtonGuide" }, function()
			require("@self/input_button_guide")(ctx, UI, inputKit())
		end),
		group({ "commandScope" }, function()
			require("@self/command_scope")(ctx, UI)
		end),
		group({ "Menu", "Picker", "SplitButton", "ComboBox" }, function()
			require("@self/nav_menu")(ctx, UI, surfaces())
		end),
		group({ "DisclosureGroup" }, function()
			require("@self/nav_disclosure")(ctx, UI, surfaces(), surfaceParts())
		end),
		group({ "CollapsibleView" }, function()
			require("@self/nav_collapsible")(ctx, UI, surfaces(), surfaceParts())
		end),
		group({ "Alert" }, function()
			require("@self/nav_alert")(ctx, UI, surfaces(), surfaceParts())
		end),
		group({ "Callout" }, function()
			require("@self/nav_callout")(ctx, UI, surfaces(), surfaceParts())
		end),
		group({ "Sheet" }, function()
			require("@self/nav_sheet")(ctx, UI, surfaces())
		end),
		group({ "Dialog" }, function()
			require("@self/nav_dialog")(ctx, UI, surfaces())
		end),
		group({ "Popover" }, function()
			loaders.Sheet()
			require("@self/nav_popover")(ctx, UI, surfaces())
		end),
		group({ "Notice", "NavBar" }, function()
			require("@self/nav_notice")(ctx, UI, surfaces())
		end),
		group({ "Toast" }, function()
			require("@self/nav_toast")(ctx, UI, surfaces())
		end),
		group({ "TabView" }, function()
			require("@self/nav_tab_view")(ctx, UI, surfaces(), pageLayers())
		end),
		group({ "NavigationStack" }, function()
			require("@self/nav_stack")(ctx, UI, surfaces(), pageLayers())
		end),
		group({ "PageView" }, function()
			require("@self/nav_page_view")(ctx, UI, surfaces(), pageLayers())
		end),
		group({ "RadialMenu" }, function()
			require("@self/nav_radial")(ctx, UI, surfaces())
		end),
		group({ "Outline", "VirtualList", "VirtualGrid" }, function()
			lists()
		end),
		group({ "RowActions" }, function()
			require("@self/collection_row_actions")(ctx, UI)
		end),
		group({ "Table", "CellEditor" }, function()
			require("@self/collection_table")(ctx, UI, lists())
		end),
		group({ "Text" }, function()
			require("@self/media_text")(ctx, UI, media())
		end),
		group({ "Label" }, function()
			require("@self/media_label")(ctx, UI)
		end),
		group({ "Image" }, function()
			require("@self/media_image")(ctx, UI, media())
		end),
		group({ "Badge", "StatusIndicator" }, function()
			require("@self/media_badge")(ctx, UI, media())
		end),
		group({ "Path" }, function()
			require("@self/media_path")(ctx, UI)
		end),
		group({ "ProgressView" }, function()
			require("@self/media_progress")(ctx, UI, media())
		end),
		group({ "Skeleton" }, function()
			require("@self/media_skeleton")(ctx, UI)
		end),
		group({ "AsyncImage" }, function()
			require("@self/media_async_image")(ctx, UI, media())
		end),
		group({ "Avatar", "AvatarGroup" }, function()
			require("@self/media_avatar")(ctx, UI)
		end),
		group({ "Stage" }, function()
			require("@self/media_stage")(ctx, UI, media())
		end),
		group({ "Timer" }, function()
			require("@self/timer")(ctx, UI)
		end),
		group({ "Stat" }, function()
			require("@self/stat")(ctx, UI)
		end),
		group({ "Typewriter" }, function()
			require("@self/typewriter")(ctx, UI)
		end),
		group({ "Pagination" }, function()
			require("@self/pagination")(ctx, UI)
		end),
		group({ "StepIndicator" }, function()
			require("@self/step_indicator")(ctx, UI)
		end),
		group({ "Vote" }, function()
			require("@self/vote")(ctx, UI)
		end),
		group({ "Card" }, function()
			require("@self/card")(ctx, UI)
		end),
		group({ "badged" }, function()
			require("@self/badge_seal")(ctx, UI)
		end),
		group({ "DateTimePicker" }, function()
			require("@self/date_time_picker")(ctx, UI, surfaces())
		end),
		group({ "ColorPicker" }, function()
			require("@self/color_picker")(ctx, UI, surfaces())
		end),
		group({ "focusRing", "environment", "responder", "focusSection", "worldAnchor" }, function()
			require("@self/environment")(ctx, UI)
		end),
		group({ "gameplayInput" }, function()
			require("@self/gameplay_input")(ctx, UI)
		end),
		group({ "gestureArbiter", "draggable", "dropTarget" }, function()
			require("@self/drag")(ctx, UI)
		end),
		group({ "SpatialGrid" }, function()
			require("@self/spatial_grid")(ctx, UI)
		end),
		group({ "scrollTo", "scrollToVisible" }, function()
			require("@self/scrolling")(ctx, UI)
		end),
		group({ "NavigationSplitView" }, function()
			require("@self/navigation_split_view")(ctx, UI, surfaces())
		end),
		group({ "countUp", "follow", "toward", "sequence" }, function()
			require("@self/effect_sequence")(ctx, UI)
		end),
		group({ "shake" }, function()
			require("@self/effect_shake")(ctx, UI)
		end),
		group({ "Flash" }, function()
			require("@self/effect_flash")(ctx, UI, surfaces())
		end),
		group({ "ZoomView" }, function()
			require("@self/zoom_view")(ctx, UI)
		end),
		group({ "Travel" }, function()
			require("@self/travel")(ctx, UI, surfaces())
		end),
		group({ "DiegeticScreen" }, function()
			require("@self/diegetic_screen")(ctx, UI)
		end),
		group({ "cameraRig" }, function()
			require("@self/camera_rig")(ctx, UI)
		end),
		group({ "WorldMarker" }, function()
			require("@self/world_marker")(ctx, UI)
		end),
	}

	local all: { () -> () } = {}
	for _, entry in groups do
		local pending: (() -> ())? = entry.install
		local function load()
			local install = pending
			if install == nil then
				return
			end
			pending = nil
			local ok, problem: unknown = pcall(install)
			if not ok then
				pending = install
				error(problem, 0)
			end
		end
		for _, name in entry.names do
			loaders[name] = load
		end
		table.insert(all, load)
	end
	local members = installed
	setmetatable(installed, {
		__index = function(_: unknown, name: unknown): unknown
			if type(name) ~= "string" then
				return nil
			end
			local load = loaders[name]
			if load == nil then
				return nil
			end
			load()
			return rawget(members, name)
		end,
	})
	loaders.scrollTo()
	local function iterate(): (typeof(next), { [string]: unknown })
		for _, load in all do
			load()
		end
		return next, members
	end
	controls = (freeze(setmetatable({}, { __index = installed, __iter = iterate })) :: unknown) :: Types.Controls
	return controls
end
