--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ThemeTypes = require("./theme_types")
local Overlay = require("./overlay_types")
local Placement = require("./overlay_placement")
local layoutKit = require("./layout_kit")
local measuredScroll = require("./measured_scroll")
local scrollLock = require("./scroll_lock")
local selectionKeys = require("./selection_keys")
local freeze = require("./freeze")
local InputProps = require("./input_props")
local decoration = require("./native_decoration")

type ButtonFactory = Types.Constructor<InputProps.ButtonPropsInput, TextButton>
type UIControls = { Button: ButtonFactory }
type BackPlace = {
	AnchorPoint: Vector2?,
	Position: UDim2?,
	Size: UDim2?,
	LayoutOrder: number?,
	Visible: Types.ValueBoolean?,
}

local parts = {}

local WIDTHS: { [string]: string } = freeze({
	automatic = "controls.alert.maxWidth",
	narrow = "controls.popup.panelWidth",
	wide = "controls.dialog.wideWidth",
})
parts.WIDTHS = WIDTHS

local MEDIA_KEYS = table.freeze({ "aspectRatio", "background", "height", "image", "scaleMode" })
local HERO_KEYS = table.freeze({ "aspectRatio", "background", "content", "height", "image", "scaleMode", "sticky" })
local ACTION_KEYS = table.freeze({ "busy", "enabled", "id", "label", "onActivate", "role" })
local DIALOG_ACTION_KEYS = table.freeze({ "busy", "enabled", "id", "keepOpen", "label", "onActivate", "role" })
local SCALE_MODES: { [string]: boolean } = freeze({ fit = true, crop = true, stretch = true })
local ROLES: { [string]: boolean } = freeze({ default = true, cancel = true, destructive = true })

function parts.instance(value: unknown): boolean
	if typeof(value) == "Instance" then
		return true
	end
	return type(value) == "table" and type((value :: { [string]: unknown }).IsA) == "function"
end

function parts.readable(ctx: Types.Context, value: unknown): boolean
	return type(value) == "function" or ctx.Compose.isValue(value)
end

function parts.bound(ctx: Types.Context, value: unknown, kind: string): boolean
	return type(value) == kind or parts.readable(ctx, value)
end

function parts.child(ctx: Types.Context, value: ComposeTypes.Child): ComposeTypes.Child
	if not ctx.Compose.isValue(value) then
		return value
	end
	return layoutKit.of(ctx).reactiveChild(value :: Types.Input<Instance?>)
end

function parts.hosted(ctx: Types.Context, name: string, value: ComposeTypes.Child): Instance
	local E = ctx.types.Enum
	local raw = parts.child(ctx, value)
	return if typeof(raw) == "Instance"
		then raw
		else ctx.Host.Frame(name)({
			BackgroundTransparency = 1,
			Size = ctx.types.UDim2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			ctx.Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
			raw,
		})
end

function parts.words(ctx: Types.Context, source: Types.Input<string?>?): (ComposeTypes.Use) -> string
	return function(use: ComposeTypes.Use): string
		return ctx.read<<string?>>(source, use) or ""
	end
end

function parts.writableCell(value: Types.ValueBoolean): ComposeTypes.Value<boolean>?
	local raw: unknown = value
	if type(raw) == "table" then
		local meta: unknown = getmetatable(raw)
		if type(meta) == "table" then
			for key in next, meta do
				if key == "refresh" then
					return nil
				end
			end
		end
		local cell = value :: ComposeTypes.Value<boolean>
		if type(cell.set) == "function" then
			return cell
		end
	end
	return nil
end

function parts.failed(
	ctx: Types.Context,
	root: Frame,
	control: string,
	dismiss: () -> ()
): (failure: unknown) -> Instance
	return function(failure: unknown): Instance
		root:SetAttribute("FacetError", tostring(failure))
		dismiss()
		if ctx.config.onError then
			ctx.config.onError(failure)
		elseif task and task.spawn then
			task.spawn(
				error,
				`Facet {control} did not open because its content failed to build: {tostring(failure)}`,
				0
			)
		end
		return ctx.Host.Folder("Failed" .. control)({})
	end
end

function parts.known(where: string, value: { [string]: unknown }, keys: { string }, label: string)
	for key in value do
		if type(key) ~= "string" or not table.find(keys, key) then
			error(`Facet {where}: unknown {label} option '{tostring(key)}'`, 0)
		end
	end
end

local function positive(value: unknown): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

local function checkShape(where: string, media: { [string]: unknown }, name: string)
	local ratio, height = media.aspectRatio, media.height
	if (ratio == nil) == (height == nil) then
		error(`Facet {where}: {name} takes exactly one of aspectRatio or height`, 0)
	end
	if ratio ~= nil and not positive(ratio) then
		error(`Facet {where}: {name}.aspectRatio must be a positive finite number`, 0)
	end
	if height ~= nil and not positive(height) and not (type(height) == "string" and height ~= "") then
		error(`Facet {where}: {name}.height must be positive finite pixels or a theme metric name`, 0)
	end
	if media.scaleMode ~= nil and (type(media.scaleMode) ~= "string" or not SCALE_MODES[media.scaleMode]) then
		error(`Facet {where}: {name}.scaleMode must be fit, crop or stretch`, 0)
	end
