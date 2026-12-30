--!strict
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type StringSinglePickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringSinglePickerSpec)
type SliderCellProps = typeof(require("@repo/tools/typecheck/aliases").SliderCellProps)
type ToggleCellProps = typeof(require("@repo/tools/typecheck/aliases").ToggleCellProps)
type NumberStepperCellProps = typeof(require("@repo/tools/typecheck/aliases").NumberStepperCellProps)
type PerfRowTableSpec = typeof(require("@repo/tools/typecheck/aliases").PerfRowTableSpec)
type PerfRowCollectionSpec = typeof(require("@repo/tools/typecheck/aliases").PerfRowCollectionSpec)

type DatasetModule = typeof(require("./dataset"))

type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type ThemePackage = typeof(require("@repo/tools/typecheck/aliases").ThemePackage)
type Context = typeof(require("@repo/examples/performance/lab/workload_types").Context)
type CollectionStatus = typeof(require("@repo/tools/typecheck/aliases").CollectionStatus)
type OrderedControls = typeof(require("@repo/tools/typecheck/aliases").OrderedControls)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
type TextValue = typeof(require("@repo/tools/typecheck/aliases").TextPropsText)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ObservedCell = typeof(require("@repo/tools/typecheck/aliases").UnknownCell)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ImageRequest = { resolve: (string?) -> (), content: string, cancelled: boolean, completed: boolean? }

type Row = typeof(require("@repo/examples/performance/lab/workload_types").Row)
local function pendingBuild(): GuiObject
	error("Workload build is not installed")
end
local function pendingStep(): { [string]: number }?
	error("Workload step is not installed")
end

