--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local InputProps = require("./input_props")
local ThemeTypes = require("./theme_types")
local decoration = require("./native_decoration")
local reducedMotion = require("./motion").reduced

return function(
	ctx: Shared.Context,
	spec: InputProps.ButtonProps,
	p: Shared.TextButtonProps,
	reserveBusyInset: boolean,
	target: () -> TextButton,
	dot: (number, (ComposeTypes.Use) -> number) -> Frame
): ComposeTypes.Directive
	local runtime, Host, Compose, read = ctx.runtime, ctx.Host, ctx.Compose, ctx.read
	local D, D2, V2 = ctx.types.UDim, ctx.types.UDim2, ctx.types.Vector2
	if reserveBusyInset then
		p[#p + 1] = Host.UIPadding {
			PaddingRight = function(use: ComposeTypes.Use): UDim
				if read(spec.busy, use) ~= true then
					return D.new(0, 0)
				end
				local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
				local skin = package and package.chrome and package.chrome.control
				return D.new(0, 32 + (if skin and skin.contentInsets then skin.contentInsets.right or 0 else 0))
			end,
		}
	end
	return Compose.show(function(use: ComposeTypes.Use)
		return read(spec.busy, use) == true
	end, function()
		local phase = runtime.timeline({ duration = ctx.metric("motion.durations.busyLoop"), repeats = math.huge })
		local dotsReduced = reducedMotion(ctx)
		local dots: Shared.FrameProps = {
			Name = "Busy",
			Size = D2.fromOffset(18, 18),
			AnchorPoint = V2.new(if reserveBusyInset then 0 else 1, 0.5),
			Position = D2.new(1, if reserveBusyInset then 5 else -5, 0.5, 0),
			BackgroundTransparency = 1,
			ZIndex = 2,
		}
		for index = 1, 3 do
			dots[#dots + 1] = dot(index, function(use: ComposeTypes.Use): number
				return if dotsReduced(use) then 0 else 0.2 + 0.6 * ((use(phase.progress) + index / 3) % 1)
			end)
		end
		local busy = Host.Frame(dots)
		ctx.playWhileShown(phase, busy)
		return if reserveBusyInset then busy else decoration(Compose, runtime, ctx.types, target(), busy)
	end)
end
