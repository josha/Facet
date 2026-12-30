--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local Overlay = require("./overlay_types")
local InputProps = require("./input_props")
local Checks = require("./overlay_parts_checks")

type ReadActions = (
	Types.Context,
	string,
	Types.Input<{ read [number]: Overlay.Action }?>?,
	number,
	ComposeTypes.Use?,
	{ string }?,
	boolean?
) -> { Overlay.Action }

local actions = {}

function actions.stackedForm(ctx: Types.Context): (ComposeTypes.Use) -> boolean
	local E = ctx.types.Enum
	local tenFoot = ctx.tenFoot()
	local gui = ctx.config.guiService
	local text: ComposeTypes.ReadOnlyValue<unknown>? = if gui and gui.GetPropertyChangedSignal
		then ctx.observe.PreferredTextSize(gui)
		else nil
	return function(use: ComposeTypes.Use): boolean
		local size = if text then use(text) else nil
		return tenFoot(use) or size == E.PreferredTextSize.Larger or size == E.PreferredTextSize.Largest
	end
end

function actions.liveAction(
	ctx: Types.Context,
	id: string,
	item: ComposeTypes.ReadOnlyValue<Overlay.Action>
): InputProps.ButtonProps
	return {
		Name = id,
		label = function(use: ComposeTypes.Use): string
			return ctx.read<<string>>(use(item).label, use)
		end,
		role = function(use: ComposeTypes.Use): Overlay.ActionRole
			return use(item).role or "default"
		end,
		appearance = function(use: ComposeTypes.Use): string?
			return if use(item).role == "default" then "emphasis" else nil
		end,
		enabled = function(use: ComposeTypes.Use): boolean
			local flag = use(item).enabled
			return if flag == nil then true else ctx.read<<boolean>>(flag, use)
		end,
		busy = function(use: ComposeTypes.Use): boolean
			local flag = use(item).busy
			return if flag == nil then false else ctx.read<<boolean>>(flag, use)
		end,
	}
end

function actions.stackedList(ctx: Types.Context, stacked: ComposeTypes.ReadOnlyValue<boolean>): UIListLayout
	local E = ctx.types.Enum
	return ctx.Host.UIListLayout {
		FillDirection = function(use: ComposeTypes.Use)
			return if use(stacked) then E.FillDirection.Vertical else E.FillDirection.Horizontal
		end,
		HorizontalFlex = function(use: ComposeTypes.Use)
			return if use(stacked) then E.UIFlexAlignment.None else E.UIFlexAlignment.Fill
		end,
		SortOrder = E.SortOrder.LayoutOrder,
		Padding = ctx.types.UDim.new(0, 8),
	}
end

