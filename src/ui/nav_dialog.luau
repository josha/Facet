--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local freeze = require("./freeze")
local OverlayProps = require("./overlay_props")
local keyboardInset = require("./keyboard_inset")
local visualTarget = require("./visual_target")
local adaptive = require("./adaptive")

local KEYS = {
	"isPresented",
	"onPresentedChange",
	"onDismiss",
	"title",
	"content",
	"hero",
	"actionLabel",
	"actions",
	"actionLayout",
	"closeButton",
	"scrim",
	"width",
	"presentation",
	"bodyHeight",
	"contentSelectable",
}

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces): ()
	local readText = ctx.read<<string?>>
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2

	local function blank(value: unknown): boolean
		return type(value) ~= "string" or string.match(value, "%S") == nil
	end

	local function writableCell(value: Types.ValueBoolean): ComposeTypes.Value<boolean>?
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

	UI.Dialog = ctx.construct("Dialog", function(spec: OverlayProps.DialogSpec): Frame
		local where = "UI.Dialog"
		if spec.isPresented == nil then
			error(`Facet {where}: isPresented is required; it is the caller's boolean fact`, 0)
		end
		local cell = writableCell(spec.isPresented)
		for _, key in { "onPresentedChange", "onDismiss" } do
			local value = (spec :: { [unknown]: unknown })[key]
			if value ~= nil and type(value) ~= "function" then
				error(`Facet {where}: {key} must be a function`, 0)
			end
		end
		if spec.closeButton ~= nil and type(spec.closeButton) ~= "boolean" then
			error(`Facet {where}: closeButton must be true or false`, 0)
		end
		parts.checkScrim(where, spec.scrim)
		local initialActionCount = parts.checkActions(ctx, where, spec.actions, math.huge, nil, true)
		local dynamicActions = parts.readable(ctx, spec.actions)
		local closeButton = if spec.closeButton ~= nil
			then spec.closeButton
			else spec.actions == nil or (not dynamicActions and initialActionCount == 0)
		if closeButton and spec.onPresentedChange == nil and cell == nil then
			error(
				`Facet {where}: the close button proposes a close and needs onPresentedChange. `
					.. "Without it, set closeButton = false. The backdrop and Cancel then do nothing.",
				0
			)
		end
		parts.checkPreset(ctx, where, "width", spec.width, parts.WIDTH_PRESETS)
		parts.checkPreset(ctx, where, "presentation", spec.presentation, { "automatic", "inset" })
		local function requestedHeight(use: ComposeTypes.Use?): Overlay.DialogBodyHeight?
			local value = ctx.read<<Overlay.DialogBodyHeight?>>(spec.bodyHeight, use)
			assert(
				spec.bodyHeight == nil
					or value == "fill"
					or (type(value) == "number" and value == value and value >= 0 and value < math.huge),
				"Facet UI.Dialog: bodyHeight must be fill or a finite nonnegative logical height"
			)
			return value
		end
		requestedHeight(nil)
		parts.checkPreset(ctx, where, "actionLayout", spec.actionLayout, parts.ACTION_LAYOUTS)
		if spec.contentSelectable ~= nil and type(spec.contentSelectable) ~= "boolean" then
			error(`Facet {where}: contentSelectable must be true or false`, 0)
		end
		if spec.content ~= nil and type(spec.content) ~= "function" then
			error(`Facet {where}: content must be a factory that returns the body`, 0)
		end
		for _, key in { "title", "actionLabel" } do
			local value = (spec :: { [unknown]: unknown })[key]
			if value ~= nil and not parts.bound(ctx, value, "string") then
				error(`Facet {where}: {key} must be a string or a bound string`, 0)
			end
		end
		parts.checkMedia(where, spec.hero)
		local actionsInput = (spec.actions :: unknown) :: Types.Input<{ read [number]: Overlay.Action }?>?
		local function currentActions(): { read [number]: Overlay.Action }
			return parts.readActions(ctx, where, actionsInput, math.huge, nil, nil, true)
		end
		local function draws(value: unknown): boolean
			return value ~= nil and not (type(value) == "string" and blank(value))
		end
		if
			not draws(spec.title)
			and not draws(spec.actionLabel)
			and spec.hero == nil
			and spec.content == nil
			and not dynamicActions
			and initialActionCount == 0
		then
			error(`Facet {where}: nothing to show. Supply a title, content, hero, actionLabel or actions`, 0)
		end

		local owner = assert(Compose.currentOwner())
		local root = Host.Frame(
			ctx.props(spec, KEYS, { Name = "Dialog", BackgroundTransparency = 1, Size = D2.fromOffset(0, 0) })
		)
		visualTarget.create(Compose, root)
		local function wanted(): boolean
			return read(spec.isPresented) == true
		end
		local condition = function(use: ComposeTypes.Use): boolean
			return read(spec.isPresented, use) == true
		end
		local closing: Overlay.DialogDismissReason? = nil
		local function report(reason: Overlay.DialogDismissReason)
			if spec.onDismiss then
				spec.onDismiss(reason)
			end
		end
		local function propose(nextValue: boolean, reason: Overlay.DialogDismissReason): boolean
			if not nextValue and not wanted() then
				return true
			end
			local change = spec.onPresentedChange
			if change == nil then
				if cell == nil or spec.closeButton == false then
					return false
				end
				if not nextValue then
					closing = reason
				end
				cell:set(nextValue)
				local accepted = wanted() == nextValue
				if not accepted then
					closing = nil
				end
				return accepted
			end
			if not nextValue then
				closing = reason
			end
			local accepted = false
			parts.call(change, function()
				accepted = wanted() == nextValue
				if not accepted then
					closing = nil
				end
			end, nextValue)
			return accepted
		end
		local function press(action: Overlay.Action)
			if not parts.usable(ctx, action) then
				return
			end
			closing = "action"
			parts.call(action.onActivate, function()
				if wanted() then
					closing = nil
				end
			end)
			if wanted() and not ((action :: unknown) :: Overlay.DialogAction).keepOpen then
				propose(false, "action")
			end
		end
		local function cancel()
			local cancelAction = parts.findCancel(currentActions())
			if cancelAction and parts.usable(ctx, cancelAction) then
				press(cancelAction)
			else
				propose(false, "cancel")
			end
		end
		local input = surfaces.service("UserInputService")
		type Surface = {
			panel: GuiObject,
			shown: Nav.Presence,
			content: GuiObject,
		}
		type Presentation = {
			owner: ComposeTypes.Owner,
			layer: GuiBase2d,
			build: (Nav.PresencePhase?) -> Surface,
		}
		local presentation: Presentation? = nil
		surfaces.attach(root, {
			surfaces.overlay(root, condition, function(phase: Nav.PresencePhase?)
				local cached = presentation
				local layer = assert(surfaces.parent(root))
				if cached and cached.layer ~= layer then
					Compose.owner.dispose(cached.owner)
					presentation = nil
					cached = nil
				end
				if cached == nil then
					local buildOwner = Compose.owner.createChild(owner)
					cached = Compose.withOwner(buildOwner, function(): Presentation
						local unit = ctx.layoutUnit(layer)
						local extent = ctx.layoutSize(layer, unit)
						local metricScale = if spec.bodyHeight ~= nil
							then UI.environment(layer).metricScale
							else Compose.cell(1)
						local function inset(use: ComposeTypes.Use): boolean
							local policy = ctx.read<<Overlay.DialogPresentation?>>(spec.presentation, use)
								or "automatic"
							assert(policy == "automatic" or policy == "inset", "Facet UI.Dialog: invalid presentation")
							return policy == "inset"
						end
						local keyboardPixels = keyboardInset.reader(ctx, input)
						local function keyboard(use: ComposeTypes.Use): number
							return keyboardPixels(use) / use(unit)
						end
						local function margin(use: ComposeTypes.Use?): number
							return ctx.metric("space.m", use)
						end
						local function widthPx(use: ComposeTypes.Use): number
							local preset = ctx.read<<Overlay.WidthPreset?>>(spec.width, use) or "automatic"
							if
								spec.bodyHeight ~= nil
								and preset == "automatic"
								and adaptive.sizeClass(use(extent).X / use(metricScale)) == "wide"
							then
								preset = "wide"
							end
							return math.max(0, math.min(parts.width(ctx, preset, use), use(extent).X - 2 * margin(use)))
						end
						local covering = Compose.cell(false)
						local function available(use: ComposeTypes.Use): number
							return math.max(0, use(extent).Y - keyboard(use))
						end
						local function panelInset(
							side: "top" | "bottom" | "left" | "right",
							use: ComposeTypes.Use
						): number
							return surfaces.inset(16, side, "panel", use)
						end
						local function padded(use: ComposeTypes.Use): number
							return panelInset("top", use) + panelInset("bottom", use)
						end
						local function roomPx(use: ComposeTypes.Use): number
							if inset(use) or (spec.bodyHeight ~= nil and not use(covering)) then
								return math.max(0, available(use) - padded(use) - 2 * margin(use))
							end
							local minimum =
								math.min(ctx.metric("targetSizes.minimum", use), math.max(0, available(use) - 32))
							local chrome = if use(covering) then padded(use) else 4 * margin(use)
							return math.max(minimum, available(use) - chrome)
						end
						local regions: { GuiObject } = {}
						if spec.hero then
							table.insert(regions, parts.media(ctx, spec.hero, "Hero"))
						end
						local header: { Types.Child } = {}
						local plaqued = Compose.cell(false)
						if spec.title ~= nil then
							local title = spec.title
							local heading = ctx.text({
								Name = "Title",
								Text = function(use: ComposeTypes.Use)
									return readText(title, use) or ""
								end,
								TextWrapped = true,
								Size = D2.new(1, 0, 0, 0),
								AutomaticSize = E.AutomaticSize.Y,
								Visible = function(use: ComposeTypes.Use)
									return not blank(readText(title, use)) and not use(plaqued)
								end,
								if closeButton then Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill } else nil,
							})
							ctx.textRole(heading, "heading")
							table.insert(header, heading)
						end
						local canDismissDialog = spec.onPresentedChange ~= nil
							or (cell ~= nil and spec.closeButton ~= false)
						if closeButton then
							if canDismissDialog then
								table.insert(
									header,
									UI.ShortcutHint "DismissHint" {
										gamepad = E.KeyCode.ButtonB,
										controlSize = "compact",
										LayoutOrder = 2,
									}
								)
							end
							table.insert(
								header,
								UI.Button "Close" {
									name = "Close",
									icon = "close",
									LayoutOrder = 3,
									Size = parts.closeTarget(ctx),
									AutomaticSize = E.AutomaticSize.None,
									onActivate = function()
										propose(false, "close")
									end,
								}
							)
						elseif canDismissDialog and spec.title ~= nil then
							table.insert(
								header,
								UI.ShortcutHint "DismissHint" {
									gamepad = E.KeyCode.ButtonB,
									controlSize = "compact",
									LayoutOrder = 2,
								}
							)
						end
						if #header > 0 then
							local row = ctx.row(
								header,
								{ Name = "Header", Size = D2.new(1, 0, 0, 0), AutomaticSize = E.AutomaticSize.Y }
							)
							local layout = row:FindFirstChildWhichIsA("UIListLayout")
							if layout then
								layout.VerticalAlignment = E.VerticalAlignment.Center
							end
							table.insert(regions, row)
						end
						local body: ScrollingFrame? = nil
						local bodyContent: Frame? = nil
						local bodyLimit = Compose.cell(math.huge)
						if spec.content then
							local scroller: ScrollingFrame
							local flow: Frame
							if spec.bodyHeight ~= nil then
								flow = Host.Frame "Content" {
									BackgroundTransparency = 1,
									Size = D2.fromScale(1, 1),
									parts.child(ctx, spec.content()),
								}
								scroller = Host.ScrollingFrame "Body" {
									BackgroundTransparency = 1,
									BorderSizePixel = 0,
									CanvasSize = D2.fromOffset(0, 0),
									ScrollBarThickness = 0,
									Selectable = false,
									flow,
								}
							else
								scroller, flow = parts.scroller(ctx, {
									Name = "Body",
									BackgroundTransparency = 1,
									BorderSizePixel = 0,
									ScrollBarThickness = 4,
									ScrollingDirection = E.ScrollingDirection.Y,
									Selectable = false,
								}, {
									Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
									parts.child(ctx, spec.content()),
								}, {
									name = "Content",
									limit = function(use: ComposeTypes.Use): number
										return use(bodyLimit)
									end,
								})
							end
							bodyContent = flow
							body = scroller
							table.insert(regions, assert(body))
						end
						if spec.actionLabel ~= nil then
							local label = spec.actionLabel
							table.insert(
								regions,
								ctx.styled(
									ctx.text({
										Name = "ActionLabel",
										Text = function(use: ComposeTypes.Use)
											return readText(label, use) or ""
										end,
										TextWrapped = true,
										Size = D2.new(1, 0, 0, 0),
										AutomaticSize = E.AutomaticSize.Y,
										Visible = function(use: ComposeTypes.Use)
											return not blank(readText(label, use))
										end,
									}),
									"secondary"
								)
							)
						end
						local group: parts.ActionGroup? = nil
						if actionsInput ~= nil and (dynamicActions or initialActionCount > 0) then
							group = parts.actions(
								ctx,
								UI,
								actionsInput,
								spec.actionLayout,
								function(use: ComposeTypes.Use)
									return widthPx(use) - 2 * margin(use)
								end,
								press,
								nil,
								where,
								math.huge,
								true
							)
							table.insert(regions, assert(group).frame)
						end
						local naturalSize: ComposeTypes.ReadOnlyValue<Vector2> = if bodyContent
								and spec.bodyHeight == nil
							then ctx.layoutSize(bodyContent, unit)
							else Compose.cell(V2.zero)
						local function horizontalInset(use: ComposeTypes.Use, side: "left" | "right"): UDim
							local base = panelInset(side, use)
							local spare = if use(covering) then math.max(0, use(extent).X - widthPx(use)) else 0
							local half = math.floor(spare / 2)
							return ctx.types.UDim.new(0, base + (if side == "left" then half else spare - half))
						end
						local room = parts.room(
							ctx,
							regions,
							body,
							function(use: ComposeTypes.Use): number
								local height = requestedHeight(use)
								if height ~= nil then
									return if height == "fill" then roomPx(use) else height * use(metricScale)
								end
								return use(naturalSize).Y
							end,
							function(use: ComposeTypes.Use)
								return roomPx(use)
							end,
							Compose.formula(function(use: ComposeTypes.Use): boolean
								return use(covering) or requestedHeight(use) == "fill"
							end),
							unit,
							{
								padding = Host.UIPadding {
									PaddingTop = function(use: ComposeTypes.Use)
										return ctx.types.UDim.new(0, panelInset("top", use))
									end,
									PaddingBottom = function(use: ComposeTypes.Use)
										return ctx.types.UDim.new(0, panelInset("bottom", use))
									end,
									PaddingLeft = function(use: ComposeTypes.Use)
										return horizontalInset(use, "left")
									end,
									PaddingRight = function(use: ComposeTypes.Use)
										return horizontalInset(use, "right")
									end,
								},
								verticalInset = padded,
							}
						)
						Compose.watch(function(use: ComposeTypes.Use)
							bodyLimit:set(if use(room.overflowing) then 0 else math.huge)
						end)
						if body and spec.bodyHeight ~= nil then
							runtime.decorate(body, {
								CanvasSize = function(use: ComposeTypes.Use)
									return D2.fromOffset(0, use(room.bodyHeight))
								end,
							})
						end
						Compose.watch(function(use: ComposeTypes.Use)
							if inset(use) then
								covering:set(false)
								return
							end
							local height = requestedHeight(use)
							local natural = if height == "fill"
								then 0
								elseif height ~= nil then height * use(metricScale)
								else use(naturalSize).Y
							local need = use(room.pinned) + natural + padded(use)
							covering:set(need + 2 * ctx.metric("space.xl", use) > available(use))
						end)
						if body and spec.bodyHeight == nil and spec.contentSelectable ~= false then
							local scroller = body
							runtime.decorate(scroller, { Selectable = room.overflowing })
							scroller:SetAttribute("FacetSelectionOwner", true)
							local gui = surfaces.service("GuiService")
							local selected: ComposeTypes.ReadOnlyValue<GuiObject?> = if gui
								then ctx.selection.observe()
								else Compose.cell(nil :: GuiObject?)
							local function step(direction: number)
								local box = scroller.AbsoluteWindowSize.Y
								local limit = math.max(0, scroller.AbsoluteCanvasSize.Y - box)
								local at = scroller.CanvasPosition
								local target = math.clamp(at.Y + direction * math.max(1, box * 0.8), 0, limit)
								scroller.CanvasPosition = V2.new(at.X, target)
							end
							surfaces.attach(scroller, {
								Compose.show(room.overflowing, function()
									local canvas = ctx.observe.CanvasPosition(scroller)
									local window = ctx.observe.AbsoluteWindowSize(scroller)
									local content = ctx.observe.AbsoluteSize(assert(bodyContent))
									local function bind(name: string, direction: number, keys: { Enum.KeyCode })
										ctx.action(scroller, name, keys, function(use: ComposeTypes.Use)
											if use(selected) ~= scroller or not use(room.overflowing) then
												return false
											end
											local y = use(canvas).Y
											local limit = math.max(0, use(content).Y - use(window).Y)
											return if direction > 0 then y < limit - 0.5 else y > 0.5
										end, function()
											step(direction)
										end, { priority = 3000, capture = true })
									end
									bind("DialogBodyDown", 1, { E.KeyCode.Down, E.KeyCode.DPadDown })
									bind("DialogBodyUp", -1, { E.KeyCode.Up, E.KeyCode.DPadUp })
									return Compose.fragment(function(): { Instance }
										return {}
									end)
								end),
							})
						end
						local function surface(phase: Nav.PresencePhase?): Surface
							local settled = Compose.cell(false)
							local shown = surfaces.appearance(phase, ctx.motionTiming("dialog"), settled)
							local sizes: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
							local held = Compose.formula(function(use: ComposeTypes.Use): Vector2?
								return if use(settled) and shown.travel(use) < 1 then use(sizes[1]) / use(unit) else nil
							end)
							local panelProps: Types.CanvasGroupProps = {
								Name = "Panel",
								AnchorPoint = V2.new(0.5, 0.5),
								Position = function(use: ComposeTypes.Use)
									return D2.new(0.5, 0, 0.5, -keyboard(use) / 2)
								end,
								Size = function(use: ComposeTypes.Use)
									if use(covering) then
										return D2.fromOffset(use(extent).X, available(use))
									end
									local box = use(held)
									return D2.fromOffset(widthPx(use), if box then math.ceil(box.Y) else 0)
								end,
								AutomaticSize = function(use: ComposeTypes.Use)
									return if use(held) or use(covering)
										then E.AutomaticSize.None
										else E.AutomaticSize.Y
								end,
								BackgroundTransparency = 0,
								BorderSizePixel = 0,
								GroupTransparency = function(use: ComposeTypes.Use)
									return 1 - shown.opacity(use)
								end,
								room.frame,
								ctx.corner(),
							}
							local panel = ctx.styled(ctx.fade(panelProps, true), "dialog")
							ctx.styled(panel, "panel")
							sizes = surfaces.atRest(shown.travel, settled, { panel })
							surfaces.skin(panel, "panel", {
								fullPanelArtFade = true,
								padding = false,
								title = spec.title,
								onCaption = function(on: boolean)
									plaqued:set(on)
								end,
							})
							return { panel = panel, shown = shown, content = room.frame }
						end
						return { owner = buildOwner, layer = layer, build = surface }
					end)
					presentation = cached
				end
				local current = assert(cached).build(phase)
				visualTarget.bind(Compose, root, current.panel)
				local candidates: { parts.Candidate } = {}
				for _, action in currentActions() do
					local candidate: parts.Candidate =
						{ id = action.id, role = action.role, usable = parts.usable(ctx, action) }
					table.insert(candidates, candidate)
				end
				local initial = parts.initialAction(candidates)
				Compose.cleanup(function()
					if Compose.owner.isDisposed(owner) then
						closing = nil
						report("cancel")
						return
					end
					local reason: Overlay.DialogDismissReason = closing or "cancel"
					closing = nil
					if wanted() then
						propose(false, "cancel")
						closing = nil
						report("cancel")
					else
						report(reason)
					end
				end)
				local modal = surfaces.modal(function()
					return current.panel
				end, function()
					cancel()
				end, {
					Name = "DialogModal",
					backgroundTransparency = parts.scrimTransparency(spec.scrim),
					initialFocus = initial,
					onOutside = function()
						propose(false, "outside")
					end,
					exiting = if phase then phase.exiting else nil,
					appearance = current.shown.opacity,
				})
				Compose.cleanup(function()
					if current.content.Parent ~= nil then
						current.content.Parent = nil
					end
				end)
				return modal
			end, { motion = ctx.motionTiming("dialog") }),
		})
		return root
	end)
end
