--!strict
local ThemeTypes = require("./theme_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local motion = require("./motion")
local OverlayProps = require("./overlay_props")
local arrival = require("./overlay_arrival")
local textMeasure = require("./text_measure")
local visualTarget = require("./visual_target")
local stackOf = require("./nav_toast_stack")

local MARGIN, HUG_MAX, ROW_Z = 8, 560, 70

return function(ctx: Types.Context, surfaces: Nav.Surfaces)
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local E, D2, V2, UD = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim
	local function limitedSlide(
		phase: Nav.PresencePhase?,
		entered: ComposeTypes.ReadOnlyValue<boolean>,
		level: (ComposeTypes.Use?) -> motion.Level
	): ((ComposeTypes.Use) -> number, (ComposeTypes.Use) -> number)
		local toastTiming = ctx.motionTiming("toast")
		local arrivalReady = arrival.ready(phase)
		local present, fade, trail = ctx.motionEase("present"), ctx.motionEase("fade"), ctx.motionEase("trail")
		local function shown(use: ComposeTypes.Use): number
			return if (phase and use(phase.exiting)) or (arrivalReady and not use(arrivalReady))
				then 0
				elseif use(entered) then 1
				else 0
		end
		local function seconds(_: ComposeTypes.Use): number
			if level() == "limited" then
				return ctx.metric("motion.reducedFade")
			end
			return if phase and phase.exiting:peek() then toastTiming.exit else toastTiming.enter
		end
		local slide = runtime.tween(shown, {
			seconds = seconds,
			ease = function(t: number): number
				return if level() == "limited" then fade(t) else present(t)
			end,
		})
		local trailing = runtime.tween(shown, { seconds = seconds, ease = trail })
		local function amount(use: ComposeTypes.Use): number
			local current = level(use)
			if current ~= "normal" then
				return if current == "none" and phase and use(phase.exiting) then 0 else 1
			end
			return use(slide)
		end
		return amount,
			function(use: ComposeTypes.Use): number
				local current = level(use)
				return if current == "limited"
					then use(slide)
					elseif current == "normal" then use(trailing)
					else amount(use)
			end
	end

	local function plateWidth(spec: OverlayProps.ToastSpec, least: number, use: ComposeTypes.Use): number
		local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		local panel = if package and package.chrome then package.chrome.panel else nil
		local insets = if panel then panel.contentInsets else nil
		return math.max(least, if insets then insets.left or 0 else 0)
			+ math.max(least, if insets then insets.right or 0 else 0)
			+ (if spec.icon then ctx.controlSize(nil, "iconSize", use) + 8 else 0)
	end

	local function passiveRow(record: stackOf.Record, stack: stackOf.Stack, phase: Nav.PresencePhase?): Instance
		local spec = record.spec
		local bounded = ctx.config.toastParent ~= nil
		local bottom = spec.position == "bottom"
		local hug = spec.width ~= "fill"
		local contentHug = hug and spec.content ~= nil
		local extent = if contentHug then ctx.layoutSize(stack.layer) else nil
		local natural: ComposeTypes.ReadOnlyValue<Vector2>? = nil
		local level = motion.level(ctx)
		local body: Instance
		if spec.content then
			body = spec.content()
		else
			local message = spec.message
			local messageNode = ctx.text({
				Name = "Message",
				Text = parts.words(ctx, message),
				TextWrapped = true,
				LayoutOrder = 1,
				Size = D2.fromScale(1, 0),
				AutomaticSize = E.AutomaticSize.Y,
			})
			if hug then
				natural = textMeasure.natural(ctx, messageNode)
			end
			body = messageNode
			if spec.icon then
				surfaces.attach(messageNode, { Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill } })
				body = Host.Frame {
					Name = "Body",
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 0),
					AutomaticSize = E.AutomaticSize.Y,
					Host.UIListLayout {
						FillDirection = E.FillDirection.Horizontal,
						VerticalAlignment = E.VerticalAlignment.Center,
						SortOrder = E.SortOrder.LayoutOrder,
						Padding = UD.new(0, 8),
					},
					ctx.icon(spec.icon, { Name = "Icon", LayoutOrder = 0 }),
					messageNode,
				}
			end
		end
		local entered = Compose.cell(false)
		local amount, opacity = limitedSlide(phase, entered, level)
		local props: Types.CanvasGroupProps = {
			Name = "ToastRow",
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Active = false,
			Interactable = false,
			ZIndex = ROW_Z,
			AutomaticSize = if contentHug then E.AutomaticSize.XY else E.AutomaticSize.Y,
			Size = if contentHug then D2.fromOffset(0, 0) else D2.fromScale(1, 0),
			body,
		}
		props[#props + 1] = ctx.padding(12, 8)
		props[#props + 1] = ctx.corner()
		if hug then
			props[#props + 1] = Host.UISizeConstraint {
				Name = "WidthCap",
				MaxSize = function(use: ComposeTypes.Use)
					if extent then
						return V2.new(math.max(0, math.min(HUG_MAX, use(extent).X - 32)), math.huge)
					end
					local chrome = plateWidth(spec, 12, use)
					return V2.new(math.min(HUG_MAX, if natural then use(natural).X + chrome else HUG_MAX), math.huge)
				end,
			}
		end
		local row = ctx.styled(ctx.fade(props), "snackbar")
		visualTarget.bind(Compose, record.root, row)
		ctx.styled(row, "panel")
		ctx.styled(row, "floating")
		surfaces.skin(row, "panel")
		ctx.fadeTo(row, function(use: ComposeTypes.Use)
			local arrivalReady = arrival.ready(phase)
			if arrivalReady and not use(arrivalReady) then
				return 1
			end
			if spec.fade == false and level(use) == "normal" then
				return 0
			end
			return 1 - opacity(use)
		end)
		if spec.content then
			for _, node in row:GetDescendants() do
				if node:IsA("GuiObject") then
					node.Selectable = false
				end
			end
		end
		local lane = Host.Frame "ToastLane" {
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			AnchorPoint = function(use: ComposeTypes.Use)
				return V2.new(0, if bounded or bottom then 0 else 1 - amount(use))
			end,
			Position = function(use: ComposeTypes.Use)
				if bounded then
					return D2.fromOffset(0, 0)
				end
				local travel = (1 - amount(use)) * (MARGIN + use(stack.inset))
				return D2.new(0, 0, if bottom then 1 - amount(use) else 0, if bottom then travel else -travel)
			end,
			Host.UIListLayout {
				SortOrder = E.SortOrder.LayoutOrder,
				HorizontalAlignment = E.HorizontalAlignment.Center,
			},
			row,
		}
		local slot = Host.Frame "ToastSlot" {
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			LayoutOrder = record.order,
			lane,
		}
		entered:set(true)
		record.slot = slot
		Compose.cleanup(function()
			if record.slot == slot then
				record.slot = nil
			end
		end)
		slot:SetAttribute("FacetArrivalGroup", true)
		return slot
	end
	return { limitedSlide = limitedSlide, plateWidth = plateWidth, passiveRow = passiveRow }
end
