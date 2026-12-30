--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local NavigationProps = require("./navigation_props")

return function(
	ctx: Types.Context,
	spec: NavigationProps.TabViewSpec,
	placement: ComposeTypes.ReadOnlyValue<string>,
	button: TextButton,
	glyph: GuiObject?
): Instance
	local Host, Compose, read = ctx.Host, ctx.Compose, ctx.read
	local D2, V2, D = ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim
	local insetSelection = Compose.formula(function(use: ComposeTypes.Use): boolean
		local choice = read(spec.indicatorPlacement, use)
		assert(
			choice == nil or choice == "aboveIcon" or choice == "belowIcon" or choice == "inset",
			"Invalid TabView.indicatorPlacement"
		)
		return use(placement) == "sidebar" or choice == "inset" or glyph == nil
	end)
	local function buildMark(): Frame
		return ctx.styled(
			Host.Frame "SelectionIndicator" {
				BorderSizePixel = 0,
				ZIndex = button.ZIndex,
				AnchorPoint = function(use: ComposeTypes.Use): Vector2
					return if use(insetSelection)
						then V2.zero
						else V2.new(0.5, if read(spec.indicatorPlacement, use) == "belowIcon" then 0 else 1)
				end,
				Size = function(use: ComposeTypes.Use): UDim2
					return if use(insetSelection)
						then D2.new(
							1,
							-2 * ctx.metric("controls.tabRailSelection.insetX", use),
							1,
							-2 * ctx.metric("controls.tabRailSelection.insetY", use)
						)
						else D2.fromOffset(
							ctx.metric("controls.tabMark.width", use),
							ctx.metric("controls.tabMark.height", use)
						)
				end,
				Position = function(use: ComposeTypes.Use): UDim2
					return if use(insetSelection)
						then D2.fromOffset(
							ctx.metric("controls.tabRailSelection.insetX", use),
							ctx.metric("controls.tabRailSelection.insetY", use)
						)
						else if read(spec.indicatorPlacement, use) == "belowIcon"
							then D2.new(0.5, 0, 1, ctx.metric("controls.tabMark.gap", use))
							else D2.new(0.5, 0, 0, -ctx.metric("controls.tabMark.gap", use))
				end,
				Host.UICorner {
					CornerRadius = function(use: ComposeTypes.Use): UDim
						return D.new(
							0,
							ctx.metric(
								if use(insetSelection)
									then "controls.tabRailSelection.radius"
									else "controls.tabMark.radius",
								use
							)
						)
					end,
				},
			},
			"selection-indicator"
		)
	end
	return Host.Folder {
		Compose.keyed {
			from = function(use: ComposeTypes.Use): { GuiObject }
				return { if use(insetSelection) then button else assert(glyph) }
			end,
			render = function(target: ComposeTypes.ReadOnlyValue<GuiObject>): Instance
				return Host.Folder {
					Compose.portal(target:peek(), function()
						return { buildMark() }
					end),
				}
			end,
		},
	}
end
