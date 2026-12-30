--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local ControlTypes = require("./control_types")
local InputProps = require("./input_props")
local CollectionProps = require("./collection_props")
type RowEdge = CollectionTypes.RowEdge
type RowAction = CollectionTypes.RowAction

local noActions: { RowAction } = {}
local function captionBounds(ctx: Types.Context, button: TextButton): ComposeTypes.ReadOnlyValue<Vector2>
	local caption = button:FindFirstChild("Title", true)
	return if caption and caption:IsA("TextLabel")
		then ctx.observe.TextBounds(caption)
		else ctx.observe.TextBounds(button)
end

local function tray(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: CollectionProps.RowActionsSpec,
	edge: RowEdge,
	traysBuilt: ComposeTypes.ReadOnlyValue<boolean>,
	trayFilled: ComposeTypes.Value<number>,
	actionWidths: ComposeTypes.Value<{ [string]: number }>,
	actions: (string, ComposeTypes.Use?) -> { RowAction },
	bandWidth: (string, ComposeTypes.Use?) -> number,
	paintedOffset: (ComposeTypes.Use) -> number,
	armed: (RowEdge, ComposeTypes.Use) -> boolean,
	execute: (RowAction, string?) -> ()
): Frame
	local Compose, Host, read = ctx.Compose, ctx.Host, ctx.read
	local readString = ctx.read<<string>>
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local attributes: Types.Attributes = { FacetDragExclude = true }
	local nativeProps: Types.FrameProps = {
		Name = edge,
		AnchorPoint = V2.new(if edge == "leading" then 0 else 1, 0),
		Position = D2.fromScale(if edge == "leading" then 0 else 1, 0),
		Size = function(use: ComposeTypes.Use)
			local reveal = math.abs(paintedOffset(use))
			return D2.new(0, reveal, 1, 0)
		end,
		Visible = function(use: ComposeTypes.Use)
			local x = paintedOffset(use)
			return if edge == "leading" then x > 0 else x < 0
		end,
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Attributes = attributes,
		Host.UIListLayout {
			FillDirection = E.FillDirection.Horizontal,
			HorizontalAlignment = if edge == "leading" then E.HorizontalAlignment.Right else E.HorizontalAlignment.Left,
			SortOrder = E.SortOrder.LayoutOrder,
		},
		Compose.keyed({
			from = function(use: ComposeTypes.Use)
				if use(traysBuilt) then
					return actions(edge, use)
				end
				return noActions
			end,
			key = function(action: RowAction)
				return action.id
			end,
			render = function(
				current: ComposeTypes.ReadOnlyValue<RowAction>,
				index: ComposeTypes.ReadOnlyValue<number>
			)
				local iconic = current:peek().icon ~= nil
				local function words(use: ComposeTypes.Use): string
					return readString(use(current).label, use)
				end
				local function first(use: ComposeTypes.Use): boolean
					return use(index) == 1
				end
				local buttonProps: InputProps.ButtonProps = {
					Name = current:peek().id,
					LayoutOrder = function(use: ComposeTypes.Use)
						return if edge == "leading" then -use(index) else use(index)
					end,
					Size = function(use: ComposeTypes.Use)
						if armed(edge, use) and first(use) then
							return D2.fromScale(1, 1)
						end
						local width = bandWidth(edge, use)
						local stretch = if first(use) then math.max(0, math.abs(paintedOffset(use)) - width) else 0
						return D2.new(0, width / math.max(1, #actions(edge, use)) + stretch, 1, 0)
					end,
					Visible = function(use: ComposeTypes.Use)
						return not armed(edge, use) or first(use)
					end,
					AutomaticSize = E.AutomaticSize.None,
					label = if iconic then "" else words,
					name = if iconic then words else nil,
					role = current:peek().role,
					icon = current:peek().icon,
					enabled = function(use: ComposeTypes.Use)
						return read(spec.enabled, use) ~= false and read(use(current).enabled, use) ~= false
					end,
					onActivate = function()
						execute(current:peek(), edge)
					end,
				}
				local button = UI.Button(buttonProps)
				trayFilled:set(trayFilled:peek() + 1)
				button:AddTag("facet-row-action")
				local bounds = captionBounds(ctx, button)
				Compose.watch(function(use: ComposeTypes.Use)
					local size, action = use(bounds), use(current)
					local width = math.ceil(if size then size.X else 0)
						+ 32
						+ (if action.icon then ctx.controlSize(nil, "iconSize", use) + 8 else 0)
					local id = edge .. ":" .. action.id
					if actionWidths:peek()[id] ~= width then
						local widths = table.clone(actionWidths:peek())
						widths[id] = width
						actionWidths:set(widths)
					end
				end)
				return button
			end,
		}),
	}
	return Host.Frame(nativeProps)
end

local function cellActions(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: CollectionProps.RowActionsSpec,
	root: Frame,
	bottom: boolean,
	actionSize: (ComposeTypes.Use) -> number,
	measuredActionSize: ComposeTypes.Value<Vector2>,
	reveal: () -> ()
): ()
	local Compose, runtime = ctx.Compose, ctx.runtime
	local D2, V2 = ctx.types.UDim2, ctx.types.Vector2
	runtime.mountFragment(function()
		return {
			Compose.show(function(use: ComposeTypes.Use): boolean
				return actionSize(use) > 0
			end, function()
				local button = UI.Button {
					Name = "CellActions",
					icon = "more",
					label = "",
					name = "Item actions",
					appearance = if bottom then "utility" else "plain",
					shape = if bottom then "circle" else nil,
					AnchorPoint = V2.new(1, if bottom then 1 else 0.5),
					Position = D2.fromScale(1, if bottom then 1 else 0.5),
					Size = function(use)
						return D2.fromOffset(actionSize(use), actionSize(use))
					end,
					Visible = function(use)
						return actionSize(use) > 0
					end,
					enabled = spec.enabled,
					onActivate = function()
						reveal()
					end,
					ZIndex = 5,
				}
				local size, unit = ctx.observe.AbsoluteSize(button), ctx.layoutUnit(root)
				Compose.watch(function(use: ComposeTypes.Use)
					measuredActionSize:set(use(size) / use(unit))
				end)
				return button
			end),
		}
	end, root)
end

local function deletion(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	spec: CollectionProps.RowActionsSpec,
	root: Frame,
	dimensions: ComposeTypes.ReadOnlyValue<Vector2>,
	editWidth: ComposeTypes.Value<number>,
	destructive: (ComposeTypes.Use?) -> (RowAction?, RowEdge?),
	delete: (...unknown) -> ()
): ()
	local Compose, runtime, read = ctx.Compose, ctx.runtime, ctx.read
	local D2 = ctx.types.UDim2
	runtime.mountFragment(function()
		return {
			Compose.show(function(use: ComposeTypes.Use)
				return read(spec.editing, use) == true and destructive(use) ~= nil
			end, function()
				local buttonProps: InputProps.ButtonProps = {
					Name = "Delete",
					Size = function(use: ComposeTypes.Use)
						return D2.new(0, use(editWidth), 1, 0)
					end,
					ZIndex = 5,
					label = function(use: ComposeTypes.Use): string
						local action = destructive(use)
						return if action then read<<string>>(action.label, use) else "Delete"
					end,
					role = "destructive",
					onActivate = delete,
				}
				local button = UI.Button(buttonProps)
				local bounds = captionBounds(ctx, button)
				Compose.watch(function(use: ComposeTypes.Use)
					local size = use(bounds)
					editWidth:set(math.min(use(dimensions).X, math.max(72, math.ceil(if size then size.X else 0) + 32)))
				end)
				return button
			end),
		}
	end, root)
end

return { tray = tray, cellActions = cellActions, deletion = deletion }
