--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local ContentProps = require("./content_props")
local ControlTypes = require("./control_types")
local standardIcons = require("./icons")
local parts = require("./overlay_parts")

local function addGlyph(ctx: Types.Context, glyph: string, artwork: ImageLabel, row: boolean)
	local Host, runtime, E, D2 = ctx.Host, ctx.runtime, ctx.types.Enum, ctx.types.UDim2
	runtime.mount(function()
		local centered = ctx.types.Vector2.new(0.5, 0.5)
		if standardIcons.registered(glyph) then
			return Host.Frame "Glyph" {
				AnchorPoint = centered,
				Position = D2.fromScale(0.5, 0.5),
				Size = if row then D2.fromScale(1, 1) else D2.fromScale(0.75, 0.75),
				BackgroundTransparency = 1,
				Host.UIAspectRatioConstraint { AspectRatio = 1 },
				ctx.icon(glyph, { Name = "Icon", Size = D2.fromScale(1, 1) }),
			}
		end
		return ctx.text({
			Name = "Glyph",
			AutomaticSize = E.AutomaticSize.None,
			AnchorPoint = centered,
			Position = D2.fromScale(0.5, 0.5),
			Size = if row then D2.fromScale(1, 1) else D2.fromScale(1, 0.75),
			Text = glyph,
			TextScaled = true,
			TextXAlignment = E.TextXAlignment.Center,
			TextYAlignment = E.TextYAlignment.Center,
		})
	end, artwork)
end

return function(ctx: Types.Context, UI: ControlTypes.Controls)
	local Host, Compose, runtime = ctx.Host, ctx.Compose, ctx.runtime
	local E, D2 = ctx.types.Enum, ctx.types.UDim2
	local landscape: ComposeTypes.ReadOnlyValue<boolean>? = nil
	local function shortLandscape(): ComposeTypes.ReadOnlyValue<boolean>
		local held = landscape
		if held == nil then
			held = Compose.withOwner(ctx.lifetime, function(): ComposeTypes.ReadOnlyValue<boolean>
				return Compose.formula(function(use: ComposeTypes.Use): boolean
					local env = if UI.environment then UI.environment() else nil
					return env ~= nil and use(env.isShort) and use(env.isLandscape)
				end)
			end)
			landscape = held
		end
		return assert(held)
	end
	local function thumb(use: ComposeTypes.Use): number
		return ctx.controlSize(ctx.config.controlSize, "height", use)
	end
	return function(
		spec: ContentProps.CardSpec,
		image: Types.Input<string>,
		media: boolean,
		row: boolean,
		ratio: number
	): ImageLabel
		local artwork = Host.ImageLabel {
			Name = "Artwork",
			LayoutOrder = 1,
			BackgroundTransparency = 1,
			Image = image,
			Visible = media,
			AnchorPoint = if row then ctx.types.Vector2.new(0, 0.5) else nil,
			Position = if row
				then function(use: ComposeTypes.Use): UDim2
					return D2.new(0, ctx.metric("space.s", use), 0.5, 0)
				end
				else nil,
			Size = if row
				then function(use: ComposeTypes.Use): UDim2
					return D2.fromOffset(thumb(use), thumb(use))
				end
				elseif media then D2.new(1, 0, 0, 100000)
				else D2.new(1, 0, 0, 0),
			ScaleType = if spec.imageFraming == "fit" then E.ScaleType.Fit else E.ScaleType.Crop,
			Host.UIAspectRatioConstraint {
				AspectRatio = if row
					then 1
					elseif not media or ratio >= 4 then ratio
					else (function()
						local shortLand = shortLandscape()
						return function(use: ComposeTypes.Use): number
							return if use(shortLand) then 4 else ratio
						end
					end)(),
				AspectType = E.AspectType.FitWithinMaxSize,
				DominantAxis = E.DominantAxis.Width,
			},
		}
		if spec.artwork then
			local build = spec.artwork
			runtime.mount(function()
				local live = build()
				assert(parts.instance(live) and live:IsA("GuiObject"), "Facet UI.Card: artwork must return a GuiObject")
				runtime.decorate(live, { Size = D2.fromScale(1, 1) })
				return live
			end, artwork)
		end
		if spec.glyph and spec.artwork == nil and spec.image == nil then
			addGlyph(ctx, spec.glyph, artwork, row)
		end
		return artwork
	end
end