return function(ctx: Context, name: string, dataset: DatasetModule)
	local poke = if ctx.engine
		then ((ctx.engine :: unknown) :: { environment: { poke: (unknown, string, unknown) -> () } }).environment.poke
		else nil

	local Compose: ComposeModule, runtime, Host, UI, types = ctx.Facet.Compose, ctx.runtime, ctx.Host, ctx.UI, ctx.types
	local D2, V2, E, C3 = types.UDim2, types.Vector2, types.Enum, types.Color3
	local VirtualList: (PerfRowCollectionSpec, string?) -> ScrollingFrame = UI.VirtualList
	local Table: (PerfRowTableSpec, string?) -> Frame = UI.Table
	local Picker: (StringSinglePickerSpec, string?) -> GuiObject = UI.Picker
	local Slider: (SliderCellProps, string?) -> Frame = UI.Slider
	local Stepper: (NumberStepperCellProps, string?) -> Frame = UI.Stepper
	local Toggle: (ToggleCellProps, string?) -> TextButton = UI.Toggle
	local initialDragMoves: number? = nil
	local initialDrops: number? = nil
	local initialDropTarget: string? = nil
	local initialScroll: number? = nil
	local initialRequests: { ImageRequest }? = nil
	local nodes: { TextButton } = {}
	local initialSpeed: Value<number>? = nil
	local initialAnchor: Frame? = nil
	local initialCollectionSelection: Value<{ [string]: boolean }>? = nil
	local initialInflight: { [number]: string? }? = nil
	local initialValue: Value<number>? = nil
	local initialCurrent: number? = nil
	local initialExpanded: Value<boolean>? = nil
	local initialTextSize: Value<number>? = nil
	local initialLocale: Value<string>? = nil
	local initialDragActive: boolean? = nil
	local initialLastDrag: Vector2? = nil
	local initialPlacement: Value<"topBar" | "sidebar">? = nil
	local initialContentBuilds: number? = nil
	local initialTabs: { Tab }? = nil
	local initialCustomization: Value<{ order: { string }?, hidden: { string }? }>? = nil
	local initialPackages: { ThemePackage }? = nil
	local initialPalette: Value<ThemePackage>? = nil
	local initialThemeName: Value<string>? = nil
	local initialThemeControls: { GuiObject }? = nil
	local initialThemeSheet: StyleSheet? = nil
	local initialProgress: Value<number>? = nil
	local initialBoosts: Value<number>? = nil
	local initialActivate: (() -> ())? = nil
	local initialBoostText: TextLabel? = nil
	local initialMarkers: Value<{ { id: string, x: number } }>? = nil
	local initialNextSelectionKey: string? = nil
	local initialFocusMoves: number? = nil
	local initialTagCount: number? = nil
	local noSelection: (Value<string> | Value<{ [string]: boolean }>)? = nil
	local observed: { ObservedCell } = {}
	local noClose: (() -> ())? = nil
	local noFocus: GuiObject? = nil
	local noSurface: { panel: string, items: { [string]: boolean } }? = nil
	local controls: {
		[number]: UIDragDetector,
		offsetOf: index<OrderedControls, "offsetOf">,
		indexOfKey: index<OrderedControls, "indexOfKey">,
		placementOf: index<OrderedControls, "placementOf">,
	} =
		{}
	local state = {
		build = pendingBuild,
		step = pendingStep,
		speed = initialSpeed,
		anchor = initialAnchor,
		collectionSelection = initialCollectionSelection,
		inflight = initialInflight,
		value = initialValue,
		current = initialCurrent,
		expanded = initialExpanded,
		textSize = initialTextSize,
		locale = initialLocale,
		dragActive = initialDragActive,
		lastDrag = initialLastDrag,
		placement = initialPlacement,
		contentBuilds = initialContentBuilds,
		tabs = initialTabs,
		customization = initialCustomization,
		packages = initialPackages,
		palette = initialPalette,
		themeName = initialThemeName,
		themeControls = initialThemeControls,
		themeSheet = initialThemeSheet,
		progress = initialProgress,
		boosts = initialBoosts,
		activate = initialActivate,
		boostText = initialBoostText,
		markers = initialMarkers,
		nextSelectionKey = initialNextSelectionKey,
		focusMoves = initialFocusMoves,
		tagCount = initialTagCount,
		requests = initialRequests,
		dragMoves = initialDragMoves,
		drops = initialDrops,
		dropTarget = initialDropTarget,
		scroll = initialScroll,
		n = 0,
		name = name,
		selected = noSelection,
		observed = observed,
		nodes = nodes,
		close = noClose,
		focused = noFocus,
		surface = noSurface,
		controls = controls,
		status = Compose.cell<<CollectionStatus>>({
			mode = "windowed",
			direction = "vertical",
			total = 0,
			retained = 0,
			first = 0,
			last = 0,
			firstRow = 0,
			lastRow = 0,
			rowCount = 0,
			extent = 0,
			following = false,
			measured = 0,
		}),
	}
	Compose.cleanup(function()
		if state.close then
			state.close()
			state.close = nil
		end
	end)
	ctx.rowModels = ctx.rowModels or { values = {}, toggles = {} }
	state.rowModels = ctx.rowModels
	local noRow: Row? = nil
	local opened, detailShown = Compose.cell(noRow), Compose.cell(false)
	ctx.onRowActivate = function(item: Row)
		opened:set(item)
		detailShown:set(true)
	end
	function state.disclosure()
		return UI.Alert "RowDetail" {
			isPresented = detailShown,
			title = Compose.formula(function(use: Use)
				local item = use(opened)
				return if item then item.name else "Item"
			end),
			message = Compose.formula(function(use: Use)
				local item = use(opened)
				return if item then item.detail or "" else ""
			end),
			actions = {
				{ id = "close", label = "Close" },
			},
		}
	end
	local function readText(value: TextValue, index: (number | string)?)
		return Host.TextLabel {
			Name = `Readout{index or 1}`,
			TextSize = if name == "hud-binding-storm" then 18 else 14,
			Text = value,
			Size = D2.new(1, 0, 0, 24),
			BackgroundTransparency = 1,
		}
	end
	local function stack(children: { Instance }): Frame
		local props: FrameProps = {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
		}
		for index, node in children do
			if node:IsA("GuiObject") then
				runtime.decorate(node, { LayoutOrder = index })
			end
			props[#props + 1] = node
		end
		return Host.Frame(props)
	end
	local function bindCell<T>(value: T): Value<T>
		local cell = Compose.cell(value)
		table.insert(state.observed, (cell :: unknown) :: ObservedCell)
		return cell
	end
	local function viewport<T>(node: T & Instance): T & Instance
		if poke then
			poke(node, "AbsoluteSize", V2.new(ctx.viewport.w, ctx.viewport.h))
			if node.ClassName == "ScrollingFrame" then
				poke(node, "AbsoluteWindowSize", V2.new(ctx.viewport.w, math.max(120, ctx.viewport.h - 80)))
			end
		end
		return node
	end
	local function row(current)
		return ctx.rowBuilder(ctx, current, { full = string.sub(name, 1, 4) == "lab-" })
	end

	local function list(count)
		local full = string.sub(name, 1, 4) == "lab-"
		local data = dataset.build({ count = ctx.rowCount or count, seed = 1 })
		if not full then
			for index, item in data do
				item.id = `racer{index}`
				item.name = `Racer {index}`
				item.detail = `Lap {index % 5 + 1} · P{index % 24 + 1}`
				item.imageKey = "rbxassetid://0"
				item.enabled = false
			end
		end
		state.rows = Compose.cell(data :: { Row })
		state.list = VirtualList {
			from = state.rows,
			key = function(item: Row): string
				return item.id
			end,
			render = row,
			itemSize = if full then ctx.rowSize or 56 else 56,
			measure = full,
			gap = if full then 4 else 0,
			overscan = 2,
			status = state.status,
			controls = state.controls,
			Size = D2.fromScale(1, 1),
			if full then state.disclosure() else nil,
		}
		viewport(state.list)
		return state.list
	end
	local function images()
		local children: { Instance } = { Host.UIGridLayout { CellSize = D2.fromOffset(64, 64) } }
		state.images = {}
		local requests: { ImageRequest } = {}
		state.requests = requests
		state.async = state.async or { completed = 0, stale = 0, dropped = 0 }
		for index = 1, 12 do
			local source = Compose.cell(
				if name == "async-image-grid" then `rbxthumb://gen={state.n}&id={index}` else "rbxassetid://0"
			)
			state.images[index] = source
			table.insert(
				children,
				UI.AsyncImage {
					source = source,
					loader = if ctx.engine
						then function(content, resolve)
							local request: { resolve: (string?) -> (), content: string, cancelled: boolean, completed: boolean? } =
								{ resolve = resolve, content = content, cancelled = false }
							table.insert(requests, request)
							return function()
								request.cancelled = true
								if not request.completed then
									state.async.dropped += 1
								end
								local at = table.find(requests, request)
								if at then
									table.remove(requests, at)
								end
							end
						end
						else nil,
					Size = D2.fromOffset(64, 64),
				}
			)
		end
		local props: FrameProps = {}
		for index, child in children do
			props[index] = child
		end
		return Host.Frame(props)
	end
	local surfaces = {
		alert = { panel = "AlertPanel", items = { Delete = true, Keep = true, Cancel = true } },
		picker = {
			panel = "MenuPanel",
			items = { ["1"] = true, ["2"] = true, ["3"] = true, ["4"] = true, ["5"] = true, ["6"] = true },
		},
		radial = {
			panel = "RadialPanel",
			items = {
				["Sector-1"] = true,
				["Sector-2"] = true,
				["Sector-3"] = true,
				["Sector-4"] = true,
				["Sector-5"] = true,
				["Sector-6"] = true,
			},
		},
	}
	local function presentedSurface(): Instance?
		local surface = state.surface
		if not (ctx.frame and ctx.target and surface) then
			return nil
		end
		return ctx.target:FindFirstChild(surface.panel, true)
	end
	local function transient(kind: string): GuiObject
		local selected = Compose.cell("1")
		state.presented, state.selected = Compose.cell(false), selected
		state.surface = surfaces[kind]
		state.presentation = kind
		state.opens, state.closes, state.settled, state.surfaceItems, state.settleFrames = 0, 0, 0, 0, 0
		state.afterRun = function()
			local frames = 0
			while presentedSurface() and frames < 60 do
				assert(ctx.frame)()
				frames += 1
			end
			state.settleFrames = math.max(state.settleFrames, frames)
			if ctx.frame and ctx.target and presentedSurface() == nil then
				state.settled += 1
			end
		end
		local options: { { id: string, value: string, label: string, onActivate: () -> (), onSelect: () -> () } } = {}
		for index = 1, 6 do
			options[index] = {
				id = tostring(index),
				value = tostring(index),
				label = `Action {index}`,
				onActivate = function()
					state.presented:set(false)
				end,
				onSelect = function()
					state.presented:set(false)
				end,
			}
		end
		if kind == "alert" then
			local actions: { AlertAction } = {
				{ id = "Delete", label = "Delete", role = "destructive" },
				{ id = "Keep", label = "Keep a copy" },
				{ id = "Cancel", label = "Cancel", role = "cancel" },
			}
			return UI.Alert {
				title = "Delete this save?",
				message = "The save slot is cleared and the run restarts from the last checkpoint.",
				isPresented = state.presented,
				actions = actions,
			}
		elseif kind == "radial" then
			local radial: typeof(require("@repo/tools/typecheck/aliases").RadialSpec) = {
				items = (options :: unknown) :: { typeof(require("@repo/tools/typecheck/aliases").RadialItem) },
				isPresented = state.presented,
				preset = "donut",
			}
			return UI.RadialMenu(radial)
		end
		local choices: { StringPickerOption } = {}
		for index, option in options do
			choices[index] = { id = option.id, value = option.value, label = option.label }
		end
		return Picker {
			options = choices,
			selected = selected,
			isPresented = state.presented,
			onChange = function(value)
				selected:set(value)
			end,
			style = "menu",
		}
	end
	local function lifecycle()
		local volume, quality, selected = Compose.cell(50), Compose.cell(2), Compose.cell("medium")
		local children: { Instance } = {
			UI.Text { text = "Settings" },
			Slider {
				label = "Volume",
				value = volume,
				min = 0,
				max = 100,
				onChange = function(next)
					volume:set(next)
				end,
			},
			Stepper {
				label = "Quality",
				value = quality,
				min = 0,
				max = 4,
				onChange = function(next)
					quality:set(next)
				end,
			},
			Picker {
				label = "Detail",
				selected = selected,
				options = {
					{ value = "low", label = "Low" },
					{ value = "medium", label = "Medium" },
					{ value = "high", label = "High" },
				},
				onChange = function(next)
					selected:set(next)
				end,
			},
			UI.ProgressView { value = 0.4 },
		}
		local toggles: { Instance } = {}
		for index = 1, 12 do
			local checked = Compose.cell(index % 2 == 0)
			table.insert(
				toggles,
				Toggle {
					label = `Flag {index}`,
					value = checked,
					onChange = function(next)
						checked:set(next)
					end,
				}
			)
		end
		local flags = stack(toggles)
		runtime.decorate(flags, { Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y })
		table.insert(children, flags)
		return stack(children)
	end

	return {
		Compose = Compose,
		D2 = D2,
		V2 = V2,
		E = E,
		C3 = C3,
		Table = Table,
		Picker = Picker,
		Toggle = Toggle,
		nodes = nodes,
		state = state,
		readText = readText,
		stack = stack,
		bindCell = bindCell,
		viewport = viewport,
		list = list,
		images = images,
		presentedSurface = presentedSurface,
		transient = transient,
		lifecycle = lifecycle,
	}
end
