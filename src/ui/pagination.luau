--!strict
local ThemeTypes = require("./theme_types")
local ControlTypes = require("./control_types")
local Types = require("./types")
local Content = require("./content_types")
local ComposeTypes = require("../vendor/compose/src/core")
local values = require("./content_values")
local ContentProps = require("./content_props")
local model = require("./pagination_model")
local repairFocus = require("./pagination_focus")
local sizeLimits = require("./size_limits")

local PAGINATION_KEYS = table.freeze({
	"page",
	"onChange",
	"pageCount",
	"hasNext",
	"hasPrevious",
	"siblingCount",
	"boundaryCount",
	"showFirstLast",
	"form",
	"label",
	"direction",
	"controlSize",
	"enabled",
	"controls",
	"grow",
})

return function(ctx: Types.Context, UI: ControlTypes.Controls): ()
	local Host, Compose, read = ctx.Host, ctx.Compose, ctx.read
	local readSource = ctx.readSource
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local limits = sizeLimits(ctx)

	UI.Pagination = ctx.construct("Pagination", function(spec: ContentProps.PaginationSpec): Frame
		model.check(ctx, spec)
		local form: Content.PaginationForm = spec.form or "numbers"
		local format = spec.label
		local direction = spec.direction or "ltr"
		local sibling, boundary = spec.siblingCount or 1, spec.boundaryCount or 1
		local showFirstLast = spec.showFirstLast == true
		local onChange = spec.onChange
		local checks = values(ctx, "Pagination")
		if spec.controls then
			spec.controls.diagnostics = checks.list
		end
		local pageIn = checks.legal<<number>>("page", spec.page, model.isPage, "must be a finite whole number")
		local countIn = checks.legal<<number?>>(
			"pageCount",
			spec.pageCount,
			model.isCount,
			"must be a whole number of 0 or more, or nil"
		)
		local nextIn = checks.legal<<boolean?>>("hasNext", spec.hasNext, model.isFlag, "must be a boolean")
		local previousIn = checks.legal<<boolean?>>("hasPrevious", spec.hasPrevious, model.isFlag, "must be a boolean")
		local enabled = function(use: ComposeTypes.Use?): boolean
			return read(spec.enabled, use) ~= false
		end
		local lastClamp: string? = nil
		local state = Compose.formula(function(use: ComposeTypes.Use): model.State
			local page, count = use(pageIn), use(countIn)
			local current: number?
			if count == 0 then
				current = nil
			elseif count ~= nil then
				current = math.clamp(page, 1, count)
			else
				current = math.max(page, 1)
			end
			local clamp = if current ~= nil and current ~= page then `{page}->{current}` else nil
			if clamp ~= nil and clamp ~= lastClamp then
				checks.note(`Facet UI.Pagination: page {page} is outside 1 to {count or "?"}; the row shows {current}`)
			end
			lastClamp = clamp
			if current == nil then
				return { current = nil, count = count, hasPrevious = false, hasNext = false }
			elseif count ~= nil then
				return { current = current, count = count, hasPrevious = current > 1, hasNext = current < count }
			end
			return {
				current = current,
				count = nil,
				hasPrevious = use(previousIn) == true and current > 1,
				hasNext = use(nextIn) == true and current < model.MAX_SAFE,
			}
		end)
		local function target(kind: string, page: number?, use: ComposeTypes.Use?): number?
			local st = ctx.readSource(state, use)
			local current = st.current
			if current == nil then
				return nil
			end
			if kind == "previous" then
				return if st.hasPrevious then current - 1 else nil
			elseif kind == "next" then
				return if st.hasNext then current + 1 else nil
			elseif kind == "first" then
				return if st.hasPrevious then 1 else nil
			elseif kind == "last" then
				return if st.count ~= nil and current < st.count then st.count else nil
			elseif page ~= nil and page ~= current and page >= 1 and (st.count == nil or page <= st.count) then
				return page
			end
			return nil
		end

		local floor = function(use: ComposeTypes.Use?): number
			return math.max(
				(ctx.metric("targetSizes.minimum", use)),
				(ctx.controlSize(spec.controlSize, "height", use))
			)
		end
		local gap = function(use: ComposeTypes.Use?): number
			return (ctx.metric("space.xs", use))
		end
		local function measure(name: string, text: Types.Input<string>): TextLabel
			local label = ctx.text({
				Name = name,
				Text = text,
				Visible = false,
				TextWrapped = false,
				AutomaticSize = E.AutomaticSize.XY,
			})
			label:AddTag("facet-button")
			return label
		end
		local digits = measure("DigitMeasure", "0000000000")
		local ellipsis = measure("EllipsisMeasure", "…")
		local refused = false
		local function named(page: number, count: number?): string
			local ok, text = pcall(assert(format), page, count)
			if ok and type(text) == "string" then
				return text
			end
			if not refused then
				refused = true
				checks.note(`Facet UI.Pagination: label must return a string for page {page}; the row shows the number`)
			end
			return tostring(page)
		end
		local known = Compose.formula(function(use: ComposeTypes.Use): number?
			return use(state).count
		end)
		local sampled = Compose.formula(function(use: ComposeTypes.Use): string
			local count = use(known)
			if format == nil or form == "arrows" or count == nil then
				return ""
			end
			local lines: { string } = {}
			for page = 1, math.min(count, model.SAMPLED) do
				lines[page] = named(page, count)
			end
			return table.concat(lines, "\n")
		end)
		local function phrase(current: number | string, count: number?, use: ComposeTypes.Use): string
			if count ~= nil then
				return ctx.phrase(
					"Facet.PageOf",
					"Page {current} of {count}",
					{ current = current, count = count },
					use
				)
			end
			return ctx.phrase("Facet.Page", "Page {current}", { current = current }, use)
		end
		local function caption(current: number, count: number?, use: ComposeTypes.Use): string
			if format then
				return named(current, count)
			elseif form == "step" then
				return if count ~= nil then `{current} / {count}` else tostring(current)
			end
			return phrase(current, count, use)
		end
		local widest = measure("LabelMeasure", function(use: ComposeTypes.Use): string
			local st = use(state)
			if st.current == nil then
				return "No pages"
			end
			if format then
				local lines = use(sampled)
				if form == "arrows" or (st.count ~= nil and st.current <= model.SAMPLED) then
					return lines
				end
				local own = named(st.current, st.count)
				return if lines == "" then own else `{lines}\n{own}`
			end
			local zeros =
				string.rep("0", if st.count ~= nil then #tostring(st.count) else math.max(4, #tostring(st.current)))
			if form == "step" then
				return if st.count ~= nil then `{zeros} / {st.count}` else zeros
			end
			return phrase(zeros, st.count, use)
		end)
		local unit = ctx.layoutUnit(digits)
		local digitBounds, ellipsisBounds, widestBounds =
			ctx.layoutBounds(digits, unit), ctx.layoutBounds(ellipsis, unit), ctx.layoutBounds(widest, unit)
		local offered = Compose.cell(0)
		local function pageWidth(page: number, use: ComposeTypes.Use?): number
			local digit = readSource(digitBounds, use).X / 10
			local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
			local skin = package and package.chrome and package.chrome.control
			local carve = if skin then skin.contentInsets else nil
			local chrome = 2 * ctx.controlSize("compact", "paddingX", use)
				+ (if carve then carve.left or 0 else 0)
				+ (if carve then carve.right or 0 else 0)
			return math.max(ctx.controlSize("compact", "height", use), math.ceil(digit * #tostring(page) + chrome))
		end
		local function slotWidth(page: number, use: ComposeTypes.Use?): number
			return math.max(floor(use), pageWidth(page, use))
		end
		local entries = Compose.formula(function(use: ComposeTypes.Use): { model.Entry }
			return model.arrange(
				use(state),
				form,
				sibling,
				boundary,
				showFirstLast,
				direction,
				floor,
				gap,
				ellipsisBounds,
				offered,
				slotWidth,
				use
			)
		end)
		local disposed = false
		Compose.cleanup(function()
			disposed = true
		end)
		local function propose(kind: string, page: number?)
			if disposed or not enabled() then
				return
			end
			local nextPage = target(kind, page)
			if nextPage ~= nil then
				onChange(nextPage)
			end
		end
		local icons: { [string]: string } = {
			first = if direction == "rtl" then "chevron.last" else "chevron.first",
			previous = if direction == "rtl" then "chevron.trailing" else "chevron.leading",
			next = if direction == "rtl" then "chevron.leading" else "chevron.trailing",
			last = if direction == "rtl" then "chevron.first" else "chevron.last",
		}
		local names: { [string]: string } =
			{ first = "First page", previous = "Previous page", next = "Next page", last = "Last page" }
		local gui = ctx.config.services.GuiService
		local pageButtons: { [number]: TextButton } = {}
		local arrowButtons: { [string]: TextButton } = {}
		local lost = Compose.cell(0)
		local function loseFocus()
			lost:update(function(count: number): number
				return count + 1
			end)
		end
		local function watchFocus(button: TextButton)
			Compose.cleanup(function()
				if gui and ctx.selection.get() == button then
					loseFocus()
				end
			end)
		end
		local items = Compose.keyed({
			from = entries,
			key = function(entry: model.Entry): string
				return entry.key
			end,
			render = function(
				source: ComposeTypes.ReadOnlyValue<model.Entry>,
				index: ComposeTypes.ReadOnlyValue<number>
			): Instance
				local entry = source:peek()
				if entry.kind == "page" then
					local page = assert(entry.page)
					local button: TextButton = UI.Button {
						Name = `Page-{page}`,
						label = tostring(page),
						controlSize = "compact",
						AnchorPoint = V2.new(0.5, 0.5),
						Position = D2.fromScale(0.5, 0.5),
						Size = function(use: ComposeTypes.Use)
							return D2.fromOffset(pageWidth(page, use), ctx.controlSize("compact", "height", use))
						end,
						AutomaticSize = E.AutomaticSize.None,
						selected = function(use: ComposeTypes.Use)
							return use(state).current == page
						end,
						enabled = enabled,
						onActivate = function()
							propose("page", page)
						end,
					}
					pageButtons[page] = button
					watchFocus(button)
					Compose.cleanup(function()
						if pageButtons[page] == button then
							pageButtons[page] = nil
						end
					end)
					return Host.Frame(`Slot-{page}`)({
						LayoutOrder = index,
						BackgroundTransparency = 1,
						Size = function(use: ComposeTypes.Use)
							return D2.fromOffset(slotWidth(page, use), floor(use))
						end,
						button,
					})
				elseif entry.kind == "gap" then
					local mark = ctx.text({
						Name = entry.key,
						Text = "…",
						LayoutOrder = index,
						AutomaticSize = E.AutomaticSize.XY,
					})
					mark:AddTag("facet-secondary")
					return mark
				elseif entry.kind == "label" then
					return ctx.text({
						Name = "Label",
						LayoutOrder = index,
						Text = function(use: ComposeTypes.Use): string
							local st = use(state)
							if st.current == nil then
								return "No pages"
							end
							return caption(st.current, st.count, use)
						end,
						TextXAlignment = E.TextXAlignment.Center,
						AutomaticSize = function(use: ComposeTypes.Use)
							return if use(widestBounds).X > 0 then E.AutomaticSize.None else E.AutomaticSize.XY
						end,
						Size = function(use: ComposeTypes.Use)
							return D2.fromOffset(math.ceil(use(widestBounds).X), floor(use))
						end,
					})
				end
				local kind = entry.kind
				local button: TextButton = UI.Button {
					Name = string.upper(string.sub(kind, 1, 1)) .. string.sub(kind, 2),
					LayoutOrder = index,
					label = "",
					name = names[kind],
					icon = icons[kind],
					Size = function(use: ComposeTypes.Use)
						return D2.fromOffset(floor(use), floor(use))
					end,
					AutomaticSize = E.AutomaticSize.None,
					enabled = function(use: ComposeTypes.Use)
						return enabled(use) and target(kind, nil, use) ~= nil
					end,
					onActivate = function()
						propose(kind)
					end,
				}
				arrowButtons[kind] = button
				watchFocus(button)
				Compose.cleanup(function()
					if arrowButtons[kind] == button then
						arrowButtons[kind] = nil
					end
				end)
				return button
			end,
		})
		local row = Host.ScrollingFrame "Row" {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = D2.fromScale(1, 1),
			CanvasSize = D2.fromOffset(0, 0),
			AutomaticCanvasSize = E.AutomaticSize.X,
			ScrollingDirection = E.ScrollingDirection.X,
			ScrollBarThickness = 0,
			Host.UIListLayout {
				FillDirection = E.FillDirection.Horizontal,
				HorizontalAlignment = E.HorizontalAlignment.Center,
				VerticalAlignment = E.VerticalAlignment.Center,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = function(use: ComposeTypes.Use)
					return ctx.types.UDim.new(0, gap(use))
				end,
			},
			items,
		}
		if gui and gui.GetPropertyChangedSignal then
			local selected = ctx.selection.observe()
			ctx.runtime.decorate(row, {
				Selectable = function(use: ComposeTypes.Use)
					local current = use(selected)
					return not (current ~= nil and current:IsDescendantOf(row))
				end,
			})
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local current = use(state).current
			row:SetAttribute("FacetEntry", if current then `Page-{current}` else nil)
		end)
		local rootProps = ctx.props(spec, PAGINATION_KEYS, {
			Name = "Pagination",
			BackgroundTransparency = 1,
			Size = function(use: ComposeTypes.Use)
				if form ~= "step" then
					return D2.new(1, 0, 0, floor(use))
				end
				local count = #use(entries)
				local wide = (count - 1) * (floor(use) + gap(use)) + math.ceil(use(widestBounds).X)
				return D2.fromOffset(wide, floor(use))
			end,
			Attributes = {
				FacetCurrent = function(use: ComposeTypes.Use)
					return use(state).current
				end,
				FacetCount = function(use: ComposeTypes.Use)
					return use(state).count
				end,
				FacetForm = form,
				FacetDirection = direction,
			},
			digits,
			ellipsis,
			widest,
			row,
		})
		local flex = limits.grow(spec.grow)
		if flex ~= nil then
			rootProps[#rootProps + 1] = flex
		end
		local root = Host.Frame(rootProps)
		local rootSize = ctx.layoutSize(root, unit)
		Compose.watch(function(use: ComposeTypes.Use)
			local width = use(rootSize).X
			if width > 0 then
				offered:set(width)
			end
		end)
		repairFocus(ctx, root, state, entries, target, pageButtons, arrowButtons, lost, loseFocus)
		root:SetAttribute("FacetSelectionOwner", true)
		return root
	end)
end
