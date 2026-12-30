--!strict
local ThemeTypes = require("./theme_types")
local ControlTypes = require("./control_types")
local segmentMetrics = require("./segment_metrics")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local NavigationProps = require("./navigation_props")
local PickerParts = require("./nav_picker_parts")
local OptionRow = require("./nav_picker_option_row")
local Slide = require("./nav_picker_slide")
local createStrip = require("./nav_picker_strip")
local themeSupport = require("./theme_support")

local function asMap(value: unknown): { [string]: unknown }
	return value :: { [string]: unknown }
end

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces, shared: PickerParts.Parts)
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local readSize = read<<UDim2?>>
	local readAutomatic = read<<Enum.AutomaticSize?>>
	local readText = read<<string?>>
	local E, D2, V2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim
	local slideSelection = Slide.create(ctx)
	local strips = createStrip(ctx, UI)
	local renderOption = OptionRow.create(ctx, UI, surfaces, shared)
	local pickerKeys, derive = shared.keys, shared.derive
	local layoutWidth = shared.layoutWidth
	local function radioMark(button: TextButton, trailing: boolean, selected: (ComposeTypes.Use) -> boolean)
		runtime.mountFragment(function()
			return {
				ctx.styled(
					Host.Frame "Indicator" {
						Size = D2.fromOffset(18, 18),
						LayoutOrder = if trailing then 1000 else 0,
						BackgroundTransparency = 1,
						ctx.corner(9),
						ctx.styled(
							Host.Frame "Dot" {
								AnchorPoint = V2.new(0.5, 0.5),
								Position = D2.fromScale(0.5, 0.5),
								Size = D2.fromOffset(8, 8),
								Visible = selected,
								ctx.corner(4),
							},
							"fill"
						),
					},
					"radio-mark"
				),
			}
		end, (assert(button:FindFirstChild("Content"), "Picker radio rows use a content row")))
	end
	local function optionsStyle<V>(
		spec: NavigationProps.PickerSpec<V>,
		choice: PickerParts.Choice<V>,
		style: string
	): GuiObject
		local isSelected, options = choice.isSelected, choice.options
		local vertical = style ~= "segmented" or read(spec.axis) == "y"
		local function across(use: ComposeTypes.Use?): boolean
			return style == "segmented" and read(spec.axis, use) ~= "y"
		end
		local room = Compose.cell(math.huge)
		local spilling = Compose.cell(false)
		local labelled = spec.label ~= nil and not vertical
		local strip = style == "segmented" and spec.label == nil and (spec.Size ~= nil or spec.AutomaticSize ~= nil)
		local declaredSize, declaredAutomatic = spec.Size, spec.AutomaticSize
		local function tall(use: ComposeTypes.Use?): boolean
			local sizing = readAutomatic(declaredAutomatic, use)
			return across(use) and (sizing == E.AutomaticSize.Y or sizing == E.AutomaticSize.XY)
		end
		local function stripAutomatic(use: ComposeTypes.Use?): Enum.AutomaticSize
			local sizing: Enum.AutomaticSize = readAutomatic(declaredAutomatic, use) or E.AutomaticSize.None
			if tall(use) then
				return if sizing == E.AutomaticSize.XY then E.AutomaticSize.X else E.AutomaticSize.None
			end
			if not across(use) then
				local wide = sizing == E.AutomaticSize.X or sizing == E.AutomaticSize.XY
				return if wide then E.AutomaticSize.XY else E.AutomaticSize.Y
			end
			return sizing
		end
		local function hugsLabels(use: ComposeTypes.Use?): boolean
			return labelled or read(spec.sizing, use) == "hug"
		end
		local function segmentedAutomatic(use: ComposeTypes.Use?): Enum.AutomaticSize
			return if not across(use)
				then E.AutomaticSize.Y
				elseif hugsLabels(use) then E.AutomaticSize.X
				else E.AutomaticSize.None
		end
		local function hugs(use: ComposeTypes.Use?): boolean
			if not across(use) then
				return false
			end
			local sizing = if strip then stripAutomatic(use) else segmentedAutomatic(use)
			return sizing == E.AutomaticSize.X or sizing == E.AutomaticSize.XY
		end
		local segmentBoxes: Slide.SegmentBoxes = {}
		local multipleOrder = if spec.multiple == true then Compose.cell(0) else nil
		local chosenOrder = multipleOrder
			or Compose.formula(function(use: ComposeTypes.Use): number
				for index, option in use(options) do
					if isSelected(option.value, use) then
						return index
					end
				end
				return 0
			end)
		local captionHeights: { [Instance]: number } = {}
		local tallestCaption = Compose.cell(0)
		local function measureCaption(node: Instance, height: number?): ()
			captionHeights[node] = height
			local tallest = 0
			for _, held in captionHeights do
				tallest = math.max(tallest, held)
			end
			if tallest ~= tallestCaption:peek() then
				tallestCaption:set(tallest)
			end
		end
		local segmentInput = ctx.effectiveInput()
		local function authoredHeight(use: ComposeTypes.Use?): number?
			local size = readSize(spec.Size, use)
			local automatic = readAutomatic(spec.AutomaticSize, use)
			if
				size
				and size.Y.Scale == 0
				and size.Y.Offset > 0
				and automatic ~= E.AutomaticSize.Y
				and automatic ~= E.AutomaticSize.XY
			then
				return size.Y.Offset
			end
			return nil
		end
		local function stripHeight(use: ComposeTypes.Use?): number
			local rung = ctx.controlSize(spec.controlSize, "height", use)
			if (spec.controlSize == nil and authoredHeight(use) == nil) or segmentInput(use) == "Touch" then
				rung = math.max(rung, 44 + 2 * segmentMetrics.inset)
			end
			local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
			local recipe = if package and package.chrome then package.chrome.control else nil
			local inset = if recipe then recipe.contentInsets else nil
			local caption = if use then use(tallestCaption) else tallestCaption:peek()
			if caption <= 0 or recipe == nil or recipe.kind == "native" or recipe.kind == "none" then
				return rung
			end
			local chrome = math.max(0, if inset then inset.top or 0 else 0)
				+ math.max(0, if inset then inset.bottom or 0 else 0)
			return math.max(rung, math.ceil(caption) + chrome + 2 * segmentMetrics.inset)
		end
		local fixedOptions = not (Compose.isValue(spec.options) or type(spec.options) == "function")
		local function entryName(use: ComposeTypes.Use?): string?
			local chosen: unknown = ctx.readSource(spec.selected, use)
			for _, option in if use then use(options) else options:peek() do
				local value: unknown = option.value
				local isChosen = if spec.multiple
					then (chosen :: { [unknown]: boolean })[value] == true
					else value == chosen
				if isChosen then
					return tostring(option.id or option.value)
				end
			end
			return nil
		end
		local menu: OptionRow.Menu<V> = {
			spec = spec,
			style = style,
			vertical = vertical,
			choice = choice,
			shared = shared,
			fixedOptions = fixedOptions,
			room = room,
			spilling = spilling,
			multipleOrder = multipleOrder,
			segmentBoxes = segmentBoxes,
			across = across,
			hugs = hugs,
			stripHeight = stripHeight,
			authoredHeight = authoredHeight,
			measureCaption = measureCaption,
			radioMark = radioMark,
		}
		local children: { ComposeTypes.Child } = {
			Host.UIListLayout {
				FillDirection = derive(function(use: ComposeTypes.Use?)
					return if style ~= "segmented" or read(spec.axis, use) == "y"
						then E.FillDirection.Vertical
						else E.FillDirection.Horizontal
				end, spec.axis),
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = D.new(0, 4),
				HorizontalFlex = derive(function(use: ComposeTypes.Use?)
					return if style == "segmented"
							and read(spec.axis, use) ~= "y"
							and read(spec.sizing, use) ~= "hug"
							and not hugs(use)
						then E.UIFlexAlignment.Fill
						else E.UIFlexAlignment.None
				end, spec.axis, spec.sizing, spec.AutomaticSize),
				VerticalFlex = derive(function(use: ComposeTypes.Use?)
					return if style == "segmented"
							and read(spec.axis, use) == "y"
							and read(spec.sizing, use) ~= "hug"
						then E.UIFlexAlignment.Fill
						else E.UIFlexAlignment.None
				end, spec.axis, spec.sizing),
			},
		}
		if spec.query then
			table.insert(children, UI.TextInput "Search" { value = spec.query, placeholder = "Search" })
		end
		table.insert(
			children,
			Compose.keyed({
				from = options,
				key = function(option: Nav.PickerOption<V>)
					return option.id or option.value
				end,
				render = function(
					source: ComposeTypes.ReadOnlyValue<Nav.PickerOption<V>>,
					index: ComposeTypes.ReadOnlyValue<number>
				): Instance
					return renderOption(menu, source, index)
				end,
			})
		)
		local source = spec
		if strip then
			source = table.clone(spec)
			source.Size, source.AutomaticSize = nil, nil
		end
		local defaults: Types.FrameNativeProps = {
			Name = "Picker",
			BackgroundTransparency = if style == "segmented" then nil else 1,
			Size = if strip
				then function(use: ComposeTypes.Use): UDim2
					local rung = ctx.controlSize(spec.controlSize, "height", use)
					local size: UDim2 = readSize(declaredSize, use) or D2.new(1, 0, 0, rung)
					if tall(use) then
						return D2.new(size.X.Scale, size.X.Offset, 0, rung)
					end
					return size
				end
				elseif style == "segmented" then function(use: ComposeTypes.Use): UDim2
					if not across(use) then
						return D2.new(1, 0, 0, 0)
					end
					return D2.new(if hugsLabels(use) then 0 else 1, 0, 0, stripHeight(use))
				end
				else D2.new(1, 0, 0, 0),
			AutomaticSize = if strip
				then stripAutomatic
				elseif style == "segmented" then derive(segmentedAutomatic, spec.axis, spec.sizing)
				else E.AutomaticSize.Y,
		}
		local p = if spec.label == nil then ctx.props(source, pickerKeys, defaults) else defaults
		for _, child in children do
			table.insert((p :: unknown) :: { unknown }, child)
		end
		local scrolls = style == "segmented" and not vertical
		if scrolls then
			local scrollable: Types.ScrollingFrameNativeProps = {
				ScrollingDirection = E.ScrollingDirection.X,
				HorizontalScrollBarInset = E.ScrollBarInset.None,
				Selectable = false,
				AutomaticCanvasSize = E.AutomaticSize.None,
			}
			local fields = asMap(p)
			for key, value in asMap(scrollable) do
				if fields[key] == nil then
					fields[key] = value
				end
			end
		end
		local ready = Compose.cell(false)
		local fieldLabel: TextLabel? = nil
		local picker: GuiObject
		if style == "segmented" and labelled then
			local fading = (p :: unknown) :: Types.CanvasGroupProps
			fading.GroupTransparency = function(use: ComposeTypes.Use): number
				return if use(ready) then 0 else 1
			end
			picker = ctx.fade(fading, nil, nil, true)
			local complete = false
			local settled = ctx.runtime.settled {
				sample = function(): string
					local parts = { tostring(picker.AbsoluteSize) }
					local filled = picker.AbsoluteSize.X > 0 and picker.AbsoluteSize.Y > 0
					local caption = fieldLabel
					if caption then
						table.insert(parts, `{caption.AbsolutePosition}:{caption.AbsoluteSize}:{caption.TextBounds}`)
						filled = filled
							and caption.AbsoluteSize.X > 0
							and caption.AbsoluteSize.Y > 0
							and caption.TextBounds.X <= caption.AbsoluteSize.X
							and caption.TextBounds.Y <= caption.AbsoluteSize.Y
					end
					for button in segmentBoxes do
						table.insert(
							parts,
							`{button.AbsolutePosition}:{button.AbsoluteSize}:{(button :: TextButton).TextBounds}`
						)
						filled = filled and button.AbsoluteSize.X > 0 and button.AbsoluteSize.Y > 0
					end
					complete = filled
					return table.concat(parts, ";")
				end,
				equals = function(a: string, b: string): boolean
					return complete and a == b
				end,
				timeout = ctx.metric("motion.restLimit"),
			}
			Compose.watch(function(use: ComposeTypes.Use)
				ready:set(use(settled))
			end)
		elseif scrolls then
			picker = Host.ScrollingFrame((p :: unknown) :: Types.ScrollingFrameNativeProps)
		else
			picker = Host.Frame(p)
		end
		surfaces.entries[picker] = entryName
		Compose.cleanup(function()
			surfaces.entries[picker] = nil
		end)
		local overflows: ComposeTypes.ReadOnlyValue<boolean>? = nil
		if scrolls then
			local scroller = picker :: ScrollingFrame
			overflows = strips(picker, scroller, asMap(p), p.Size, {
				across = across,
				spilling = spilling,
				stripHeight = stripHeight,
				chosenOrder = chosenOrder,
				boxes = segmentBoxes,
			})
		end
		local function marked(root: GuiObject): GuiObject
			local signal = overflows
			if signal then
				Compose.watch(function(use: ComposeTypes.Use)
					root:SetAttribute("FacetOverflow", if use(signal) then true else nil)
				end)
			end
			return root
		end
		if not labelled then
			local width = layoutWidth(picker)
			Compose.watch(function(use: ComposeTypes.Use)
				room:set(use(width))
			end)
		end
		if style == "segmented" then
			picker:AddTag("facet-segmented")
			if spec.multiple ~= true then
				slideSelection(picker, segmentBoxes, chosenOrder, spec.indicator)
			end
			surfaces.attach(picker, {
				Host.UISizeConstraint "TargetFloor" {
					MinSize = function(use: ComposeTypes.Use)
						local rung = if spec.controlSize ~= nil
							then ctx.controlSize(spec.controlSize, "height", use)
							else 44
						return V2.new(
							0,
							if read(spec.axis, use) == "y"
								then 0
								elseif segmentInput(use) == "Touch" then math.max(
									rung,
									44 + 2 * segmentMetrics.inset
								)
								elseif spec.controlSize ~= nil or authoredHeight(use) ~= nil then rung
								else rung + 2 * segmentMetrics.inset
						)
					end,
				},
			})
			if spec.corners then
				surfaces.attach(picker, {
					Host.UICorner "Corners" { CornerRadius = D.new(if spec.corners == "pill" then 1 else 0, 0) },
				})
				picker:AddTag(if spec.corners == "pill" then "facet-segmented-pill" else "facet-segmented-square")
			end
			if spec.appearance ~= nil then
				Compose.watch(function(use: ComposeTypes.Use)
					local word = shared.appearanceFor("segmented", read(spec.appearance, use))
					themeSupport.setTag(runtime, picker, "facet-segmented-stroke", word == "stroke")
					themeSupport.setTag(runtime, picker, "facet-segmented-utility", word == "utility")
				end)
			end
		end
		if spec.label == nil then
			return marked(picker)
		end
		picker.Name = "Options"
		local label = ctx.text({
			Name = "Label",
			Text = derive(function(use: ComposeTypes.Use?)
				return readText(spec.label, use) or ""
			end, spec.label),
			Size = D2.new(if vertical then 1 else 0, 0, 0, 0),
			AutomaticSize = if vertical then E.AutomaticSize.Y else E.AutomaticSize.XY,
			TextWrapped = vertical,
			TextXAlignment = E.TextXAlignment.Left,
		})
		local outer = ctx.props(spec, pickerKeys, {
			Name = "Picker",
			BackgroundTransparency = 1,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		})
		if vertical then
			return ctx.column({ label, picker }, outer)
		end
		fieldLabel = label
		if style == "segmented" then
			runtime.mount(function()
				return Host.UIGradient "FadePaint" {
					Transparency = function(use: ComposeTypes.Use): NumberSequence
						return ctx.types.NumberSequence.new(if use(ready) then 0 else 1)
					end,
				}
			end, label)
		end
		runtime.mount(function()
			return Host.UIFlexItem { FlexMode = E.UIFlexMode.Grow }
		end, label)
		local row = ctx.row({ label, picker }, outer)
		local layout = assert(row:FindFirstChildWhichIsA("UIListLayout"))
		layout.VerticalAlignment = E.VerticalAlignment.Center
		layout.Padding = D.new(0, 16)
		layout.Wraps = true
		local width = layoutWidth(row)
		Compose.watch(function(use: ComposeTypes.Use)
			room:set(use(width))
		end)

		local limit = picker:FindFirstChild("TargetFloor")
		local maxSize = function(use: ComposeTypes.Use)
			return V2.new(use(width), math.huge)
		end
		if limit then
			runtime.decorate(limit, { MaxSize = maxSize })
		else
			surfaces.attach(picker, { Host.UISizeConstraint { MaxSize = maxSize } })
		end
		return marked(row)
	end
	local function normalizeOption<V>(option: Nav.PickerOption<V>): Nav.PickerOption<V>
		if option.value == nil and option.id ~= nil then
			local normalized = table.clone(option)
			local map = asMap(normalized)
			map.value = option.id
			return normalized
		end
		return option
	end
	return optionsStyle, normalizeOption
end
