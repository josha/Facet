--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local layoutKit = require("./layout_kit")
local parts = require("./overlay_parts")
local placement = require("./overlay_placement")
local activation = require("./activation")
local OverlayProps = require("./overlay_props")
local NavigationProps = require("./navigation_props")
local outsidePress = require("./outside_press")

local KEYS = {
	"isPresented",
	"onPresentedChange",
	"onDismiss",
	"trigger",
	"source",
	"content",
	"edge",
	"align",
	"gap",
	"crossOffset",
	"tail",
	"maxWidth",
	"maxHeight",
	"compact",
	"title",
	"modal",
	"cancelPolicy",
	"closeButton",
}

local panelModule: typeof(require("./nav_popover_panel"))? = nil

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: ControlTypes.SheetSurfaces): ()
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local function finite(value: unknown): boolean
		return type(value) == "number" and value == value and math.abs(value) < math.huge
	end

	local buildPanel: typeof(assert(panelModule)(ctx, UI, surfaces))? = nil
	local function panelBuilder()
		local build = buildPanel
		if build == nil then
			local factory = panelModule or require("./nav_popover_panel")
			panelModule = factory
			local made = factory(ctx, UI, surfaces)
			buildPanel = made
			return made
		end
		return build
	end

	local function attached(node: GuiObject): boolean
		return node.Parent ~= nil and node:FindFirstAncestorWhichIsA("LayerCollector") ~= nil
	end

	UI.Popover = ctx.construct("Popover", function(spec: OverlayProps.PopoverSpec): GuiObject
		local where = "UI.Popover"
		if spec.isPresented == nil then
			error(`Facet {where}: isPresented is required; it is the caller's boolean fact`, 0)
		end
		for _, key in { "onPresentedChange", "onDismiss" } do
			local value = (spec :: { [unknown]: unknown })[key]
			if value ~= nil and type(value) ~= "function" then
				error(`Facet {where}: {key} must be a function`, 0)
			end
		end
		if type(spec.content) ~= "function" then
			error(`Facet {where}: content must be a factory that returns the content`, 0)
		end
		if (spec.trigger == nil) == (spec.source == nil) then
			error(`Facet {where}: supply exactly one of trigger or source`, 0)
		end
		local node: GuiObject? = nil
		local rect: Overlay.Rect? = nil
		local dynamicSource: Types.Input<Overlay.PopoverSource?>? = nil
		local function parseSource(rawSource: unknown, allowNil: boolean): (GuiObject?, Overlay.Rect?)
			if rawSource == nil and allowNil then
				return nil, nil
			end
			if parts.instance(rawSource) then
				return rawSource :: GuiObject, nil
			elseif type(rawSource) ~= "table" then
				error(`Facet {where}: source is a GuiObject, \{ node = GuiObject } or \{ rect = \{ x, y, w, h } }`, 0)
			else
				local source = rawSource :: { [string]: unknown }
				for key in source do
					if key ~= "node" and key ~= "rect" then
						error(`Facet {where}: unknown source option '{tostring(key)}'`, 0)
					end
				end
				if (source.node == nil) == (source.rect == nil) then
					error(`Facet {where}: source names exactly one of node or rect`, 0)
				end
				if source.rect ~= nil then
					local box = source.rect :: { [string]: unknown }
					for _, key in { "x", "y", "w", "h" } do
						if not finite(box[key]) then
							error(`Facet {where}: source.rect.{key} must be a finite number`, 0)
						end
					end
					return nil, { x = box.x :: number, y = box.y :: number, w = box.w :: number, h = box.h :: number }
				else
					if not parts.instance(source.node) then
						error(`Facet {where}: source.node must be a GuiObject`, 0)
					end
					return source.node :: GuiObject, nil
				end
			end
		end
		if spec.source ~= nil then
			if parts.readable(ctx, spec.source) then
				dynamicSource = spec.source
			else
				node, rect = parseSource(spec.source, false)
			end
		end
		placement.assertEdge(spec.edge, where)
		placement.assertAlign(spec.align, where)
		placement.assertCrossOffset(spec.crossOffset, where)
		for _, key in { "maxWidth", "maxHeight" } do
			local value = (spec :: { [unknown]: unknown })[key]
			if value ~= nil and not (finite(value) and (value :: number) > 0) then
				error(`Facet {where}: {key} must be a positive finite number of pixels`, 0)
			end
		end
		if spec.gap ~= nil and not finite(spec.gap) then
			error(`Facet {where}: gap must be a finite number of pixels`, 0)
		end
		if spec.tail ~= nil and type(spec.tail) ~= "boolean" then
			error(`Facet {where}: tail must be true or false`, 0)
		end
		if spec.title ~= nil and not parts.bound(ctx, spec.title, "string") then
			error(`Facet {where}: title must be a string or a bound string`, 0)
		end
		if spec.modal ~= nil and type(spec.modal) ~= "boolean" then
			error(`Facet {where}: modal must be true or false`, 0)
		end
		if spec.cancelPolicy ~= nil and spec.cancelPolicy ~= "dismiss" and spec.cancelPolicy ~= "none" then
			error(`Facet {where}: cancelPolicy must be dismiss or none`, 0)
		end
		assert(
			spec.closeButton == nil or type(spec.closeButton) == "boolean",
			"Facet UI.Popover: closeButton must be a boolean"
		)
		local chrome = spec.modal == false
		local compact = if chrome then "popover" else spec.compact or "sheet"
		if compact ~= "sheet" and compact ~= "popover" then
			error(`Facet {where}: compact must be sheet or popover`, 0)
		end

		local owner = assert(Compose.currentOwner())
		local props = ctx.props(spec, KEYS, {})
		local root: GuiObject
		if spec.trigger and spec.trigger.Parent == nil then
			root = spec.trigger
			local native = table.clone(props :: { [unknown]: unknown })
			native.Name = nil
			if next(native) ~= nil then
				runtime.decorate(root, native)
			end
		else
			root = Host.Frame(
				ctx.props(spec, KEYS, { Name = "Popover", BackgroundTransparency = 1, Size = D2.fromOffset(0, 0) })
			)
		end
		local name = ((props :: unknown) :: { Name: string? }).Name or "Popover"
		local function wanted(): boolean
			return read(spec.isPresented) == true
		end
		local lost = Compose.cell(false)
		local mounted = Compose.cell(true)
		local closing: Overlay.PopoverDismissReason? = nil
		local losing = false
		local disposed = false
		local presented = false
		local warned = false
		local function report(reason: Overlay.PopoverDismissReason)
			if spec.onDismiss then
				spec.onDismiss(reason)
			end
		end
		local function propose(nextValue: boolean, reason: Overlay.PopoverDismissReason): boolean
			local change = spec.onPresentedChange
			if change == nil then
				return false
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
		if spec.trigger then
			local trigger = spec.trigger
			local function pressed()
				if trigger.Interactable ~= false and ctx.available(trigger) then
					propose(not wanted(), "trigger")
				end
			end
			if activation.marked(trigger) then
				Compose.cleanup(activation.listen(trigger, pressed))
			else
				runtime.connect(trigger, "Activated", pressed)
			end
		end
		if node then
			local target = node
			local function check()
				local here = attached(target)
				if not here and presented and not losing then
					losing = true
					lost:set(true)
					mounted:set(false)
					losing = false
					propose(false, "anchorLost")
					closing = nil
					report("anchorLost")
					return
				end
				mounted:set(here)
			end
			runtime.connect(target, "AncestryChanged", check)
			check()
		end
		local input = surfaces.service("UserInputService")
		local preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>? = if input
				and input.GetPropertyChangedSignal
			then ctx.observe.PreferredInput(input)
			else nil
		local layerSize = Compose.cell(V2.zero)
		local rescope = layoutKit.scope(Compose, owner)
		local function locateLayer()
			if Compose.owner.isDisposed(owner) then
				return
			end
			rescope(function()
				local layer = surfaces.parent(root)
				if layer then
					local size = ctx.observe.AbsoluteSize(layer)
					Compose.watch(function(use: ComposeTypes.Use)
						layerSize:set(use(size))
					end)
				end
			end)
		end
		runtime.connect(root, "AncestryChanged", locateLayer)
		locateLayer()
		local route = Compose.formula(function(use: ComposeTypes.Use): "sheet" | "popover"
			if compact == "popover" then
				return "popover"
			end
			local width = use(layerSize).X
			local kind = if preferred then use(preferred) else nil
			return if kind == E.PreferredInput.Touch and width > 0 and width < 600 then "sheet" else "popover"
		end)
		local popoverTiming = ctx.motionTiming("popover")
		local sheetExit = ctx.metric("motion.durations.popoverSheetExit")
		local motion: Nav.MotionTiming = { enter = popoverTiming.enter, exit = popoverTiming.exit }
		Compose.watch(function(use: ComposeTypes.Use)
			motion.exit = if use(route) == "sheet" then sheetExit else popoverTiming.exit
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			if read(spec.isPresented, use) ~= true then
				lost:set(false)
			end
		end)
		local condition = function(use: ComposeTypes.Use): boolean
			local want = read(spec.isPresented, use) == true
			local ready = use(mounted)
			if dynamicSource ~= nil and want then
				local liveNode, liveRect = parseSource(read(dynamicSource, use), true)
				if liveNode ~= nil then
					ready = attached(liveNode)
				else
					ready = liveRect ~= nil
				end
			elseif want and not ready and not warned and node ~= nil then
				warned = true
				warn(`Facet {where}: the source node '{node.Name}' is not mounted yet; the popover waits for it`)
			end
			return want and ready and not use(lost)
		end
		local function anchored(phase: Nav.PresencePhase?): Frame
			local liveNode, liveRect = node, rect
			if dynamicSource ~= nil then
				liveNode, liveRect = parseSource(read(dynamicSource), true)
			end
			return panelBuilder()(spec, root, name, phase, popoverTiming, preferred, liveNode, liveRect, propose)
		end
		local function sheeted(phase: Nav.PresencePhase?): Frame
			local build = assert(surfaces.sheetModal, "Facet UI.Popover requires the Sheet surface")
			local sheetSpec: NavigationProps.SheetSpec = {
				isPresented = Compose.cell(true),
				detent = Compose.cell("hug"),
				detents = { "hug" },
				title = spec.title,
				closeButton = if spec.cancelPolicy == "none" then false else spec.closeButton,
				content = spec.content,
			}
			local modal = build(sheetSpec, function(reason: string): boolean
				if spec.cancelPolicy == "none" then
					return false
				end
				return propose(false, if reason == "outside" then "outside" else "cancel")
			end, phase)
			modal:SetAttribute("FacetRoute", "sheet")
			return modal
		end
		local activeModal: Frame? = nil
		local previousRect: Overlay.Rect? = nil
		local outsideTouch: InputObject? = nil
		local resetRect: RBXScriptConnection? = nil
		local frames = ctx.config.services.RunService
		if input then
			Compose.cleanup(
				outsidePress.observe(ctx, function(event: InputObject, _processed: boolean, phase: "Begin" | "End")
					if phase == "Begin" then
						local box = previousRect
						if
							box
							and event.UserInputType == E.UserInputType.Touch
							and activeModal
							and ctx.available(activeModal)
						then
							local point = event.Position
							if
								point.X < box.x - 24
								or point.X > box.x + box.w + 24
								or point.Y < box.y - 24
								or point.Y > box.y + box.h + 24
							then
								outsideTouch = event
							end
						end
					elseif event == outsideTouch then
						outsideTouch = nil
						if
							event.UserInputState ~= E.UserInputState.Cancel
							and wanted()
							and activeModal
							and ctx.available(activeModal)
							and spec.cancelPolicy ~= "none"
						then
							propose(false, "outside")
						end
					end
				end)
			)
		end
		Compose.cleanup(function()
			if resetRect then
				resetRect:Disconnect()
			end
		end)
		local gui = surfaces.service("GuiService")
		local pending: { string }? = nil
		local function pathTo(target: Instance?, base: Instance): { string }?
			local path: { string } = {}
			local at = target
			while at and at ~= base do
				table.insert(path, 1, at.Name)
				at = at.Parent
			end
			return if at == base then path else nil
		end
		surfaces.attach(root, {
			surfaces.overlay(root, condition, function(phase: Nav.PresencePhase?)
				presented = true
				Compose.cleanup(function()
					presented = false
					if losing then
						return
					end
					if disposed or Compose.owner.isDisposed(owner) then
						closing = nil
						report("cancel")
						return
					end
					local reason: Overlay.PopoverDismissReason = closing or "cancel"
					closing = nil
					if wanted() and not lost:peek() then
						propose(false, "cancel")
						closing = nil
						report("cancel")
					else
						report(reason)
					end
				end)
				return Host.Folder "PopoverRoute" {
					Compose.keyed({
						from = function(use: ComposeTypes.Use): { string }
							return { use(route) }
						end,
						render = function(item: ComposeTypes.ReadOnlyValue<string>): Instance
							local modal = if item:peek() == "sheet" then sheeted(phase) else anchored(phase)
							activeModal = modal
							Compose.cleanup(function()
								if
									wanted()
									and preferred
									and preferred:peek() == E.PreferredInput.Touch
									and item:peek() == "popover"
								then
									local panel = modal:FindFirstChild("Panel", true)
									if panel and panel:IsA("GuiObject") then
										local at, size = panel.AbsolutePosition, panel.AbsoluteSize
										previousRect = { x = at.X, y = at.Y, w = size.X, h = size.Y }
										if resetRect then
											resetRect:Disconnect()
										end
										if frames then
											resetRect = frames.PreRender:Connect(function()
												previousRect = nil
												if resetRect then
													resetRect:Disconnect()
													resetRect = nil
												end
											end)
										end
									end
								end
							end)
							local restore = pending
							pending = nil
							if restore and gui then
								local found: Instance? = modal
								for _, part in restore do
									found = if found then found:FindFirstChild(part, true) else nil
								end
								if found and found:IsA("GuiObject") then
									local target: GuiObject? = found
									local function land()
										if target and target:FindFirstAncestorWhichIsA("LayerCollector") then
											ctx.selection.set(target)
											target = nil
										end
									end
									land()
									if target then
										runtime.connect(modal, "AncestryChanged", land)
									end
								end
							end
							Compose.cleanup(function()
								if gui and not disposed then
									local body = modal:FindFirstChild("Body", true)
										or modal:FindFirstChild("SheetContent", true)
									local path = if body then pathTo(ctx.selection.get(), body) else nil
									if path and #path > 0 then
										pending = { path[#path] }
									end
								end
							end)
							return modal
						end,
					}),
				}
			end, { motion = motion }),
		})
		Compose.cleanup(function()
			disposed = true
		end)
		return root
	end)
end
