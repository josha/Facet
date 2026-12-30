--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local motion = require("./motion")
local reservations = require("./reservations")
local visualTarget = require("./visual_target")
local stackOf = require("./nav_toast_stack")
local rowsOf = require("./nav_toast_rows")

local ACTION_Z = 60

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	stacks: typeof(stackOf(...)),
	rows: typeof(rowsOf(...))
)
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local E, D2, V2, UD = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim
	local gui = surfaces.service("GuiService")
	local offer, dismiss, finish = stacks.offer, stacks.dismiss, stacks.finish
	local actionRows, actionTokens = stacks.actionRows, stacks.actionTokens
	return function(record: stackOf.Record, stack: stackOf.Stack, phase: Nav.PresencePhase?): Instance
		local spec, layer = record.spec, stack.layer
		local origin = ctx.observe.AbsolutePosition(layer)
		local closable = spec.closeButton ~= false
		local measure = ctx.text({
			Name = "MessageMeasure",
			Text = parts.words(ctx, spec.message),
			TextWrapped = false,
			TextTransparency = 1,
			Size = D2.fromOffset(0, 0),
			AutomaticSize = E.AutomaticSize.None,
			Visible = false,
		})
		local unit = ctx.layoutUnit(measure)
		local extent = ctx.layoutSize(layer, unit)
		local function cap(use: ComposeTypes.Use): number
			return math.max(0, math.min(ctx.metric("controls.snackbar.maxWidth", use), use(extent).X - 32))
		end
		local natural = ctx.layoutBounds(measure, unit)
		local actionWidth = Compose.cell(0)
		local function chrome(use: ComposeTypes.Use): number
			return rows.plateWidth(spec, 8, use) + (if closable then 44 + 8 else 0)
		end
		local beside = Compose.formula(function(use: ComposeTypes.Use): boolean
			return math.ceil(use(natural).X) + use(actionWidth) + 8 + chrome(use) <= cap(use)
		end)
		local message = ctx.text({
			Name = "Message",
			Text = parts.words(ctx, spec.message),
			TextWrapped = true,
			LayoutOrder = 1,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		})
		surfaces.attach(message, {
			Host.UIFlexItem {
				FlexMode = function(use: ComposeTypes.Use)
					return if use(beside) then E.UIFlexMode.Fill else E.UIFlexMode.None
				end,
			},
		})
		local action = assert(spec.action)
		local button = UI.Button "Action" {
			label = action.label,
			LayoutOrder = 2,
			onActivate = function()
				if record.state:peek() ~= "shown" then
					return
				end
				if spec.isPresented ~= nil then
					offer(record, "action", action.onActivate)
				else
					parts.call(action.onActivate, function()
						dismiss(record, "action")
					end)
				end
			end,
		}
		local buttonSize = ctx.layoutSize(button, unit)
		Compose.watch(function(use: ComposeTypes.Use)
			actionWidth:set(use(buttonSize).X)
		end)
		local bodyProps: Types.FrameNativeProps = {
			Name = "Body",
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			Size = D2.new(0, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
			Host.UIListLayout {
				FillDirection = function(use: ComposeTypes.Use)
					return if use(beside) then E.FillDirection.Horizontal else E.FillDirection.Vertical
				end,
				HorizontalAlignment = E.HorizontalAlignment.Right,
				VerticalAlignment = E.VerticalAlignment.Center,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = UD.new(0, 8),
			},
			message,
			measure,
			button,
		}
		local rowProps: Types.CanvasGroupProps = {
			Name = "Snack",
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = ACTION_Z,
			AnchorPoint = V2.new(0.5, 1),
			AutomaticSize = E.AutomaticSize.Y,
			Size = function(use: ComposeTypes.Use)
				return D2.fromOffset(cap(use), 0)
			end,
			ctx.padding(8, 8),
			ctx.corner(),
			Host.UIListLayout {
				FillDirection = E.FillDirection.Horizontal,
				VerticalAlignment = E.VerticalAlignment.Center,
				SortOrder = E.SortOrder.LayoutOrder,
				Padding = UD.new(0, 8),
			},
			Host.Frame(bodyProps),
		}
		if spec.icon then
			rowProps[#rowProps + 1] = ctx.icon(spec.icon, { Name = "Icon", LayoutOrder = 0 })
		end
		if closable then
			rowProps[#rowProps + 1] = UI.Button "Close" {
				name = "Close",
				icon = "close",
				LayoutOrder = 3,
				Size = D2.fromOffset(44, 44),
				AutomaticSize = E.AutomaticSize.None,
				onActivate = function()
					finish(record, "close")
				end,
			}
		end
		local row = ctx.styled(ctx.fade(rowProps), "snackbar")
		ctx.styled(row, "panel")
		ctx.styled(row, "floating")
		surfaces.skin(row, "panel")
		local level = motion.level(ctx)
		local shown = Compose.cell(false)
		local amount, opacity = rows.limitedSlide(phase, shown, level)
		ctx.fadeTo(row, function(use: ComposeTypes.Use)
			return 1 - opacity(use)
		end)
		local measured = ctx.observe.AbsoluteSize(row)
		runtime.decorate(row, {
			AnchorPoint = function(use: ComposeTypes.Use)
				return V2.new(0.5, amount(use))
			end,
			Position = function(use: ComposeTypes.Use)
				local travel = (1 - amount(use)) * (16 + use(stack.inset))
				return D2.new(0.5, 0, 1, -16 - use(stack.inset) + travel)
			end,
			Interactable = function(use: ComposeTypes.Use)
				return not (phase and use(phase.exiting))
			end,
		})
		local state = ctx.observe.GuiState(row)
		Compose.watch(function(use: ComposeTypes.Use)
			record.hovered = use(state) == E.GuiState.Hover
		end)
		record.row = row
		visualTarget.bind(Compose, record.root, row)
		actionRows[row] = true
		actionTokens[row] = true
		local at = ctx.observe.AbsolutePosition(row)
		Compose.watch(function(use: ComposeTypes.Use)
			local box = use(measured)
			local offset = use(origin)
			use(extent)
			if box.Y > 0 then
				reservations.set(layer, row, "bottom", use(at).Y - offset.Y, box.Y)
			end
		end)
		Compose.cleanup(function()
			stacks.restoreSelection(row)
			reservations.clear(layer, row)
			actionRows[row] = nil
			if record.row == row then
				record.row = nil
			end
		end)
		local selection: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui and gui.GetPropertyChangedSignal
			then ctx.selection.observe()
			else Compose.cell<<GuiObject?>>(nil)
		ctx.action(row, "ToastCancel", { E.KeyCode.ButtonB, E.KeyCode.Escape }, function(use: ComposeTypes.Use)
			local selected = use(selection)
			return selected ~= nil and surfaces.within(selected, row)
		end, function()
			local back = stacks.selection.returnTo
			finish(record, "cancel")
			if gui and back and back.Parent and ctx.selection.get() ~= back then
				ctx.selection.set(back)
			end
		end, { priority = 2500 })
		local raiser = stacks.selection.returnTo
		local target = surfaces.firstSelectable(row)
		if raiser and target and typeof(raiser.NextSelectionDown) ~= "Instance" then
			raiser.NextSelectionDown = target
			local function unlink()
				if raiser.NextSelectionDown == target then
					runtime.host.render.setProperty(raiser, "NextSelectionDown", nil)
				end
			end
			Compose.watch(function(use: ComposeTypes.Use)
				local selected = use(selection)
				if selected ~= nil and selected ~= raiser and not surfaces.within(selected, row) then
					unlink()
				end
			end)
			Compose.cleanup(unlink)
		end
		local parent = ctx.observe.Parent(row)
		Compose.watch(function(use: ComposeTypes.Use)
			if use(parent) then
				shown:set(true)
			end
		end)
		return row
	end
end
