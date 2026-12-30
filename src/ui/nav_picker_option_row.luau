--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local ControlTypes = require("./control_types")
local Media = require("./media_types")
local Nav = require("./navigation_types")
local NavigationProps = require("./navigation_props")
local PickerParts = require("./nav_picker_parts")
local Slide = require("./nav_picker_slide")
local segmentMetrics = require("./segment_metrics")
local themeSupport = require("./theme_support")

local RADIO_MARK = 18 + 8

type Use = ComposeTypes.Use
export type Menu<V> = {
	spec: NavigationProps.PickerSpec<V>,
	style: string,
	vertical: boolean,
	choice: PickerParts.Choice<V>,
	shared: PickerParts.Parts,
	fixedOptions: boolean,
	room: ComposeTypes.Value<number>,
	spilling: ComposeTypes.Value<boolean>,
	multipleOrder: ComposeTypes.Value<number>?,
	segmentBoxes: Slide.SegmentBoxes,
	across: (Use?) -> boolean,
	hugs: (Use?) -> boolean,
	stripHeight: (Use?) -> number,
	authoredHeight: (Use?) -> number?,
	measureCaption: (Instance, number?) -> (),
	radioMark: (TextButton, boolean, (Use) -> boolean) -> (),
}

local function create(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces, parts: PickerParts.Parts)
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local readAutomatic, readText = read<<Enum.AutomaticSize?>>, read<<string?>>
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local derive, sideChrome, wrapCaptions = parts.derive, parts.sideChrome, parts.wrapCaptions
	return function<V>(
		menu: Menu<V>,
		source: ComposeTypes.ReadOnlyValue<Nav.PickerOption<V>>,
		index: ComposeTypes.ReadOnlyValue<number>
	): GuiObject
		local spec, style, shared = menu.spec, menu.style, menu.shared
		local isSelected, select, options = menu.choice.isSelected, menu.choice.select, menu.choice.options
		local fixedOptions, room, spilling = menu.fixedOptions, menu.room, menu.spilling
		local across, hugs, stripHeight, authoredHeight = menu.across, menu.hugs, menu.stripHeight, menu.authoredHeight
		local current = source:peek()
		local fixed = fixedOptions and spec.query == nil
		local fixedValue = current.value
		local selected: (ComposeTypes.Use) -> boolean = if fixed
			then function(use: ComposeTypes.Use): boolean
				return isSelected(fixedValue, use)
			end
			else function(use: ComposeTypes.Use): boolean
				return isSelected(use(source).value, use)
			end
		local sealed = style == "segmented" and current.icon ~= nil
		local function labelOf(use: ComposeTypes.Use?): string
			if read(spec.iconOnly, use) then
				return ""
			end
			local option = if use and not fixed then use(source) else current
			return read<<string>>(option.label, use)
		end
		local function nameOf(use: ComposeTypes.Use?): string
			local option = if use and not fixed then use(source) else current
			local badge = read(option.badge, use)
			return tostring(read(option.label, use)) .. (if badge ~= nil and badge ~= "" then ` ({badge})` else "")
		end
		local function enabledOf(use: ComposeTypes.Use?): boolean
			local option = if use and not fixed then use(source) else current
			return read(spec.enabled, use) ~= false and read(option.enabled, use) ~= false
		end
		local button = UI.Button {
			Name = tostring(current.id or current.value),
			controlSize = spec.controlSize,
			LayoutOrder = if fixed then index:peek() else index,
			Size = function(use: ComposeTypes.Use)
				if across(use) then
					local height = stripHeight(use)
					height = math.max(authoredHeight(use) or 0, height)
					return D2.fromOffset(0, math.max(0, height - 2 * segmentMetrics.inset))
				end
				local height = if spec.controlSize ~= nil then ctx.controlSize(spec.controlSize, "height", use) else 44
				local automatic = readAutomatic(spec.AutomaticSize, use)
				local hug = style == "segmented" and (automatic == E.AutomaticSize.X or automatic == E.AutomaticSize.XY)
				return D2.new(if hug then 0 else 1, 0, 0, height)
			end,
			AutomaticSize = if style ~= "segmented"
				then E.AutomaticSize.Y
				else derive(function(use: ComposeTypes.Use?)
					local automatic = readAutomatic(spec.AutomaticSize, use)
					return if across(use)
						then E.AutomaticSize.X
						elseif automatic == E.AutomaticSize.X or automatic == E.AutomaticSize.XY then E.AutomaticSize.XY
						else E.AutomaticSize.Y
				end, spec.axis, spec.AutomaticSize),
			label = derive(labelOf, if fixed then nil else source, spec.iconOnly, current.label),
			name = derive(nameOf, if fixed then nil else source, current.label, current.badge),
			subtitle = if source:peek().description ~= nil
					or source:peek().badge ~= nil
					or style == "radioGroup"
					or not fixedOptions
				then function(use: ComposeTypes.Use)
					return readText(use(source).description, use) or ""
				end
				else nil,
			icon = shared.liveIcon(source),
			TextSize = spec.textSize,
			TextXAlignment = if style == "segmented" then E.TextXAlignment.Center else nil,
			trailingIcon = if read(spec.indicator) == "none" and style ~= "segmented" then "checkmark" else nil,
			selected = function(use: ComposeTypes.Use)
				local indicator = read(spec.indicator, use)
				return selected(use) and indicator ~= "underline" and (indicator ~= "none" or style == "segmented")
			end,
			enabled = derive(enabledOf, if fixed then nil else source, spec.enabled, current.enabled),
			haptic = if spec.multiple
				then true
				elseif ctx.config.pressHaptic == nil then false
				else function(use: ComposeTypes.Use)
					return not selected(use)
				end,
			onActivate = function()
				select(source:peek().value)
			end,
		}
		if sealed then
			Compose.watch(function(use: ComposeTypes.Use)
				themeSupport.setTag(runtime, button, "facet-button-glyph", labelOf(use) == "")
			end)
		end
		local glyph = if sealed then button:FindFirstChild("LeadingIcon", true) else nil
		if glyph and (current.badge ~= nil or not fixed) then
			local corner = UI.badged(
				Host.Frame { Name = "Anchor", BackgroundTransparency = 1, Size = D2.fromScale(1, 1) },
				function(use: ComposeTypes.Use): string?
					local badge = read(use(source).badge, use)
					return if badge == nil then nil else tostring(badge)
				end
			)
			runtime.decorate(corner, { Size = D2.fromScale(1, 1), AutomaticSize = E.AutomaticSize.None })
			runtime.mount(function()
				return corner
			end, glyph)
		end
		if read(spec.indicator) == "none" and style ~= "segmented" then
			local check = button:FindFirstChild("TrailingIcon", true)
			if check and check:IsA("GuiObject") then
				Compose.watch(function(use: ComposeTypes.Use)
					check.Visible = selected(use)
				end)
			end
		end
		local badgeContent = button:FindFirstChild("Content")
		if badgeContent and (current.badge ~= nil or not fixedOptions) then
			runtime.mountFragment(function(): Types.ChildList
				return {
					Compose.show(function(use: ComposeTypes.Use)
						local badge = read(use(source).badge, use)
						return badge ~= nil and badge ~= "" and not sealed
					end, function()
						local last = tostring(read(source:peek().badge))
						return UI.Badge {
							Name = "Count",
							LayoutOrder = 900,
							label = function(use: ComposeTypes.Use): string
								local badge = read(use(source).badge, use)
								if badge ~= nil and badge ~= "" then
									last = tostring(badge)
								end
								return last
							end,
						}
					end),
				}
			end, badgeContent)
		end
		if style == "radioGroup" then
			menu.radioMark(button, spec.indicatorPosition == "trailing", selected)
		end
		if source:peek().indicator ~= nil or not fixedOptions then
			local statusUI = UI
			surfaces.attach(button, {
				Compose.show(function(use: ComposeTypes.Use)
					return use(source).indicator ~= nil
				end, function()
					return statusUI.StatusIndicator {
						Name = "Status",
						AnchorPoint = V2.new(1, 0.5),
						Position = D2.new(1, -8, 0.5, 0),
						status = function(use: ComposeTypes.Use): Media.Status
							local mark = use(source).indicator
							if mark == nil then
								return "neutral"
							end
							local status = read<<Media.Status?>>(mark.status, use)
							return if status == nil then "neutral" else status
						end,
						form = current.indicator and current.indicator.form,
						count = function(use: ComposeTypes.Use)
							local mark = use(source).indicator
							return if mark then read<<number?>>(mark.count, use) else nil
						end,
					}
				end),
			})
		end
		local underlined = Compose.isValue(spec.indicator)
			or type(spec.indicator) == "function"
			or spec.indicator == "underline"
		surfaces.attach(button, {
			Host.UISizeConstraint {
				MinSize = function(use: ComposeTypes.Use)
					local strip = across(use)
					local width = if strip
						then math.max(0, 44 - sideChrome(spec.controlSize, use, sealed and labelOf(use) == ""))
						else 44
					return V2.new(width, if spec.controlSize ~= nil or strip then 0 else 44)
				end,
				MaxSize = if style == "segmented"
					then function(use: ComposeTypes.Use): Vector2
						return V2.new(math.max(44, use(room) - 2 * segmentMetrics.inset), math.huge)
					end
					else nil,
			},
			if underlined
				then Compose.show(function(use: ComposeTypes.Use)
					return read(spec.indicator, use) == "underline" and selected(use)
				end, function()
					return ctx.styled(
						Host.Frame "SelectionIndicator" {
							BorderSizePixel = 0,
							Size = D2.new(1, 0, 0, 2),
							Position = D2.new(0, 0, 1, -2),
							Selectable = false,
						},
						"selection-indicator"
					)
				end)
				else nil,
		})
		if style == "segmented" and not menu.vertical then
			surfaces.attach(button, {
				Host.UIFlexItem {
					FlexMode = function(use: ComposeTypes.Use): Enum.UIFlexMode
						return if read(spec.sizing, use) == "hug"
							then E.UIFlexMode.None
							elseif across(use) then if use(spilling) or hugs(use)
								then E.UIFlexMode.None
								else E.UIFlexMode.Grow
							else E.UIFlexMode.Fill
					end,
				},
			})
		end
		if fixed and not (Compose.isValue(current.label) or type(current.label) == "function") then
			button:SetAttribute("FacetLabel", current.label)
		else
			Compose.watch(function(use: ComposeTypes.Use)
				button:SetAttribute("FacetLabel", read(use(source).label, use))
			end)
		end
		local family = if style == "segmented" then "facet-segment" else "facet-choice"
		button:AddTag(family)
		if style == "radioGroup" then
			wrapCaptions(button, spec.controlSize, function(use: ComposeTypes.Use): number
				return use(room) - RADIO_MARK
			end)
		end
		if style == "segmented" then
			local function peers(use: ComposeTypes.Use): number
				return #use(options)
			end
			wrapCaptions(button, spec.controlSize, function(use: ComposeTypes.Use): number
				return use(room) - 2 * segmentMetrics.inset
			end, peers)
			shared.wrapWhenLong(button, function(use: ComposeTypes.Use): string
				return `{use(room) - 2 * segmentMetrics.inset}|{peers(use)}`
			end, button, true)
			local caption = button:FindFirstChild("Title", true) or button:FindFirstChild("Label", true)
			local extent = ctx.observe.AbsoluteSize(button)
			if ctx.config.theme ~= nil then
				local bounds: ComposeTypes.ReadOnlyValue<Vector2> = if caption and caption:IsA("TextLabel")
					then ctx.observe.TextBounds(caption)
					else ctx.observe.TextBounds(button)
				local captionUnit = ctx.layoutUnit(button)
				Compose.watch(function(use: ComposeTypes.Use)
					menu.measureCaption(button, use(bounds).Y / use(captionUnit))
				end)
			end
			menu.segmentBoxes[button] = { order = index, size = extent, at = ctx.observe.AbsolutePosition(button) }
			Compose.cleanup(function()
				menu.segmentBoxes[button] = nil
				menu.measureCaption(button, nil)
			end)
		end
		local content = button:FindFirstChild("Content")
		local layout = if content then content:FindFirstChildWhichIsA("UIListLayout") else nil
		if style ~= "segmented" and layout then
			layout.HorizontalAlignment = E.HorizontalAlignment.Left
		end
		local currentTag = family .. "-current"
		local trackMultiple = style == "segmented" and spec.multiple == true
		Compose.watch(function(use: ComposeTypes.Use)
			local indicator = read(spec.indicator, use)
			local chosen = selected(use)
			themeSupport.setTag(
				runtime,
				button,
				currentTag,
				chosen and indicator ~= "underline" and (indicator ~= "none" or style == "segmented")
			)
			if not trackMultiple then
				return
			end
			local order = use(index)
			local selectedOrder = assert(menu.multipleOrder)
			if chosen then
				selectedOrder:set(order)
			elseif selectedOrder:peek() == order then
				selectedOrder:set(0)
			end
		end)
		local section = source:peek().sectionTitle
		if section ~= nil and style ~= "segmented" then
			runtime.decorate(button, { LayoutOrder = 2 })
			return ctx.column({
				ctx.text({
					Name = "SectionTitle",
					Text = function(use: ComposeTypes.Use)
						return readText(section, use) or ""
					end,
				}, nil, "caption"),
				button,
			}, {
				Name = "Section-" .. button.Name,
				LayoutOrder = index,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
			})
		end
		return button
	end
end

return { create = create }