function actions.group(
	ctx: Types.Context,
	UI: Checks.UIControls,
	source: Types.Input<{ read [number]: Overlay.Action }?>,
	layout: Types.Input<Overlay.ActionLayout?>?,
	offered: (ComposeTypes.Use) -> number,
	press: (Overlay.Action) -> (),
	height: number?,
	where: string?,
	max: number?,
	closes: boolean?,
	readActions: ReadActions,
	layouts: { string }
): Checks.ActionGroup
	local Compose, Host, E, D2 = ctx.Compose, ctx.Host, ctx.types.Enum, ctx.types.UDim2
	local function modeOf(use: ComposeTypes.Use?): Overlay.ActionLayout
		local mode = ctx.read<<Overlay.ActionLayout?>>(layout, use) or "automatic"
		assert(table.find(layouts, mode), "Facet actionLayout must be automatic, row or stacked")
		return mode
	end
	modeOf()
	local rowHeight = height or 44
	local dynamic = type(source) == "function" or ctx.Compose.isValue(source)
	local currentList = if dynamic
		then Compose.formula(function(use: ComposeTypes.Use): { Overlay.Action }
			return readActions(ctx, where or "Actions", source, max or math.huge, use, nil, closes)
		end)
		else nil
	local plain = if dynamic then nil else ctx.read<<{ read [number]: Overlay.Action }?>>(source)
	local staticList: { read [number]: Overlay.Action } = if type(plain) == "table" then plain else {}
	local function countOf(use: ComposeTypes.Use): number
		return if currentList then #use(currentList) else #staticList
	end
	local measured = Compose.cell(0)
	local form = actions.stackedForm(ctx)
	local stacked = Compose.formula(function(use: ComposeTypes.Use): boolean
		local mode = modeOf(use)
		if mode == "stacked" or (mode ~= "row" and (countOf(use) > 2 or form(use))) then
			return true
		end
		if ctx.read(ctx.config.controlSize, use) == "large" then
			return mode ~= "row" or use(measured) > offered(use)
		end
		return use(measured) > offered(use)
	end)
	local props: Types.FrameProps = {
		Name = "Actions",
		BackgroundTransparency = 1,
		Visible = if currentList
			then function(use: ComposeTypes.Use): boolean
				return #use(currentList) > 0
			end
			else nil,
		Size = D2.new(1, 0, 0, 0),
		AutomaticSize = E.AutomaticSize.Y,
		actions.stackedList(ctx, stacked),
	}
	local function rowSize(use: ComposeTypes.Use): UDim2
		return if use(stacked) then D2.new(1, 0, 0, rowHeight) else D2.fromOffset(0, rowHeight)
	end
	local function truncation(use: ComposeTypes.Use): Enum.TextTruncate
		return if use(stacked) then E.TextTruncate.AtEnd else E.TextTruncate.None
	end
	if currentList then
		local live = currentList
		local activeBounds: { [string]: ComposeTypes.ReadOnlyValue<Vector2> } = {}
		local revision = Compose.cell(0)
		props[#props + 1] = Compose.keyed({
			from = live,
			key = function(action: Overlay.Action): string
				return action.id
			end,
			render = function(
				item: ComposeTypes.ReadOnlyValue<Overlay.Action>,
				indexCell: ComposeTypes.ReadOnlyValue<number>,
				id: string
			): TextButton
				local initial = item:peek()
				local dialogAction: "default"? = if initial.role == "default" then "default" else nil
				local fields = actions.liveAction(ctx, id, item)
				fields.dialogAction = dialogAction
				fields.Size = rowSize
				fields.AutomaticSize = E.AutomaticSize.None
				fields.TextWrapped = false
				fields.TextTruncate = truncation
				fields.LayoutOrder = function(use: ComposeTypes.Use): number
					return if use(item).role == "cancel"
						then (if use(stacked) then #use(live) + 1 else 0)
						else use(indexCell)
				end
				fields.onActivate = function()
					press(item:peek())
				end
				local button = UI.Button(fields)
				activeBounds[id] = ctx.observe.TextBounds(button)
				revision:set(revision:peek() + 1)
				Compose.cleanup(function()
					activeBounds[id] = nil
					revision:set(revision:peek() + 1)
				end)
				return button
			end,
		})
		Compose.watch(function(use: ComposeTypes.Use)
			use(revision)
			local list = use(live)
			local widest = 0
			for _, action in list do
				local bounds = activeBounds[action.id]
				if bounds then
					widest = math.max(widest, use(bounds).X + 24)
				end
			end
			measured:set(#list * widest + math.max(0, #list - 1) * 8)
		end)
		return { frame = Host.Frame(props), stacked = stacked }
	end
	local widths: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
	for index, action in staticList do
		local dialogAction: "default"? = if action.role == "default" then "default" else nil
		local button = UI.Button {
			Name = action.id,
			label = action.label,
			role = action.role,
			appearance = if action.role == "default" then "emphasis" else nil,
			enabled = action.enabled,
			busy = action.busy,
			dialogAction = dialogAction,
			Size = rowSize,
			AutomaticSize = E.AutomaticSize.None,
			TextWrapped = false,
			TextTruncate = truncation,
			LayoutOrder = function(use: ComposeTypes.Use)
				return if action.role == "cancel" then (if use(stacked) then #staticList + 1 else 0) else index
			end,
			onActivate = function()
				press(action)
			end,
		}
		props[#props + 1] = button
		table.insert(widths, ctx.observe.TextBounds(button))
	end
	Compose.watch(function(use: ComposeTypes.Use)
		local widest = 0
		for _, bounds in widths do
			widest = math.max(widest, use(bounds).X + 24)
		end
		measured:set(#staticList * widest + math.max(0, #staticList - 1) * 8)
	end)
	return { frame = Host.Frame(props), stacked = stacked }
end

return actions