end

function parts.checkMedia(where: string, media: unknown)
	if media == nil then
		return
	end
	if type(media) ~= "table" then
		error(`Facet {where}: media must be a table with image and aspectRatio or height`, 0)
	end
	local fields = media :: { [string]: unknown }
	parts.known(where, fields, MEDIA_KEYS, "media")
	if type(fields.image) ~= "string" or fields.image == "" then
		error(`Facet {where}: media.image must be an image source string`, 0)
	end
	checkShape(where, fields, "media")
end

function parts.checkHero(where: string, hero: unknown)
	if hero == nil then
		return
	end
	if type(hero) ~= "table" then
		error(`Facet {where}: hero must be a table with image or content`, 0)
	end
	local fields = hero :: { [string]: unknown }
	parts.known(where, fields, HERO_KEYS, "hero")
	if (fields.image == nil) == (fields.content == nil) then
		error(`Facet {where}: hero takes exactly one of image or content`, 0)
	end
	if fields.image ~= nil and (type(fields.image) ~= "string" or fields.image == "") then
		error(`Facet {where}: hero.image must be an image source string`, 0)
	end
	if fields.content ~= nil then
		if not parts.instance(fields.content) and type(fields.content) ~= "function" then
			error(`Facet {where}: hero.content must be an Instance or a content factory`, 0)
		end
		if fields.scaleMode ~= nil then
			error(`Facet {where}: hero.scaleMode applies to an image only`, 0)
		end
	end
	if fields.sticky ~= nil and type(fields.sticky) ~= "boolean" then
		error(`Facet {where}: hero.sticky must be a boolean`, 0)
	end
	checkShape(where, fields, "hero")
end

local SCRIM_MODES: { [string]: boolean } = freeze({ dark = true, light = true, none = true })

function parts.checkScrim(where: string, value: unknown)
	if value == nil or type(value) == "boolean" then
		return
	end
	if type(value) == "string" and SCRIM_MODES[value] then
		return
	end
	error(`Facet {where}: scrim must be a boolean, "dark", "light" or "none"`, 0)
end

function parts.scrimTransparency(value: unknown): number?
	if value == false or value == "none" then
		return 1
	end
	if value == "dark" then
		return 0.35
	end
	return nil
end

local function checkActionList(
	ctx: Types.Context,
	where: string,
	actions: unknown,
	max: number,
	reserved: { string }?,
	closes: boolean?
): number
	if actions == nil then
		return 0
	end
	local list = if type(actions) == "table" then actions :: { unknown } else nil
	if list == nil or #list > max then
		error(`Facet {where}: actions must be a list of at most {max} actions`, 0)
	end
	local seen: { [string]: boolean } = {}
	local defaults, cancels = 0, 0
	for _, entry in list do
		if type(entry) ~= "table" then
			error(`Facet {where}: each action must be a table with id, label and onActivate`, 0)
		end
		local action = entry :: { [string]: unknown }
		parts.known(where, action, if closes then DIALOG_ACTION_KEYS else ACTION_KEYS, "action")
		if action.keepOpen ~= nil and type(action.keepOpen) ~= "boolean" then
			error(`Facet {where}: action keepOpen must be a boolean`, 0)
		end
		local id = action.id
		if type(id) ~= "string" or id == "" or seen[id] or string.find(id, "/", 1, true) then
			error(`Facet {where}: every action needs a unique string id without '/'`, 0)
		end
		if reserved and table.find(reserved, id) then
			error(`Facet {where}: action id '{id}' is reserved for a built-in button`, 0)
		end
		seen[id] = true
		if not parts.bound(ctx, action.label, "string") then
			error(`Facet {where}: action '{id}' needs a string label or a bound one`, 0)
		end
		for _, key in { "enabled", "busy" } do
			if action[key] ~= nil and not parts.bound(ctx, action[key], "boolean") then
				error(`Facet {where}: action '{id}' {key} must be a boolean or a bound one`, 0)
			end
		end
		if action.role ~= nil and (type(action.role) ~= "string" or not ROLES[action.role]) then
			error(`Facet {where}: action '{id}' role must be default, cancel or destructive`, 0)
		end
		if action.role == "default" then
			defaults += 1
		elseif action.role == "cancel" then
			cancels += 1
		end
		if type(action.onActivate) ~= "function" then
			error(`Facet {where}: action '{id}' needs an onActivate function`, 0)
		end
	end
	if defaults > 1 or cancels > 1 then
		error(`Facet {where}: only one action may take each of role default and role cancel`, 0)
	end
	return #list
end

function parts.checkActions(
	ctx: Types.Context,
	where: string,
	actions: unknown,
	max: number,
	reserved: { string }?,
	closes: boolean?
): number
	if actions == nil then
		return 0
	end
	local current: unknown = if parts.readable(ctx, actions) then ctx.read(actions :: Types.Input<unknown>) else actions
	return checkActionList(ctx, where, current, max, reserved, closes)
