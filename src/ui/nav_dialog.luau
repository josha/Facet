--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local OverlayProps = require("./overlay_props")
local visualTarget = require("./visual_target")

local panelModule: typeof(require("./nav_dialog_panel"))? = nil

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
	"align",
	"presentation",
	"bodyHeight",
	"contentSelectable",
}

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces): ()
	local Compose, Host, read = ctx.Compose, ctx.Host, ctx.read
	local D2 = ctx.types.UDim2

	local function blank(value: unknown): boolean
		return type(value) ~= "string" or string.match(value, "%S") == nil
	end

	local buildPanel: typeof(assert(panelModule)(ctx, UI, surfaces))? = nil
	local function panelBuilder()
		local build = buildPanel
		if build == nil then
			local factory = panelModule or require("./nav_dialog_panel")
			panelModule = factory
			local made = factory(ctx, UI, surfaces)
			buildPanel = made
			return made
		end
		return build
	end

	UI.Dialog = ctx.construct("Dialog", function(spec: OverlayProps.DialogSpec): Frame
		local where = "UI.Dialog"
		if spec.isPresented == nil then
			error(`Facet {where}: isPresented is required; it is the caller's boolean fact`, 0)
		end
		local cell = parts.writableCell(spec.isPresented)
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
		local function requestedWidth(use: ComposeTypes.Use?): Overlay.DialogWidth
			local value = ctx.read<<Overlay.DialogWidth?>>(spec.width, use)
			if value == nil then
				return "automatic"
			end
			assert(
				if type(value) == "number"
					then value == value and value > 0 and value < math.huge
					else table.find(parts.WIDTH_PRESETS, value) ~= nil,
				"Facet UI.Dialog: width must be automatic, narrow, wide or a finite positive logical width"
			)
			return value
		end
		local function requestedAlign(use: ComposeTypes.Use?): Overlay.Align
			local value = ctx.read<<Overlay.Align?>>(spec.align, use)
			if value == nil then
				return "center"
			end
			assert(
				value == "start" or value == "center" or value == "end",
				"Facet UI.Dialog: align must be start, center or end"
			)
			return value
		end
		requestedWidth(nil)
		requestedAlign(nil)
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
						local build = panelBuilder()(
							spec,
							layer,
							closeButton,
							spec.onPresentedChange ~= nil or (cell ~= nil and spec.closeButton ~= false),
							if dynamicActions or initialActionCount > 0 then actionsInput else nil,
							requestedHeight,
							requestedWidth,
							requestedAlign,
							press,
							propose
						)
						return { owner = buildOwner, layer = layer, build = build }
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
