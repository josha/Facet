--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local NavigationProps = require("./navigation_props")

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: NavigationProps.PageViewSpec,
	indexById: { [string]: number },
	unit: ComposeTypes.ReadOnlyValue<number>,
	hugs: boolean,
	reservesStrip: boolean,
	strip: ComposeTypes.Value<number>,
	tallest: ComposeTypes.Value<number>,
	footerHeight: ComposeTypes.Value<number>,
	step: (number) -> ()
): (Frame, GuiObject?)
	local Host, Compose, runtime = ctx.Host, ctx.Compose, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local overlayIndicators = spec.indicatorPlacement == "overlay"
	local function pageOf(current: number, use: ComposeTypes.Use): string
		return ctx.phrase("Facet.PageOf", "Page {current} of {count}", { current = current, count = #spec.pages }, use)
	end
	local footer: { Types.Child } = {}
	local indicatorRow: GuiObject? = nil
	if spec.summary ~= false then
		table.insert(
			footer,
			ctx.text({
				Name = "Summary",
				Text = function(use: ComposeTypes.Use)
					return pageOf(indexById[use(spec.selection)], use)
				end,
				AutomaticSize = E.AutomaticSize.XY,
			})
		)
	end
	if spec.indicators ~= false then
		local dots: { ComposeTypes.Child } = {}
		for index, page in spec.pages do
			local id = page.id
			local dot = UI.Button(id)({
				name = function(use: ComposeTypes.Use): string
					return pageOf(index, use)
				end,
				LayoutOrder = index,
				Size = D2.fromOffset(if overlayIndicators then 24 else 44, 44),
				target = if overlayIndicators then "inline" else "hit",
				AutomaticSize = E.AutomaticSize.None,
				BackgroundTransparency = 1,
				selected = function(use: ComposeTypes.Use): boolean
					return use(spec.selection) == id
				end,
				onActivate = function()
					spec.selection:set(id)
				end,
			})
			dot:AddTag("facet-page-indicator")
			runtime.mount(function()
				return ctx.styled(
					Host.Frame "Dot" {
						AnchorPoint = V2.new(0.5, 0.5),
						Position = D2.fromScale(0.5, 0.5),
						Size = D2.fromOffset(8, 8),
						BorderSizePixel = 0,
						Host.UICorner { CornerRadius = ctx.round },
					},
					"page-dot"
				)
			end, dot)
			table.insert(dots, dot)
		end
		local rowProps: Types.FrameProps = { Name = "Indicators" }
		if overlayIndicators then
			rowProps.AnchorPoint = V2.new(0.5, 1)
			rowProps.Position = function(use: ComposeTypes.Use): UDim2
				return if hugs then D2.new(0.5, 0, 0, use(tallest)) else D2.new(0.5, 0, 1, -use(footerHeight))
			end
			rowProps.ZIndex = 2
		end
		local row = ctx.row(dots, rowProps)
		assert(row:FindFirstChildWhichIsA("UIListLayout")).Padding = ctx.types.UDim.new(0, 0)
		if overlayIndicators then
			indicatorRow = row
			if reservesStrip then
				local rowSize, rowUnit = ctx.observe.AbsoluteSize(row), ctx.layoutUnit(row)
				Compose.watch(function(use: ComposeTypes.Use)
					strip:set(math.ceil(use(rowSize).Y / math.max(use(rowUnit), 0.001) - 1e-3))
				end)
			end
		else
			table.insert(footer, row)
		end
	end
	if spec.controls ~= false then
		table.insert(
			footer,
			ctx.row({
				UI.Button "Previous" {
					label = "Previous",
					enabled = function(use: ComposeTypes.Use)
						return indexById[use(spec.selection)] > 1
					end,
					onActivate = function()
						step(-1)
					end,
				},
				UI.Button "Next" {
					label = "Next",
					enabled = function(use: ComposeTypes.Use)
						return indexById[use(spec.selection)] < #spec.pages
					end,
					onActivate = function()
						step(1)
					end,
				},
			})
		)
	end
	local column = ctx.column(footer, {
		Name = "Footer",
		Position = function(use: ComposeTypes.Use)
			return if hugs then D2.fromOffset(0, use(tallest)) else D2.new(0, 0, 1, -use(footerHeight))
		end,
		Size = function(use: ComposeTypes.Use)
			return D2.new(1, 0, 0, use(footerHeight))
		end,
		AutomaticSize = E.AutomaticSize.None,
	})
	local footerLayout = assert(column:FindFirstChildWhichIsA("UIListLayout"))
	footerLayout.HorizontalAlignment = E.HorizontalAlignment.Center
	if #footer > 0 then
		local measured = ctx.observe.AbsoluteContentSize(footerLayout)
		Compose.watch(function(use: ComposeTypes.Use)
			footerHeight:set(math.ceil(use(measured).Y / math.max(use(unit), 0.001) - 1e-3))
		end)
	end
	return column, indicatorRow
end
