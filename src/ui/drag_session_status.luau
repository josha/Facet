--!strict
local Types = require("./types")
local EngineTypes = require("./engine_types")
local Drag = require("./drag_types")
local Targets = require("./drag_session_targets")

type StatusPanel = {
	frame: GuiObject,
	label: TextLabel,
	input: (Types.Use?) -> "Touch" | "Gamepad" | "KeyboardAndMouse",
	stop: () -> (),
}

return function(
	ctx: Types.Context,
	service: Drag.Service,
	targets: { [Instance]: Drag.RegisteredTarget },
	active: () -> Drag.Session?,
	ghosts: Targets.GhostKit
): Targets.StatusKit
	local Compose, V2, D2 = ctx.Compose, ctx.types.Vector2, ctx.types.UDim2
	local frameOf, toLocal, localPoint = ghosts.frameOf, ghosts.toLocal, ghosts.localPoint
	local function cancelAction(node: Instance, cancels: (Drag.Session) -> boolean)
		local E = ctx.types.Enum
		ctx.action(node, "DragCancel", { E.KeyCode.Escape, E.KeyCode.ButtonB }, function(use)
			local session = use(service.state)
			return session ~= nil and cancels(session)
		end, function()
			service.finish(false, "Cancelled")
		end, { priority = 250 })
	end
	local function raise(session: Drag.Session)
		local label, ghost = session.status, session.ghost
		local panel = label and label.Parent
		if not label or not ghost or not panel or not panel:IsA("GuiObject") then
			return
		end
		local top = ghost.ZIndex
		for _, node in ghost:GetDescendants() do
			if node:IsA("GuiObject") or node:IsA("Path2D") then
				top = math.max(top, node.ZIndex)
			end
		end
		if panel.ZIndex ~= top + 1 then
			panel.ZIndex = top + 1
		end
		if label.ZIndex ~= top + 2 then
			label.ZIndex = top + 2
		end
	end

	local function placeStatus(session: Drag.Session)
		local label = session.status
		local panel = label and label.Parent
		if not label or not panel or not panel:IsA("GuiObject") or active() ~= session then
			return
		end
		if not panel.Visible and session.mode ~= "armed" then
			return
		end
		local layer = panel.Parent
		if not layer or not layer:IsA("GuiBase2d") then
			return
		end
		local destination = session.target and targets[session.target]
		local anchor = destination and (destination.focusTarget or session.target)
		local held = session.source
		local camera = ctx.config.services.Workspace and ctx.config.services.Workspace.CurrentCamera
		local projected: Vector2? = nil
		local gui = ctx.config.guiService
		if session.spec.world and camera and not held:IsA("GuiObject") then
			local pivot = held:GetPivot().Position
			local viewport, visible = camera:WorldToViewportPoint(pivot)
			if visible then
				local inset = if layer:IsA("ScreenGui")
						and not layer.IgnoreGuiInset
						and gui
					then gui:GetGuiInset()
					else V2.zero
				projected = V2.new(viewport.X, viewport.Y) - inset
			end
		end
		local point = projected
			or session.position
			or (if anchor and anchor:IsA("GuiObject") then anchor.AbsolutePosition else session.origin)
		local panelOrigin, panelScale = frameOf(panel)
		local at = toLocal(panelOrigin, panelScale, point)
		local origin = layer.AbsolutePosition
		local boundsAt = toLocal(panelOrigin, panelScale, origin + layer.AbsoluteSize)
		local sizeAt = toLocal(panelOrigin, panelScale, origin + panel.AbsoluteSize)
		local size = V2.new(sizeAt.X.Offset, sizeAt.Y.Offset)
		local bounds = V2.new(boundsAt.X.Offset, boundsAt.Y.Offset)
		local gap = ctx.metric("space.s")
		local ghost = session.ghost
		if session.mode == "armed" and ghost then
			local preview = session.armedPreview
			local origin = if preview
					and preview.Parent
					and (session.target == nil or rawequal(session.target, session.source))
				then preview.AbsolutePosition
				else point
			local pickup = localPoint(ghost, origin)
			local extent = assert(session.previewSize)
			local beside = if anchor
					and anchor:IsA("GuiObject")
					and not rawequal(session.target, session.source)
				then anchor
				else nil
			local x = pickup.X.Offset + gap
			local y = pickup.Y.Offset + gap
			if beside then
				local edge = localPoint(ghost, beside.AbsolutePosition + beside.AbsoluteSize)
				x = edge.X.Offset + gap
				y = pickup.Y.Offset - extent.Y - size.Y - gap * 3
				if y < gap and edge.Y.Offset + extent.Y + size.Y + gap * 3 <= bounds.Y then
					y = edge.Y.Offset + gap
				end
			end
			if ghost.AnchorPoint ~= V2.zero then
				ghost.AnchorPoint = V2.zero
			end
			local nextGhostPosition = D2.fromOffset(
				math.clamp(x, gap, math.max(gap, bounds.X - extent.X - gap)),
				math.clamp(y, gap, math.max(gap, bounds.Y - extent.Y - size.Y - gap * 3))
			)
			if ghost.Position ~= nextGhostPosition then
				ghost.Position = nextGhostPosition
			end
			at = D2.fromOffset(
				nextGhostPosition.X.Offset - gap,
				nextGhostPosition.Y.Offset + extent.Y + gap - ctx.metric("targetSizes.minimum")
			)
		end
		local constraint = assert(label:FindFirstChildWhichIsA("UISizeConstraint"))
		local nextMax = V2.new(math.max(1, math.min(280, bounds.X - gap * 4)), math.huge)
		if constraint.MaxSize ~= nextMax then
			constraint.MaxSize = nextMax
		end
		local nextPanelPosition = D2.fromOffset(
			math.clamp(at.X.Offset + gap, gap, math.max(gap, bounds.X - size.X - gap)),
			math.clamp(at.Y.Offset + ctx.metric("targetSizes.minimum"), gap, math.max(gap, bounds.Y - size.Y - gap))
		)
		if panel.Position ~= nextPanelPosition then
			panel.Position = nextPanelPosition
		end
	end

	local placing: { [Drag.Session]: boolean } = {}
	local placement: RBXScriptConnection? = nil
	local function schedulePlacement(session: Drag.Session)
		local frames = ctx.config.services.RunService
		if frames == nil then
			placeStatus(session)
			return
		end
		placing[session] = true
		if placement == nil then
			placement = (frames.PreRender or frames.Heartbeat):Connect(function()
				if placement then
					placement:Disconnect()
					placement = nil
				end
				local queued = placing
				placing = {}
				for queuedSession in queued do
					placeStatus(queuedSession)
				end
			end)
		end
	end

	local function unschedulePlacement(session: Drag.Session)
		placing[session] = nil
		if placement and next(placing) == nil then
			placement:Disconnect()
			placement = nil
		end
	end

	local function updateStatus(session: Drag.Session)
		local label = session.status
		local panel = label and label.Parent
		if not label or not panel or not panel:IsA("GuiObject") then
			return
		end
		local text: string = if session.spec.statusLabels == false
			then ""
			elseif session.pending then "Waiting for confirmation…"
			elseif session.accepted then ({ move = "Move", copy = "Copy", apply = "Apply" })[session.operation]
			elseif session.target then session.reason or "Cannot drop here"
			elseif session.mode == "armed" then "Choose a destination"
			else "Cannot drop here"
		if
			session.spec.statusLabels ~= false
			and session.accepted
			and session.target
			and targets[session.target].label
			and not session.pending
		then
			text ..= " to " .. ctx.read<<string>>(assert(targets[session.target].label))
		end
		if session.mode == "armed" and not session.pending then
			local input = assert(session.effectiveInput)(nil)
			text ..= if text ~= "" then " · " else ""
			text ..= if input == "Gamepad"
				then "A: drop · B: cancel"
				elseif input == "Touch" then "Tap a destination"
				else "Enter: drop · Esc: cancel · Tab: destination"
			if input == "Gamepad" and session.spec.navigationHint then
				text ..= " · " .. session.spec.navigationHint
			end
		end
		if label.Text ~= text then
			label.Text = text
		end
		local nextVisible = text ~= ""
			and (session.pending or session.mode == "armed" or not session.accepted or session.operation ~= "move")
		if panel.Visible ~= nextVisible then
			panel.Visible = nextVisible
		end
		if not nextVisible and session.mode ~= "armed" then
			return
		end
		schedulePlacement(session)
	end
	local panels: { [GuiBase2d]: StatusPanel } = {}
	local function release()
		for layer, panel in panels do
			panels[layer] = nil
			panel.stop()
		end
	end
	local function statusPanel(layer: GuiBase2d, includeCancel: boolean?): StatusPanel
		local label: TextLabel? = nil
		local shell: Frame? = nil
		local input: ((Types.Use?) -> "Touch" | "Gamepad" | "KeyboardAndMouse")? = nil
		local stop = ctx.runtime.mount(function()
			local effective = ctx.effectiveInput()
			input = effective
			local text = ctx.styled(
				ctx.Host.TextLabel {
					Name = "DragStatusText",
					Size = D2.fromOffset(0, 0),
					AutomaticSize = ctx.types.Enum.AutomaticSize.XY,
					TextWrapped = true,
					Text = "Choose a destination",
					ZIndex = 1002,
					ctx.Host.UISizeConstraint {
						MaxSize = V2.new(math.max(1, math.min(280, layer.AbsoluteSize.X - 32)), math.huge),
					},
				},
				"text"
			)
			label = text
			Compose.watch(function(use)
				effective(use)
				local session = active()
				if session and session.status == text then
					updateStatus(session)
				end
			end)
			local attributes: EngineTypes.Attributes = { FacetDragFeedback = true }
			local panelProps: Types.FrameProps = {
				Name = "DragStatus",
				Size = D2.fromOffset(0, 0),
				AutomaticSize = ctx.types.Enum.AutomaticSize.XY,
				ZIndex = 1001,
				Attributes = attributes,
				ctx.Host.UIPadding {
					PaddingTop = ctx.types.UDim.new(0, ctx.metric("space.s")),
					PaddingBottom = ctx.types.UDim.new(0, ctx.metric("space.s")),
					PaddingLeft = ctx.types.UDim.new(0, ctx.metric("space.s")),
					PaddingRight = ctx.types.UDim.new(0, ctx.metric("space.s")),
				},
				text,
			}
			local made = ctx.styled(ctx.Host.Frame(panelProps), "tooltip")
			if includeCancel then
				cancelAction(made, function(session)
					return session.spec.world == nil
				end)
			end
			shell = made
			return made
		end, layer)
		return { frame = assert(shell), label = assert(label), input = assert(input), stop = stop }
	end
	local function attach(session: Drag.Session)
		local source, spec = session.source, session.spec
		local statusSource = if spec.world then spec.world.focusTarget else source
		local layer: GuiBase2d? = statusSource:FindFirstAncestorWhichIsA("LayerCollector")
		local stopScreen: (() -> ())? = nil
		if spec.world and (layer == nil or not layer:IsA("ScreenGui")) then
			local overlay = ctx.config.overlayParent
			if overlay and overlay:IsA("GuiBase2d") then
				layer = overlay
			else
				local players = ctx.config.services.Players
				local player = players and players.LocalPlayer
				local playerGui = player and player:FindFirstChildWhichIsA("PlayerGui")
				if playerGui then
					local screen: ScreenGui? = nil
					local stop = ctx.runtime.mount(function()
						local made = ctx.Host.ScreenGui {
							Name = "FacetWorldDragStatus",
							ResetOnSpawn = false,
							DisplayOrder = 1000,
						}
						screen = made
						return made
					end, playerGui)
					stopScreen = stop
					layer = screen
				end
			end
		end
		if layer then
			local panel: StatusPanel
			if spec.world then
				local made = statusPanel(layer)
				panel = made
				session.stopStatus = function()
					made.stop()
					if stopScreen then
						stopScreen()
					end
				end
			else
				local cached = panels[layer]
				if cached == nil or cached.frame.Parent ~= layer then
					cached = statusPanel(layer, true)
					panels[layer] = cached
				end
				local shown = cached
				panel = shown
				shown.frame.Visible = true
				session.stopStatus = function()
					shown.frame.Visible = false
				end
			end
			session.status = panel.label
			session.effectiveInput = panel.input
			updateStatus(session)
		elseif not spec.world then
			local cancelScope = Compose.createRootOwner(function()
				cancelAction(source, function(active)
					return active.source == source
				end)
			end, ctx.runtime.reactor)
			session.stopStatus = cancelScope.dispose
		end
	end
	return {
		attach = attach,
		update = updateStatus,
		raise = raise,
		unschedule = unschedulePlacement,
		release = release,
	}
end
