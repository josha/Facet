--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
type StringPickerSpec = typeof(require("@repo/tools/typecheck/aliases").StringPickerSpec)
type GridProps = typeof(require("@repo/tools/typecheck/aliases").GridProps)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type Device = typeof(require("@repo/examples/types").Device)
type Size = typeof(require("@repo/examples/types").Size)
type ViewingDistance = typeof(require("@repo/examples/types").ViewingDistance)
type MotionLevel = typeof(require("@repo/examples/types").MotionLevel)
type Value<T> = typeof(require("@repo/examples/types").Value<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local catalogue = require("./demo_picker")

local config = require("./screen_config")
export type Report = config.Report
local screen = {}
screen.configure = config.configure
screen.preview = config.preview
screen.themePackages = config.themePackages
screen.setTheme = config.setTheme
screen.resetAll = config.resetAll
screen.dispatch = config.dispatch
screen.list = config.list
screen.next = config.next
screen.boot = config.boot
local DEVICES = config.devices
local function motionChoice(value: string): MotionLevel?
	if value == "normal" or value == "limited" or value == "none" then
		return value
	end
	return nil
end

function screen.build(ctx: ExampleContext)
	local Host, UI, Compose = ctx.Host, ctx.UI, ctx.Compose
	if not ctx.reducedMotion then
		screen.configure(ctx)
	end
	local UDim, UDim2, Enum = ctx.types.UDim, ctx.types.UDim2, ctx.types.Enum
	local selected = assert(ctx.selection)
	local environment = UI.environment()
	assert(ctx.metricScale):set(environment.metricScale)
	local sceneVisible = Compose.cell(false)
	ctx.sceneVisible = sceneVisible
	local themeName: Value<string> = ctx.themeName or Compose.cell("Neutral")
	ctx.themeName = themeName
	local nothing: string? = nil
	local active: Value<string?> = Compose.cell(nothing)
	ctx.active = active
	local errorMessage: Value<string?> = Compose.cell(nothing)
	ctx.errorMessage = errorMessage
	local themeMode, theme, packages = assert(ctx.themeMode), assert(ctx.theme), assert(ctx.packages)
	local devicePreview, orientationPreview = assert(ctx.devicePreview), assert(ctx.orientationPreview)
	local inputPreview, motionMode = assert(ctx.inputPreview), assert(ctx.motionMode)
	local motionPreference, previewScale = assert(ctx.motionPreference), assert(ctx.previewScale)
	local device, categoryLayout = assert(ctx.device), assert(ctx.categoryLayout)
	local load = assert(ctx.load)
	local branches: { [string]: () -> Instance } = {}
	for _, demo in (ctx.demos or catalogue.list()) do
		branches[demo.id] = function()
			ctx.currentReport = nil
			ctx.currentSelect = nil
			local ok, result = pcall(function()
				local definition = load(demo.kind, demo.module)
				local pageContext = table.clone(ctx)
				pageContext.viewport = ctx.previewViewport
				pageContext.pageVisible = Compose.formula(function(use: Use)
					return use(selected) == demo.id
				end)
				local built = definition.build(pageContext)
				if type(built) == "function" then
					return built()
				end
				ctx.currentReport = built.report
				ctx.currentSelect = built.select
				if built.dispose then
					Compose.cleanup(built.dispose)
				end
				return built.screen()
			end)
			if ok then
				active:set(demo.id)
				errorMessage:set(nil)
				return result
			end
			active:set(nil)
			ctx.currentReport = nil
			ctx.currentSelect = nil
			errorMessage:set(tostring(result))
			warn("[Facet Gallery] " .. demo.id .. ": " .. tostring(result))
			return UI.Text "DemoFailure" {
				Size = UDim2.fromScale(1, 1),
				AutomaticSize = Enum.AutomaticSize.None,
				BackgroundTransparency = 1,
				text = demo.title .. " could not load\n" .. tostring(result),
				TextWrapped = true,
			}
		end
	end
	local tabs: { Tab } = {}
	for _, demo in (ctx.demos or catalogue.list()) do
		table.insert(tabs, { id = demo.id, label = demo.title, content = branches[demo.id] })
	end
	local themes: { { value: string, label: string } } = {}
	for name, package in packages do
		table.insert(themes, { value = name, label = package.identity and package.identity.displayName or name })
	end
	table.sort(themes, function(a: { value: string, label: string }, b: { value: string, label: string }): boolean
		return if a.value == "Neutral" then true elseif b.value == "Neutral" then false else a.label < b.label
	end)
	local measuredToolbar = Compose.cell(56)
	local toolbarHeight = function(use: Use)
		return use(measuredToolbar)
	end
	local COPY = require("./preview_labels")
	local function options(values: { string }): { StringPickerOption }
		local list: { StringPickerOption } = {}
		for _, value in values do
			table.insert(list, { value = value, label = COPY[value] })
		end
		return list
	end
	local function caption(name: string, text)
		return UI.Text(name)({
			text = text,
			textRole = "caption",
			role = "secondary",
		})
	end
	local function note(name: string, text)
		return UI.Text(name)({
			text = text,
			textRole = "caption",
			role = "secondary",
			TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		})
	end

	local function displayPickers(style: "automatic" | "menu"): Frame
		local preview: StringPickerSpec = {
			Name = "Preview",
			label = COPY.preview,
			style = style,
			selected = devicePreview,
			options = options({ "automatic", "desktop", "phone", "tablet", "tv" }),
		}
		local orientation: StringPickerSpec = {
			Name = "Orientation",
			label = COPY.orientation,
			style = style,
			selected = orientationPreview,
			options = options({ "portrait", "landscape" }),
			enabled = function(use: Use): boolean
				local chosen = DEVICES[use(devicePreview)]
				return chosen ~= nil and chosen.rotates == true
			end,
		}
		local input: StringPickerSpec = {
			Name = "Input",
			label = COPY.input,
			style = style,
			selected = inputPreview,
			options = options({ "automatic", "KeyboardAndMouse", "Touch", "Gamepad" }),
		}
		return UI.VStack "Pickers" {
			gap = "s",
			width = "fill",
			UI.Picker(preview),
			UI.Picker(orientation),
			UI.Picker(input),
		}
	end
	local function settingsContent()
		local packagesGrid: GridProps = { Name = "Packages", columns = 2, gap = "xs" }
		for index, entry in themes do
			packagesGrid[#packagesGrid + 1] = UI.Button("P_" .. entry.value)({
				LayoutOrder = index,
				label = entry.label,
				selected = function(use: Use)
					return use(themeName) == entry.value
				end,
				onActivate = function()
					if themeName:peek() ~= entry.value then
						screen.setTheme(ctx, entry.value)
					end
				end,
			})
		end
		local motionOptions: { StringPickerOption } = {
			{ value = "device", label = "Device" },
			{ value = "normal", label = "Normal" },
			{ value = "limited", label = "Limited" },
			{ value = "none", label = "None" },
		}
		local motionSpec: StringPickerSpec = {
			Name = "MotionMode",
			label = "Motion",
			style = "segmented",
			selected = motionMode,
			options = motionOptions,
			onChange = function(value: string)
				motionPreference:set(motionChoice(value))
			end,
		}
		local build = ctx.buildStamp
		return UI.VStack "Settings" {
			gap = "m",
			width = "fill",
			UI.VStack "Display" {
				gap = "s",
				width = "fill",
				Compose.show(UI.environment().isTenFoot, function()
					return displayPickers("automatic")
				end, function()
					return displayPickers("menu")
				end),
				UI.Button "ResetAll" {
					label = COPY.resetAll,
					onActivate = function()
						screen.resetAll(ctx)
					end,
				},
				note("Note", COPY.previewNote),
			},
			UI.VStack "Motion" {
				gap = "xs",
				width = "fill",
				UI.Picker(motionSpec),
				note("MotionNote", COPY.motionNote),
			},
			if type(build) == "string" and build ~= "" then caption("Build", `build {build}`) else nil,
			UI.VStack "Choose" {
				gap = "xs",
				width = "fill",
				caption("Title", "Theme"),
				UI.Grid(packagesGrid),
				UI.HStack "Mode" {
					gap = "xs",
					Compose.keyed({
						from = function(use: Use): { string }
							local names: { string } = {}
							local palettes = use(theme).style.themes
							local available: { typeof(palettes[1]) } = if #palettes > 1 then palettes else {}
							for _, palette in available do
								table.insert(names, palette.name)
							end
							return names
						end,
						key = function(name: string)
							return name
						end,
						render = function(_, position, name: string): GuiObject
							return UI.Button(name)({
								label = name,
								LayoutOrder = position,
								selected = function(use: Use)
									return use(themeMode) == name
								end,
								onActivate = function()
									themeMode:set(name)
								end,
							})
						end,
					}),
				},
			},
		}
	end
	local panelOpen = Compose.cell(false)
	local section = Compose.cell("demos")
	ctx.panelOpen, ctx.panelSection = panelOpen, section
	local titles: { [string]: string } = {}
	for _, demo in (ctx.demos or catalogue.list()) do
		titles[demo.id] = demo.title
	end
	local environmentFacts = UI.environment()
	local gamepad = function(use: Use)
		return use(environmentFacts.effectiveInput) == "Gamepad"
	end
	local function closePanel()
		panelOpen:set(false)
	end
	local function request(want: string?)
		local open = panelOpen:peek()
		if want == nil then
			if open then
				closePanel()
			else
				panelOpen:set(true)
			end
		elseif open and section:peek() == want then
			closePanel()
		else
			section:set(want)
			panelOpen:set(true)
		end
	end
	ctx.requestPanel = request
	if ctx.inputTarget then
		local function action(name: string, key: Enum.KeyCode, want: string?)
			return Host.InputAction(name)({
				Type = Enum.InputActionType.Bool,
				Pressed = function()
					request(want)
				end,
				Host.InputBinding { KeyCode = key },
			})
		end
		Host.InputContext "ShowcaseChromeToggle" {
			Parent = ctx.inputTarget,
			Priority = ctx.Facet.inputPriority.aboveFacet,
			Sink = true,
			action("Activate", Enum.KeyCode.Backquote, nil),
		}
		Host.InputContext "ShowcaseChromeGamepad" {
			Parent = ctx.inputTarget,
			Priority = ctx.Facet.inputPriority.belowControls,
			Sink = true,
			action("Activate", Enum.KeyCode.ButtonL1, nil),
		}
	end

	local function demoList()
		local demoList: StackProps = { Name = "DemoList", gap = "xs", align = "start", width = "fill" }
		local demos = ctx.demos or catalogue.list()
		for index, tab in tabs do
			demoList[#demoList + 1] = UI.Button("Demo-" .. tab.id)({
				LayoutOrder = index,
				row = { title = tab.label, description = demos[index].blurb },
				textSize = "strong",
				appearance = function(use: Use)
					return if use(selected) == tab.id then "standard" else "utility"
				end,
				trailingIcon = function(use: Use)
					return if use(selected) == tab.id then "checkmark" else "chevron.trailing"
				end,
				selected = function(use: Use)
					return use(selected) == tab.id
				end,
				onActivate = function()
					selected:set(tab.id)
					closePanel()
				end,
			})
		end
		return UI.VStack(demoList)
	end
	local sectionOptions: { StringPickerOption } = {
		{ value = "demos", label = "Demos" },
		{ value = "settings", label = "Settings" },
	}
	local sectionSpec: StringPickerSpec = {
		Name = "Section",
		style = "segmented",
		selected = section,
		options = sectionOptions,
	}
	local function panel()
		return UI.VStack "ShowcasePanel" {
			gap = "s",
			width = "fill",
			UI.Picker(sectionSpec),
			Compose.show(function(use: Use)
				return use(section) == "demos"
			end, demoList, settingsContent),
		}
	end
	local function hint(name: string, text)
		return UI.Text(name)({
			text = text,
			textRole = "caption",
			role = "secondary",
			Visible = gamepad,
		})
	end
	local row = Host.Frame "Row" {
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 1,
		Host.UIListLayout {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
			VerticalAlignment = Enum.VerticalAlignment.Top,
		},
		hint("MenuHint", "LB"),
		UI.CollapsibleView "Showcase" {
			label = function(use: Use)
				return titles[use(selected)] or "Demos"
			end,
			expanded = panelOpen,
			content = panel,
		},
		Compose.show(function(use: Use)
			local layout = use(categoryLayout)
			return layout ~= nil and use(layout.available)
		end, function()
			return UI.Button "ToggleSidebar" {
				label = function(use: Use)
					local layout = use(categoryLayout)
					return if layout and use(layout.placement) == "sidebar" then "Use top tabs" else "Use sidebar"
				end,
				onActivate = function()
					local layout = categoryLayout:peek()
					if layout then
						layout.toggle()
					end
				end,
			}
		end),
	}
	local toolbar = Host.Frame "Toolbar" {
		ZIndex = 3,
		Size = function(use: Use)
			return UDim2.new(1, 0, 0, toolbarHeight(use))
		end,
		BackgroundTransparency = 1,
		Host.UIPadding {
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 12),
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 4),
		},
		Host.Frame "Column" {
			AutomaticSize = Enum.AutomaticSize.XY,
			BackgroundTransparency = 1,
			Host.UIListLayout { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder },
			row,
		},
	}
	local rowSize = row:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		local scale = previewScale:peek()
		measuredToolbar:set(math.max(56, math.ceil(row.AbsoluteSize.Y / (if scale > 0 then scale else 1)) + 12))
	end)
	Compose.cleanup(function()
		rowSize:Disconnect()
	end)
	local root = Host.Frame "Gallery" {
		Size = function(use: Use)
			local chosen = use(device)
			if chosen and chosen.width and chosen.height then
				return UDim2.fromOffset(chosen.width, chosen.height)
			end
			local inverse = 1 / use(previewScale)
			return UDim2.fromScale(inverse, inverse)
		end,
		Host.UIScale "ViewingDistance" { Scale = previewScale },
		Host.UIPadding "Overscan" {
			PaddingTop = function(use: Use)
				return UDim.new(0, use(environment.overscanInsets).top)
			end,
			PaddingBottom = function(use: Use)
				return UDim.new(0, use(environment.overscanInsets).bottom)
			end,
			PaddingLeft = function(use: Use)
				return UDim.new(0, use(environment.overscanInsets).left)
			end,
			PaddingRight = function(use: Use)
				return UDim.new(0, use(environment.overscanInsets).right)
			end,
		},
		BackgroundTransparency = function(use: Use)
			return if use(sceneVisible) then 1 else 0
		end,

		toolbar,
		UI.TabView "Demos" {
			selection = selected,
			tabs = tabs,
			retention = "top",
			transition = false,
			placement = "none",
			Position = function(use: Use)
				return UDim2.fromOffset(0, toolbarHeight(use))
			end,
			Size = function(use: Use)
				return UDim2.new(1, 0, 1, -toolbarHeight(use))
			end,
		},
	}
	root:AddTag("facet-surface")
	Compose.watch(function(use: Use)
		local chosen = use(device)
		if chosen and chosen.width then
			root:AddTag("facet-floating")
		else
			root:RemoveTag("facet-floating")
		end
	end)
	return screen.preview(ctx, root, root)
end
return screen