end

function parts.readActions(
	ctx: Types.Context,
	where: string,
	actions: Types.Input<{ read [number]: Overlay.Action }?>?,
	max: number,
	use: ComposeTypes.Use?,
	reserved: { string }?,
	closes: boolean?
): { Overlay.Action }
	if actions == nil then
		return {}
	end
	local current = ctx.read<<{ read [number]: Overlay.Action }?>>(actions, use)
	if current == nil then
		return {}
	end
	checkActionList(ctx, where, current, max, reserved, closes)
	local copy: { Overlay.Action } = {}
	for i = 1, #current do
		copy[i] = current[i]
	end
	return copy
end

function parts.findCancel(actions: { read [number]: Overlay.Action }): Overlay.Action?
	for _, action in actions do
		if action.role == "cancel" then
			return action
		end
	end
	return nil
end

function parts.closeTarget(ctx: Types.Context): (ComposeTypes.Use) -> UDim2
	return function(use: ComposeTypes.Use): UDim2
		local side = math.max(44, ctx.metric("targetSizes.minimum", use))
		return ctx.types.UDim2.fromOffset(side, side)
	end
end

function parts.closeRow(ctx: Types.Context): (ComposeTypes.Use) -> UDim2
	return function(use: ComposeTypes.Use): UDim2
		return ctx.types.UDim2.new(1, 0, 0, math.max(44, ctx.metric("targetSizes.minimum", use)))
	end
end

function parts.usable(ctx: Types.Context, action: Overlay.Action?, use: ComposeTypes.Use?): boolean
	return action ~= nil and ctx.read(action.enabled, use) ~= false and ctx.read(action.busy, use) ~= true
end

export type Candidate = { id: string, role: string?, usable: boolean, default: boolean? }

function parts.initialAction(candidates: { Candidate }): string?
	local cancel: string?, first: string? = nil, nil
	for _, candidate in candidates do
		if candidate.usable and candidate.role ~= "destructive" then
			if candidate.default or candidate.role == "default" then
				return candidate.id
			end
			if candidate.role == "cancel" and cancel == nil then
				cancel = candidate.id
			end
			first = first or candidate.id
		end
	end
	return cancel or first
end

function parts.call<A...>(fn: (A...) -> (), settle: (() -> ())?, ...: A...)
	local ok: boolean, failure: unknown = pcall(fn, ...)
	if settle then
		settle()
	end
	if not ok then
		error(failure, 0)
	end
end

function parts.width(ctx: Types.Context, preset: Types.Input<Overlay.WidthPreset?>?, use: ComposeTypes.Use?): number
	local chosen = ctx.read<<Overlay.WidthPreset?>>(preset, use) or "automatic"
	local key = parts.WIDTHS[chosen]
	assert(key, `Facet width must be automatic, narrow or wide, not {tostring(chosen)}`)
	return ctx.metric(key, use)
end

function parts.checkPreset(ctx: Types.Context, where: string, key: string, value: unknown, names: { string })
	if value ~= nil and not parts.readable(ctx, value) and not table.find(names, value :: string) then
		error(`Facet {where}: {key} must be {table.concat(names, ", ")} or a readable of one`, 0)
	end
end

parts.WIDTH_PRESETS = freeze({ "automatic", "narrow", "wide" })
parts.ACTION_LAYOUTS = freeze({ "automatic", "row", "stacked" })

local function length(ctx: Types.Context, value: number | string, use: ComposeTypes.Use?): number
	return if type(value) == "number" then value else ctx.metric(value, use)
end

