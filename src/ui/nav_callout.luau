--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local NavigationProps = require("./navigation_props")
local surfaceParts = require("./nav_surface_parts")

local panelModule: typeof(require("./nav_callout_panel"))? = nil

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	kit: surfaceParts.SurfaceParts
): ()
	local Host, Compose, runtime, read = ctx.Host, ctx.Compose, ctx.runtime, ctx.read
	local E = ctx.types.Enum
	type CalloutRegistration = { id: number, eligible: ComposeTypes.ReadOnlyValue<boolean>, priority: number }
	local callouts = Compose.cell<<{ CalloutRegistration }>>({})
	local nextCallout = 0

	local buildPanel: typeof(assert(panelModule)(ctx, UI, surfaces, kit))? = nil
	local function panelBuilder()
		local build = buildPanel
		if build == nil then
			local factory = panelModule or require("./nav_callout_panel")
			panelModule = factory
			local made = factory(ctx, UI, surfaces, kit)
			buildPanel = made
			return made
		end
		return build
	end

	UI.Callout = ctx.construct("Callout", function(spec: NavigationProps.CalloutSpec): Frame
		assert(type(spec.onRetire) == "function", "Callout requires onRetire")
		assert(spec.anchor, "Callout requires a native anchor")
		local where = "UI.Callout"
		parts.checkMedia(where, spec.media)
		local actionCount = parts.checkActions(ctx, where, spec.actions, 2)
		local dynamicActions = parts.readable(ctx, spec.actions)
		if spec.closeButton ~= nil and type(spec.closeButton) ~= "boolean" then
			error(`Facet {where}: closeButton must be true or false`, 0)
		end
		if spec.title ~= nil and not parts.bound(ctx, spec.title, "string") then
			error(`Facet {where}: title must be a string or a bound string`, 0)
		end
		local steps = spec.steps
		if steps ~= nil then
			local index = if type(steps) == "table" then steps.index else nil
			local count = if type(steps) == "table" then steps.count else nil
			local function whole(value: unknown): boolean
				return type(value) == "number" and value == math.floor(value) and value < math.huge
			end
			if
				type(index) ~= "number"
				or type(count) ~= "number"
				or not whole(index)
				or not whole(count)
				or index < 1
				or index > count
			then
				error(`Facet {where}: steps must be \{ index, count } with whole numbers 1 <= index <= count`, 0)
			end
		end
		if
			spec.content == nil
			and spec.title == nil
			and spec.media == nil
			and steps == nil
			and not dynamicActions
			and actionCount == 0
		then
			error(`Facet {where}: nothing to show. Supply content, or a title, media, steps or actions`, 0)
		end
		local input = surfaces.service("UserInputService")
		local preferred = if input and input.GetPropertyChangedSignal then ctx.observe.PreferredInput(input) else nil
		local calloutOwner = assert(Compose.currentOwner())
		local retired = Compose.cell(false)
		local function compactFallback(node: GuiObject): GuiObject?
			local cursor: Instance? = node.Parent
			while cursor ~= nil do
				if cursor.Name == "Form1" then
					local region = cursor.Parent
					if region ~= nil then
						local form2 = region:FindFirstChild("Form2")
						if form2 ~= nil and form2:IsA("GuiObject") then
							return form2
						end
					end
					return nil
				end
				cursor = cursor.Parent
			end
			return nil
		end
		local primaryAvailable = surfaces.available(spec.anchor)
		local fallbackNode = Compose.cell<<GuiObject?>>(compactFallback(spec.anchor))
		local fallbackReady = Compose.cell(false)
		local fallbackScope: ComposeTypes.Owner? = nil
		local function trackFallback()
			if Compose.owner.isDisposed(calloutOwner) then
				return
			end
			local nextFallback = compactFallback(spec.anchor)
			if nextFallback == fallbackNode:peek() and (nextFallback == nil or fallbackScope ~= nil) then
				return
			end
			if fallbackScope ~= nil then
				Compose.owner.dispose(fallbackScope)
				fallbackScope = nil
			end
			fallbackNode:set(nextFallback)
			if nextFallback == nil then
				fallbackReady:set(false)
				return
			end
			local scope = Compose.owner.createChild(calloutOwner)
			fallbackScope = scope
			Compose.withOwner(scope, function()
				local avail = surfaces.available(nextFallback)
				Compose.watch(function(use: ComposeTypes.Use)
					fallbackReady:set(use(avail))
				end)
			end)
		end
		runtime.connect(spec.anchor, "AncestryChanged", trackFallback)
		trackFallback()
		local activeAnchor = Compose.formula(function(use: ComposeTypes.Use): GuiObject
			if use(primaryAvailable) then
				return spec.anchor
			end
			local fallback = use(fallbackNode)
			if fallback ~= nil and use(fallbackReady) then
				return fallback
			end
			return spec.anchor
		end)
		local anchorAvailable = Compose.formula(function(use: ComposeTypes.Use): boolean
			return use(primaryAvailable) or (use(fallbackNode) ~= nil and use(fallbackReady))
		end)
		local eligible = Compose.formula(function(use: ComposeTypes.Use)
			return use(anchorAvailable)
				and not use(retired)
				and read(spec.isPresented, use) ~= false
				and read(spec.seen, use) ~= true
				and read(spec.featureUsed, use) ~= true
				and (spec.afterSessions == nil or (read<<number?>>(spec.sessions, use) or 0) >= spec.afterSessions)
		end)
		nextCallout += 1
		local registration: CalloutRegistration =
			{ id = nextCallout, eligible = eligible, priority = spec.priority or 0 }
		local registered = table.clone(callouts:peek())
		table.insert(registered, registration)
		callouts:set(registered)
		Compose.cleanup(function()
			local next: { CalloutRegistration } = {}
			for _, entry in callouts:peek() do
				if entry ~= registration then
					table.insert(next, entry)
				end
			end
			callouts:set(next)
		end)
		local visible = Compose.formula(function(use: ComposeTypes.Use)
			local active: CalloutRegistration?
			for _, entry in use(callouts) do
				if use(entry.eligible) and (not active or entry.priority > active.priority) then
					active = entry
				end
			end
			return active == registration
		end)
		local root = kit.empty(spec, {
			"anchor",
			"content",
			"dismissLabel",
			"edge",
			"align",
			"tail",
			"priority",
			"seen",
			"sessions",
			"afterSessions",
			"featureUsed",
			"onRetire",
			"onShow",
			"onHide",
			"isPresented",
			"title",
			"media",
			"steps",
			"actions",
			"closeButton",
		}, "Callout")
		local plate: Instance? = nil
		local function retire(reason: Nav.CalloutRetirement): ()
			if retired:peek() or Compose.owner.isDisposed(calloutOwner) then
				return
			end
			local gui = ctx.config.guiService
			local current = if gui then ctx.selection.get() else nil
			if
				gui
				and plate
				and current
				and current:IsDescendantOf(plate)
				and spec.anchor.Selectable
				and spec.anchor.Parent
			then
				ctx.selection.set(spec.anchor)
			end
			retired:set(true)
			spec.onRetire(reason)
		end
		local function dismissed()
			retire("dismissed")
		end
		Compose.watch(function(use: ComposeTypes.Use)
			if read(spec.featureUsed, use) == true then
				retire("featureUsed")
			elseif read(spec.seen, use) == true then
				retire("seen")
			end
		end)
		local short = ctx.metric("motion.fast")
		local timing: Nav.MotionTiming = { enter = short, exit = short }
		local initialFallback = fallbackNode:peek()
		local overlayAnchor: GuiObject = if initialFallback ~= nil
				and initialFallback.Parent ~= nil
				and initialFallback.Parent:IsA("GuiObject")
			then initialFallback.Parent
			elseif initialFallback ~= nil then root
			else spec.anchor
		surfaces.attach(root, {
			surfaces.overlay(overlayAnchor, visible, function(phase: Nav.PresencePhase?)
				local settled = Compose.cell(false)
				local presence = surfaces.appearance(phase, timing, settled)
				if spec.onShow then
					local ok: boolean, failure: unknown = pcall(spec.onShow)
					if not ok then
						if ctx.config.onError then
							ctx.config.onError(failure)
						else
							warn(`Facet UI.Callout: onShow failed: {tostring(failure)}`)
						end
					end
				end
				Compose.cleanup(function()
					if spec.onHide then
						spec.onHide(if retired:peek() then "retired" else "hidden")
					end
				end)
				local primaryPos, primarySize =
					ctx.observe.AbsolutePosition(spec.anchor), ctx.observe.AbsoluteSize(spec.anchor)
				local fb = fallbackNode:peek()
				local fbPos = if fb ~= nil then ctx.observe.AbsolutePosition(fb) else nil
				local fbSize = if fb ~= nil then ctx.observe.AbsoluteSize(fb) else nil
				local function followed(
					primary: ComposeTypes.ReadOnlyValue<Vector2>,
					fallback: ComposeTypes.ReadOnlyValue<Vector2>?
				): ComposeTypes.ReadOnlyValue<Vector2>
					return Compose.formula(function(use: ComposeTypes.Use): Vector2
						if not use(primaryAvailable) and fallback ~= nil and use(fallbackReady) then
							return use(fallback)
						end
						return use(primary)
					end)
				end
				local position, size = followed(primaryPos, fbPos), followed(primarySize, fbSize)
				local panel, arrow, actionButtons = panelBuilder()(
					spec,
					dynamicActions,
					presence,
					settled,
					position,
					size,
					activeAnchor,
					preferred,
					retire,
					dismissed
				)
				local gui = ctx.config.guiService
				plate = panel
				if gui then
					local anchor = spec.anchor
					local selection = ctx.selection.observe()
					local panelAt = ctx.observe.AbsolutePosition(panel)
					local linked: ("Down" | "Up")? = nil
					local linkedTarget: GuiObject? = nil
					local function unlink()
						if linked == "Down" and anchor.NextSelectionDown == linkedTarget then
							runtime.host.render.setProperty(anchor, "NextSelectionDown", nil)
						elseif linked == "Up" and anchor.NextSelectionUp == linkedTarget then
							runtime.host.render.setProperty(anchor, "NextSelectionUp", nil)
						end
						linked, linkedTarget = nil, nil
					end
					local rebuilt = Compose.cell(0)
					local leaving: Instance? = nil
					runtime.connect(panel, "DescendantAdded", function()
						leaving = nil
						rebuilt:set(rebuilt:peek() + 1)
					end)
					runtime.connect(panel, "DescendantRemoving", function(node: Instance)
						if linkedTarget and (node == linkedTarget or linkedTarget:IsDescendantOf(node)) then
							leaving = linkedTarget
							rebuilt:set(rebuilt:peek() + 1)
						end
					end)
					Compose.watch(function(use: ComposeTypes.Use)
						use(rebuilt)
						local below = use(panelAt).Y > anchor.AbsolutePosition.Y
						local direction: "Down" | "Up" = if below then "Down" else "Up"
						local candidates: { parts.Candidate } = {}
						for _, action in parts.readActions(ctx, where, spec.actions, 2, use) do
							local candidate: parts.Candidate =
								{ id = action.id, role = action.role, usable = parts.usable(ctx, action, use) }
							table.insert(candidates, candidate)
						end
						local preferred = parts.initialAction(candidates)
						local chosen = if preferred then actionButtons[preferred] else nil
						local found = (if chosen then surfaces.firstSelectable(chosen) else nil)
							or surfaces.firstSelectable(panel)
						local target = if found == leaving then nil else found
						if linked ~= direction or linkedTarget ~= target then
							unlink()
							local existing = if below then anchor.NextSelectionDown else anchor.NextSelectionUp
							if target and existing == nil then
								if below then
									anchor.NextSelectionDown = target
								else
									anchor.NextSelectionUp = target
								end
								linked, linkedTarget = direction, target
							end
						end
					end)
					Compose.cleanup(function()
						unlink()
						local current = ctx.selection.get()
						if current and current:IsDescendantOf(panel) then
							ctx.selection.set(if anchor.Selectable and anchor.Parent then anchor else nil)
						end
					end)
					ctx.action(
						panel,
						"CalloutBack",
						{ E.KeyCode.Escape, E.KeyCode.ButtonB },
						function(use: ComposeTypes.Use): boolean
							local current = use(selection)
							return current ~= nil and current:IsDescendantOf(panel)
						end,
						dismissed,
						{ priority = 2000 }
					)
				end
				local overlayRoot = if arrow then Host.Folder "CalloutOverlay" { panel, table.unpack(arrow) } else panel
				surfaces.keep(spec.content)
				return overlayRoot
			end, { motion = timing }),
		})
		return root
	end)
end
