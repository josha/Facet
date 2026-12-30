--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local ThemeTypes = require("./theme_types")
local Overlay = require("./overlay_types")
local Placement = require("./overlay_placement")
local layoutKit = require("./layout_kit")
local measuredScroll = require("./measured_scroll")
local freeze = require("./freeze")
local InputProps = require("./input_props")
local checksOf = require("./overlay_parts_checks")

type BackPlace = {
	AnchorPoint: Vector2?,
	Position: UDim2?,
	Size: UDim2?,
	LayoutOrder: number?,
	Visible: Types.ValueBoolean?,
}

export type ActionGroup = checksOf.ActionGroup
export type Room = checksOf.Room
export type TailPanel = checksOf.TailPanel

local actionsModule: typeof(require("./overlay_parts_actions"))? = nil
local roomModule: typeof(require("./overlay_parts_room"))? = nil
local tailModule: typeof(require("./overlay_parts_tail"))? = nil

local parts = {}

local checks = checksOf(function(value: unknown): { [string]: unknown }
	return value :: { [string]: unknown }
end, function(value: unknown): { unknown }
	return value :: { unknown }
end)
parts.instance = checks.instance
parts.readable = checks.readable
parts.bound = checks.bound
parts.known = checks.known
parts.checkMedia = checks.checkMedia
parts.checkHero = checks.checkHero
parts.checkScrim = checks.checkScrim
parts.checkActions = checks.checkActions
parts.readActions = checks.readActions
parts.checkPreset = checks.checkPreset

local WIDTHS: { [string]: string } = freeze({
	automatic = "controls.alert.maxWidth",
	narrow = "controls.popup.panelWidth",
	wide = "controls.dialog.wideWidth",
})
parts.WIDTHS = WIDTHS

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

function parts.scrimTransparency(value: unknown): number?
	if value == false or value == "none" then
		return 1
	end
	if value == "dark" then
		return 0.35
	end
	return nil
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

local function actionKit(): typeof(require("./overlay_parts_actions"))
	local kit = actionsModule or require("./overlay_parts_actions")
	actionsModule = kit
	return kit
end

function parts.stackedForm(ctx: Types.Context): (ComposeTypes.Use) -> boolean
	return actionKit().stackedForm(ctx)
end

function parts.liveAction(
	ctx: Types.Context,
	id: string,
	item: ComposeTypes.ReadOnlyValue<Overlay.Action>
): InputProps.ButtonProps
	return actionKit().liveAction(ctx, id, item)
end

function parts.stackedList(ctx: Types.Context, stacked: ComposeTypes.ReadOnlyValue<boolean>): UIListLayout
	return actionKit().stackedList(ctx, stacked)
end

function parts.actions(
	ctx: Types.Context,
	UI: checksOf.UIControls,
	actions: Types.Input<{ read [number]: Overlay.Action }?>,
	layout: Types.Input<Overlay.ActionLayout?>?,
	offered: (ComposeTypes.Use) -> number,
	press: (Overlay.Action) -> (),
	height: number?,
	where: string?,
	max: number?,
	closes: boolean?
): ActionGroup
	return actionKit().group(
		ctx,
		UI,
		actions,
		layout,
		offered,
		press,
		height,
		where,
		max,
		closes,
		parts.readActions,
		parts.ACTION_LAYOUTS
	)
end

local function roomKit(): typeof(require("./overlay_parts_room"))
	local kit = roomModule or require("./overlay_parts_room")
	roomModule = kit
	return kit
end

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
	return roomKit().build(ctx, regions, body, natural, maximum, fill, unit, insets)
end

function parts.usableWithin(node: Instance, region: Instance): boolean
	return roomKit().usableWithin(node, region)
end

function parts.reach(
	ctx: Types.Context,
	scroller: ScrollingFrame,
	active: ComposeTypes.ReadOnlyValue<boolean>,
	padding: UIPadding?,
	unit: ComposeTypes.ReadOnlyValue<number>?
)
	roomKit().reach(ctx, scroller, active, padding, unit)
end

function parts.back(
	ctx: Types.Context,
	UI: checksOf.UIControls,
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

local function tailKit(): typeof(require("./overlay_parts_tail"))
	local kit = tailModule or require("./overlay_parts_tail")
	tailModule = kit
	return kit
end

function parts.outlinePoints(
	w: number,
	h: number,
	r: number,
	edge: string?,
	t: number,
	d: number,
	tailOnly: boolean?
): { { x: number, y: number, inX: number, inY: number, outX: number, outY: number } }
	return tailKit().outlinePoints(w, h, r, edge, t, d, tailOnly)
end

function parts.tail(
	ctx: Types.Context,
	name: string,
	at: (ComposeTypes.Use) -> (Vector2?, string),
	amount: (ComposeTypes.Use) -> number,
	z: (ComposeTypes.Use) -> number,
	panel: TailPanel
): { Frame }
	return tailKit().build(ctx, name, at, amount, z, panel, tailArt, parts.tailWidth, parts.tailSize)
end

parts.scroller = measuredScroll

return parts