function parts.media(ctx: Types.Context, media: Overlay.Media | Overlay.Hero, name: string?): Frame
	local Host, E, D2 = ctx.Host, ctx.types.Enum, ctx.types.UDim2
	local height = media.height
	local props: Types.FrameProps = {
		Name = name or "Media",
		BorderSizePixel = 0,
		BackgroundTransparency = if media.background then 0 else 1,
		BackgroundColor3 = media.background,
		Size = if height
			then function(use: ComposeTypes.Use)
				return D2.new(1, 0, 0, length(ctx, height, use))
			end
			elseif media.aspectRatio then D2.new(1, 0, 0, 100000)
			else D2.fromScale(1, 0),
	}
	if media.image then
		props[#props + 1] = Host.ImageLabel "Image" {
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 1),
			Image = media.image,
			ScaleType = if media.scaleMode == "crop"
				then E.ScaleType.Crop
				elseif media.scaleMode == "stretch" then E.ScaleType.Stretch
				else E.ScaleType.Fit,
		}
	end
	local ratio = media.aspectRatio
	if ratio and not height then
		props[#props + 1] = Host.UIAspectRatioConstraint { AspectRatio = ratio, DominantAxis = E.DominantAxis.Width }
	end
	return Host.Frame(props)
end

export type ActionGroup = { frame: Frame, stacked: ComposeTypes.ReadOnlyValue<boolean> }

function parts.stackedForm(ctx: Types.Context): (ComposeTypes.Use) -> boolean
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

function parts.liveAction(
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

function parts.stackedList(ctx: Types.Context, stacked: ComposeTypes.ReadOnlyValue<boolean>): UIListLayout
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

function parts.actions(
	ctx: Types.Context,
	UI: UIControls,
	actions: Types.Input<{ read [number]: Overlay.Action }?>,
	layout: Types.Input<Overlay.ActionLayout?>?,
	offered: (ComposeTypes.Use) -> number,
	press: (Overlay.Action) -> (),
	height: number?,
	where: string?,
	max: number?,
	closes: boolean?
): ActionGroup
	local Compose, Host, E, D2 = ctx.Compose, ctx.Host, ctx.types.Enum, ctx.types.UDim2
	local function modeOf(use: ComposeTypes.Use?): Overlay.ActionLayout
		local mode = ctx.read<<Overlay.ActionLayout?>>(layout, use) or "automatic"
		assert(table.find(parts.ACTION_LAYOUTS, mode), "Facet actionLayout must be automatic, row or stacked")
		return mode
	end
	modeOf()
	local rowHeight = height or 44
	local dynamic = parts.readable(ctx, actions)
	local currentList = if dynamic
		then Compose.formula(function(use: ComposeTypes.Use): { Overlay.Action }
			return parts.readActions(ctx, where or "Actions", actions, max or math.huge, use, nil, closes)
		end)
		else nil
	local staticList: { read [number]: Overlay.Action } = if not dynamic and type(actions) == "table"
		then actions :: { read [number]: Overlay.Action }
		else {}
	local function countOf(use: ComposeTypes.Use): number
		return if currentList then #use(currentList) else #staticList
	end
	local measured = Compose.cell(0)
	local form = parts.stackedForm(ctx)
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
		parts.stackedList(ctx, stacked),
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
				local fields = parts.liveAction(ctx, id, item)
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

export type Room = {
	frame: ScrollingFrame,
	pinned: ComposeTypes.ReadOnlyValue<number>,
	tight: ComposeTypes.ReadOnlyValue<boolean>,
	bodyHeight: ComposeTypes.ReadOnlyValue<number>,
	overflowing: ComposeTypes.ReadOnlyValue<boolean>,
}

function parts.room(
	ctx: Types.Context,
	regions: { GuiObject },
	body: ScrollingFrame?,
	natural: (ComposeTypes.Use) -> number,
	maximum: (ComposeTypes.Use) -> number,
	fill: boolean | ComposeTypes.ReadOnlyValue<boolean>,
	unit: ComposeTypes.ReadOnlyValue<number>?,
	insets: { padding: UIPadding, verticalInset: (ComposeTypes.Use) -> number }?
): Room
	local Compose, Host, E, D2 = ctx.Compose, ctx.Host, ctx.types.Enum, ctx.types.UDim2
	local gap = 8
	local function filling(use: ComposeTypes.Use): boolean
		return if type(fill) == "boolean" then fill else use(fill)
	end
	local sizes: { { size: ComposeTypes.ReadOnlyValue<Vector2>?, visible: ComposeTypes.ReadOnlyValue<boolean> } } = {}
	for _, region in regions do
		table.insert(sizes, {
			size = if region ~= body then ctx.layoutSize(region, unit) else nil,
			visible = ctx.observe.Visible(region),
		})
	end
	local pinned = Compose.formula(function(use: ComposeTypes.Use): number
		local total, count = 0, 0
		for _, region in sizes do
			if use(region.visible) then
				count += 1
				if region.size then
					total += use(region.size).Y
				end
			end
		end
		return total + math.max(0, count - 1) * gap
	end)
	local tight = Compose.formula(function(use: ComposeTypes.Use): boolean
		local limit = maximum(use)
		if limit <= 0 then
			return false
		end
		local minimum = if body then math.min(44, natural(use)) else 0
		return use(pinned) + minimum > limit + 0.5
	end)
	local bodyHeight = Compose.formula(function(use: ComposeTypes.Use): number
		local content = natural(use)
		if use(tight) then
			return content
		end
		local room = math.max(0, maximum(use) - use(pinned))
		return if filling(use) then room else math.min(content, room)
	end)
	local overflowing = Compose.formula(function(use: ComposeTypes.Use): boolean
		return not use(tight) and natural(use) > use(bodyHeight) + 1
	end)
	if body then
		ctx.runtime.decorate(body, {
			Size = function(use: ComposeTypes.Use)
				return D2.new(1, 0, 0, use(bodyHeight))
			end,
			ScrollingEnabled = function(use: ComposeTypes.Use)
				return not use(tight)
			end,
		})
	end
	local layout = Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder, Padding = ctx.types.UDim.new(0, gap) }
	local props: Types.ScrollingFrameProps = {
		Name = "Room",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollingDirection = E.ScrollingDirection.Y,
		CanvasSize = D2.fromOffset(0, 0),
		AutomaticCanvasSize = E.AutomaticSize.Y,
		ScrollingEnabled = tight,
		AutomaticSize = function(use: ComposeTypes.Use)
			return if filling(use) or use(tight) then E.AutomaticSize.None else E.AutomaticSize.Y
		end,
		Size = function(use: ComposeTypes.Use)
			if filling(use) or use(tight) then
				return D2.new(1, 0, 0, maximum(use) + (if insets then insets.verticalInset(use) else 0))
			end
			return D2.new(1, 0, 0, 0)
		end,
	}
	for index, region in regions do
		ctx.runtime.decorate(region, { LayoutOrder = index })
	end
	if insets then
		props[#props + 1] = Host.Frame "Regions" {
			BackgroundTransparency = 1,
			Size = D2.new(1, 0, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
			layout,
			insets.padding,
			table.unpack(regions),
		}
	else
		props[#props + 1] = layout
		for _, region in regions do
			props[#props + 1] = region
		end
	end
	props.Selectable = false
	props.SelectionGroup = false
	local frame = Host.ScrollingFrame(props)
	scrollLock.own(frame, ctx)
	parts.reach(ctx, frame, tight, if insets then insets.padding else nil, unit)
	return { frame = frame, pinned = pinned, tight = tight, bodyHeight = bodyHeight, overflowing = overflowing }
end

function parts.usableWithin(node: Instance, region: Instance): boolean
	local at: Instance? = node
	while at and at ~= region do
		if at:IsA("GuiObject") and (not at.Visible or not at.Interactable) then
			return false
		end
		at = at.Parent
	end
	return at == region
end

function parts.reach(
	ctx: Types.Context,
	scroller: ScrollingFrame,
	active: ComposeTypes.ReadOnlyValue<boolean>,
	padding: UIPadding?,
	unit: ComposeTypes.ReadOnlyValue<number>?
)
	local Compose, V2 = ctx.Compose, ctx.types.Vector2
	local gui = ctx.config.guiService
	local frames = ctx.runtime.host.frames
	if gui == nil or ctx.config.userInputService == nil or frames == nil then
		return
	end
	local function nearest(from: GuiObject, direction: number): GuiObject?
		local top, bottom = from.AbsolutePosition.Y, from.AbsolutePosition.Y + from.AbsoluteSize.Y
		local middle = from.AbsolutePosition.X + from.AbsoluteSize.X / 2
		local best: GuiObject?, bestGap, bestSide = nil, math.huge, math.huge
		for _, node in scroller:GetDescendants() do
			if
				node:IsA("GuiObject")
				and node ~= from
				and node.Selectable
				and not node:IsA("ScrollingFrame")
				and not from:IsDescendantOf(node)
				and node.AbsoluteSize.X > 0
				and node.AbsoluteSize.Y > 0
				and parts.usableWithin(node, scroller)
			then
				local at, size = node.AbsolutePosition, node.AbsoluteSize
				local gap = if direction > 0 then at.Y - bottom else top - (at.Y + size.Y)
				local beyond = if direction > 0 then at.Y > top + 1 else at.Y + size.Y < bottom - 1
				if beyond and gap >= -size.Y / 2 then
					local side = math.abs(at.X + size.X / 2 - middle)
					if gap < bestGap - 0.5 or (math.abs(gap - bestGap) <= 0.5 and side < bestSide) then
						best, bestGap, bestSide = node, gap, side
					end
				end
			end
		end
		return best
	end
	local function reveal(node: GuiObject)
		local window = scroller.AbsolutePosition.Y
		local height = scroller.AbsoluteWindowSize.Y
		local at, size = node.AbsolutePosition.Y, node.AbsoluteSize.Y
		local canvas = scroller.CanvasPosition
		local limit = math.max(0, scroller.AbsoluteCanvasSize.Y - height)
		local top, bottom = window, window + height
		if padding then
			local spare = math.max(0, (height - size) / 2)
			local scale = if unit then unit:peek() else 1
			top += math.min(spare, padding.PaddingTop.Offset * scale)
			bottom -= math.min(spare, padding.PaddingBottom.Offset * scale)
		end
		local shift = 0
		if at + size > bottom then
			shift = at + size - bottom
		elseif at < top then
			shift = at - top
		end
		scroller.CanvasPosition = V2.new(canvas.X, math.clamp(canvas.Y + shift, 0, limit))
	end
	local pending: (() -> ())? = nil
	local function cancel()
		local stop = pending
		pending = nil
		if stop then
			stop()
		end
	end
	Compose.cleanup(cancel)
	local settled: GuiObject? = nil
	local tracking: (() -> ())? = nil
	local function untrack()
		local stop = tracking
		tracking = nil
		settled = nil
		if stop then
			stop()
		end
	end
	Compose.watch(function(use: ComposeTypes.Use)
		if not use(active) then
			untrack()
		elseif tracking == nil then
			local window, canvas = V2.zero, V2.zero
			tracking = frames.onFrame(function()
				local selected = ctx.selection.get()
				local resized = window ~= scroller.AbsoluteWindowSize or canvas ~= scroller.AbsoluteCanvasSize
				if selected and selected:IsDescendantOf(scroller) and (selected ~= settled or resized) then
					reveal(selected)
				end
				window, canvas = scroller.AbsoluteWindowSize, scroller.AbsoluteCanvasSize
				settled = selected
			end)
		end
	end)
	Compose.cleanup(untrack)
	local directions: { [string]: number } = { Down = 1, DPadDown = 1, Up = -1, DPadUp = -1 }
	local codes: { [string]: boolean } = { Down = true, DPadDown = true, Up = true, DPadUp = true }
	local function began(code: Enum.KeyCode, _event: InputObject): ()
		local direction = directions[code.Name]
		local from = ctx.selection.get()
		if
			direction == nil
			or from == nil
			or from ~= settled
			or not active:peek()
			or not from:IsDescendantOf(scroller)
		then
			return
		end
		cancel()
		local waited = 0
		pending = frames.onFrame(function()
			waited += 1
			if waited < 6 then
				return
			end
			cancel()
			if ctx.selection.get() ~= from or from.Parent == nil or not active:peek() then
				return
			end
			local target = nearest(from, direction)
			if target then
				reveal(target)
				ctx.selection.set(target)
			end
		end)
	end
	Compose.cleanup(selectionKeys.subscribe(ctx, { codes = codes, began = began }))
end

function parts.back(
	ctx: Types.Context,
	UI: UIControls,
	label: Types.Input<string>?,
	onActivate: () -> (),
	place: BackPlace?
): TextButton
	local at: BackPlace = place or {}
	local props: InputProps.ButtonProps = {
		Name = "Back",
		label = label or "Back",
		icon = "chevron.leading",
		appearance = "utility",
		onActivate = function(_input: InputObject?, _clicks: number?)
			onActivate()
		end,
		AnchorPoint = at.AnchorPoint,
		Position = at.Position,
		Size = at.Size,
		LayoutOrder = at.LayoutOrder,
		Visible = at.Visible,
	}
	local button = UI.Button(props)
	local row = button:FindFirstChildWhichIsA("UIListLayout", true)
	if row then
		ctx.runtime.decorate(row, {
			HorizontalAlignment = ctx.types.Enum.HorizontalAlignment.Left,
			Padding = function(use: ComposeTypes.Use)
				return ctx.types.UDim.new(0, ctx.metric("space.xs", use) / 2)
			end,
		})
	end
	return button
end

function parts.tailSize(ctx: Types.Context, use: ComposeTypes.Use?): number
	return ctx.metric("space.m", use)
end

local function tailArt(ctx: Types.Context, use: ComposeTypes.Use?): ThemeTypes.SkinLayer?
	local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
	local recipe = package and package.chrome and package.chrome.panelTail
	return if recipe and recipe.kind == "fill" then recipe else nil
end

function parts.tailWidth(ctx: Types.Context, use: ComposeTypes.Use?): number
	local art = tailArt(ctx, use)
	return if art and type(art.size) == "table" then art.size.w else parts.tailSize(ctx, use) * math.sqrt(2)
end

function parts.tailDepth(ctx: Types.Context, use: ComposeTypes.Use?): number
	local art = tailArt(ctx, use)
	return if art then art.overhang or 0 else parts.tailWidth(ctx, use) / 2
end

function parts.tailPoint(ctx: Types.Context, placed: Placement.Placement): (Vector2?, string)
	if placed.tailSuppressed or placed.tailX == nil or placed.tailY == nil then
		return nil, placed.edge
	end
	return ctx.types.Vector2.new(placed.tailX, placed.tailY), placed.edge
end

function parts.facing(ctx: Types.Context, edge: string, x: number, y: number, box: Vector2): Vector2
	local V2 = ctx.types.Vector2
	return if edge == "bottom"
		then V2.new(math.clamp(x, 0, box.X), 0)
		elseif edge == "top" then V2.new(math.clamp(x, 0, box.X), box.Y)
		elseif edge == "right" then V2.new(0, math.clamp(y, 0, box.Y))
		else V2.new(box.X, math.clamp(y, 0, box.Y))
end

export type TailPanel = {
	node: GuiObject,
	scale: (ComposeTypes.Use) -> number,
	corner: (ComposeTypes.Use) -> Vector2,
	size: ComposeTypes.ReadOnlyValue<Vector2>,
	radius: (ComposeTypes.Use) -> number,
	role: string,
}

local ARC = 0.5523

local function outlinePoints(
	w: number,
	h: number,
	r: number,
	edge: string?,
	t: number,
	d: number,
	tailOnly: boolean?
): { { x: number, y: number, inX: number, inY: number, outX: number, outY: number } }
	local out = {}
	local function add(x: number, y: number, inX: number?, inY: number?, outX: number?, outY: number?)
		table.insert(out, { x = x, y = y, inX = inX or 0, inY = inY or 0, outX = outX or 0, outY = outY or 0 })
	end
	local k = ARC * r
	local tailStart = 0
	local function tail(side: string, a: number, b: number, c: number, e: number, f: number, g: number)
		if edge == side then
			tailStart = #out + 1
			add(a, b)
			add(c, e)
			add(f, g)
		end
	end
	add(r, 0, -k, 0, 0, 0)
	tail("bottom", t - d, 0, t, -d, t + d, 0)
	add(w - r, 0, 0, 0, k, 0)
	add(w, r, 0, -k, 0, 0)
	tail("left", w, t - d, w + d, t, w, t + d)
	add(w, h - r, 0, 0, 0, k)
	add(w - r, h, k, 0, 0, 0)
	tail("top", t + d, h, t, h + d, t - d, h)
	add(r, h, 0, 0, -k, 0)
	add(0, h - r, 0, k, 0, 0)
	tail("right", 0, t + d, -d, t, 0, t - d)
	add(0, r, 0, 0, 0, -k)
	if tailOnly then
		return if tailStart > 0 then { out[tailStart], out[tailStart + 1], out[tailStart + 2] } else {}
	end
	return out
end
parts.outlinePoints = outlinePoints

function parts.tail(
	ctx: Types.Context,
	name: string,
	at: (ComposeTypes.Use) -> (Vector2?, string),
	amount: (ComposeTypes.Use) -> number,
	z: (ComposeTypes.Use) -> number,
	panel: TailPanel
): { Frame }
	local Compose, Host, D2, V2 = ctx.Compose, ctx.Host, ctx.types.UDim2, ctx.types.Vector2
	local anchor = ctx.observe.AnchorPoint(panel.node)
	local plated = panel.role == "floating" or panel.role == "panel"
	local function art(use: ComposeTypes.Use): ThemeTypes.SkinLayer?
		return if plated then tailArt(ctx, use) else nil
	end
	local function skinned(use: ComposeTypes.Use): boolean
		local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use)
		local recipe = package and package.chrome and package.chrome.panel
		return plated and recipe ~= nil and recipe.kind ~= "native" and recipe.kind ~= "none"
	end
	local function geometry(use: ComposeTypes.Use): (Vector2?, string, number, number, number)
		local box = use(panel.size)
		local point, edge = at(use)
		local r = math.min(panel.radius(use), box.X / 2, box.Y / 2)
		local d = (if art(use) then parts.tailWidth(ctx, use) else parts.tailSize(ctx, use) * math.sqrt(2)) / 2
		if point == nil then
			return nil, edge, r, d, 0
		end
		local corner = panel.corner(use)
		local across = edge == "left" or edge == "right"
		local along = if across then box.Y else box.X
		local t = if across then point.Y - corner.Y else point.X - corner.X
		local recipe = art(use)
		local clearance = if recipe then math.max(r, recipe.margin or 0) else r
		d = math.min(d, math.max(0, along / 2 - clearance))
		local reach = if recipe then clearance + d else r + d + math.min(d, math.max(0, along / 2 - r - d))
		t = math.clamp(t, reach, math.max(reach, along - reach))
		local placed = if across then V2.new(point.X, corner.Y + t) else V2.new(corner.X + t, point.Y)
		return placed, edge, r, d, t
	end
	local function transparency(use: ComposeTypes.Use): number
		return 1 - amount(use)
	end
	local function rotation(use: ComposeTypes.Use): number
		local _, edge = geometry(use)
		return if not art(use)
			then 45
			elseif edge == "bottom" then 0
			elseif edge == "left" then 90
			elseif edge == "top" then 180
			else -90
	end
	local wedge = ctx.styled(
		ctx.fade({
			Name = name,
			Size = function(use: ComposeTypes.Use)
				local point, _, _, d = geometry(use)
				local recipe = art(use)
				if recipe and type(recipe.size) == "table" then
					local scale = if point and d > 0 then panel.scale(use) else 0
					return D2.fromOffset(d * 2 * scale, recipe.size.h * scale)
				end
				local side = if point then d * math.sqrt(2) * panel.scale(use) else 0
				return D2.fromOffset(side, side)
			end,
			AnchorPoint = V2.new(0.5, 0.5),
			Rotation = rotation,
			BorderSizePixel = 0,
			ZIndex = function(use: ComposeTypes.Use)
				return z(use) - 1
			end,
			BackgroundTransparency = function(use: ComposeTypes.Use)
				return if art(use) then 1 else 0
			end,
			Position = function(use: ComposeTypes.Use): UDim2
				local position, edge = geometry(use)
				local point = position or V2.zero
				local recipe = art(use)
				if recipe and type(recipe.size) == "table" then
					local inward = recipe.size.h / 2 - (recipe.overhang or 0)
					point += if edge == "bottom"
						then V2.new(0, inward)
						elseif edge == "left" then V2.new(-inward, 0)
						elseif edge == "top" then V2.new(0, -inward)
						else V2.new(inward, 0)
				end
				local corner = panel.corner(use)
				local box = use(panel.size)
				local at = use(anchor)
				local pivot = corner + V2.new(box.X * at.X, box.Y * at.Y)
				local placed = pivot + (point - pivot) * panel.scale(use)
				return D2.fromOffset(placed.X, placed.Y)
			end,
			GroupTransparency = transparency,
		}),
		"tail"
	)
	ctx.styled(wedge, "tail-" .. panel.role)
	local edgeTag: string? = nil
	Compose.watch(function(use: ComposeTypes.Use)
		local _, edge = geometry(use)
		local next = "facet-tail-edge-" .. edge
		if edgeTag ~= next then
			if edgeTag then
				wedge:RemoveTag(edgeTag)
			end
			wedge:AddTag(next)
			edgeTag = next
		end
	end)
	if plated then
		local listed = panel.node:FindFirstChildWhichIsA("UIGridStyleLayout") ~= nil
		local shown = ctx.observe.Visible(wedge)
		ctx.runtime.mountFragment(function()
			return {
				Compose.show(function(use: ComposeTypes.Use): boolean
					return art(use) ~= nil
				end, function()
					local graphic = ctx.fade {
						Name = name .. "Artwork",
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ZIndex = 0,
						AnchorPoint = V2.new(0.5, 0.5),
						Visible = function(use: ComposeTypes.Use)
							local point, _, _, d = geometry(use)
							return use(shown) and point ~= nil and d > 0
						end,
						Size = function(use: ComposeTypes.Use)
							local _, _, _, d = geometry(use)
							local recipe = art(use)
							return if recipe and type(recipe.size) == "table"
								then D2.fromOffset(d * 2, recipe.size.h)
								else D2.fromOffset(0, 0)
						end,
						Position = function(use: ComposeTypes.Use)
							local _, edge, _, _, t = geometry(use)
							local recipe = art(use)
							local box = use(panel.size)
							local inward = if recipe and type(recipe.size) == "table"
								then recipe.size.h / 2 - (recipe.overhang or 0)
								else 0
							return if edge == "bottom"
								then D2.fromOffset(t, inward)
								elseif edge == "top" then D2.fromOffset(t, box.Y - inward)
								elseif edge == "left" then D2.fromOffset(box.X - inward, t)
								else D2.fromOffset(inward, t)
						end,
						Rotation = rotation,
						GroupTransparency = transparency,
					}
					ctx.skin(graphic, "panelTail")
					local chrome = Host.Frame(name .. "Chrome")({
						Size = D2.fromScale(1, 1),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						ZIndex = 0,
						graphic,
					})
					local boundary = decoration(Compose, ctx.runtime, ctx.types, panel.node, chrome)
					boundary:AddTag("facet-independent-fade")
					return if listed then Host.Folder(name .. "ChromeBounds") { boundary } else boundary
				end),
			}
		end, panel.node)
	end
	panel.node:AddTag("facet-outlined")
	local outline = ctx.styled(
		Host.Path2D "Outline" {
			Closed = function(use: ComposeTypes.Use): boolean
				return not skinned(use)
			end,
			Visible = function(use: ComposeTypes.Use): boolean
				return not (skinned(use) and art(use) ~= nil)
			end,
			ZIndex = z,
		},
		"outline"
	)
	ctx.styled(outline, "outline-" .. panel.role)
	Compose.watch(function(use: ComposeTypes.Use)
		local box = use(panel.size)
		if box.X <= 0 or box.Y <= 0 then
			return
		end
		local point, edge, r, d, t = geometry(use)
		local native: { Path2DControlPoint } = {}
		for _, p in outlinePoints(box.X, box.Y, r, if point and not art(use) then edge else nil, t, d, skinned(use)) do
			table.insert(
				native,
				ctx.types.Path2DControlPoint.new(
					D2.fromScale(p.x / box.X, p.y / box.Y),
					D2.fromScale(p.inX / box.X, p.inY / box.Y),
					D2.fromScale(p.outX / box.X, p.outY / box.Y)
				)
			)
		end
		outline:SetControlPoints(native)
	end)
	local function inset(use: ComposeTypes.Use): number
		return math.ceil(parts.tailSize(ctx, use) * math.sqrt(2))
	end
	local border = Host.Frame "OutlineBoundary" {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z,
		AnchorPoint = anchor,
		Position = function(use: ComposeTypes.Use)
			local box, pivot, pad = use(panel.size), use(anchor), inset(use)
			return D2.fromOffset(pad + box.X * pivot.X, pad + box.Y * pivot.Y)
		end,
		Size = function(use: ComposeTypes.Use)
			local box = use(panel.size) * panel.scale(use)
			return D2.fromOffset(box.X, box.Y)
		end,
		outline,
	}
	local fade = ctx.fade {
		Name = "OutlineFade",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = z,
		Position = function(use: ComposeTypes.Use)
			local corner, pad = panel.corner(use), inset(use)
			return D2.fromOffset(corner.X - pad, corner.Y - pad)
		end,
		Size = function(use: ComposeTypes.Use)
			local box, pad = use(panel.size), inset(use)
			return D2.fromOffset(box.X + pad * 2, box.Y + pad * 2)
		end,
		GroupTransparency = transparency,
		border,
	}
	return { wedge, fade }
end

parts.scroller = measuredScroll

return parts
