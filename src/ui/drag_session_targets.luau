--!strict
local Types = require("./types")
local Drag = require("./drag_types")

export type TargetSet = {
	targets: { [Instance]: Drag.RegisteredTarget },
	available: (Instance) -> boolean,
	ancestor: (Instance?) -> Instance?,
	hitTest: (Vector2) -> (Instance?, RaycastResult?),
	validate: (Instance, Drag.Proposal) -> (boolean, string?),
	outline: (Instance) -> UIStroke | Highlight,
	add: (Instance, Drag.RegisteredTarget, GuiObject?) -> (),
	remove: (Instance, GuiObject?) -> (),
	autoscroll: (Drag.Session, number) -> (),
	follow: () -> (),
	unfollow: () -> (),
}
export type GhostKit = {
	frameOf: (GuiObject) -> (Vector2, number),
	toLocal: (Vector2, number, Vector2) -> UDim2,
	localPoint: (GuiObject, Vector2) -> UDim2,
	release: (Drag.Session, boolean?, () -> ()) -> (),
	lift: (Drag.Session, GuiObject, GuiObject?, number, Vector2) -> (),
	land: (
		Drag.Session,
		Drag.RegisteredTarget,
		Instance,
		Drag.Proposal,
		(Drag.Session, Instance) -> (),
		() -> ()
	) -> boolean,
	replace: (Drag.Session, GuiObject, ScrollingFrame, UDim2?) -> (),
}
export type StatusKit = {
	attach: (Drag.Session) -> (),
	update: (Drag.Session) -> (),
	raise: (Drag.Session) -> (),
	unschedule: (Drag.Session) -> (),
	release: () -> (),
}

return function(ctx: Types.Context, service: Drag.Service, active: () -> Drag.Session?): TargetSet
	local Compose, V2 = ctx.Compose, ctx.types.Vector2
	local targets: { [Instance]: Drag.RegisteredTarget } = {}
	local guiTargets: { [GuiObject]: Drag.RegisteredTarget } = {}
	local worldTargetCount = 0
	local proxies: { [Instance]: Instance } = {}
	local function ancestor(node: Instance?): Instance?
		while node do
			local session = active()
			local target = proxies[node] or node
			local spec = targets[target]
			local pass = session and spec and spec.passThrough and spec.passThrough(session.payload)
			if
				session
				and spec
				and spec.collectionAxis
				and session.mode == "pointer"
				and session.position
				and target:IsA("GuiObject")
			then
				local position = session.position
				local axis = spec.collectionAxis
				local gui = target
				local extent = if axis == "X" then gui.AbsoluteSize.X else gui.AbsoluteSize.Y
				local offset = if axis == "X"
					then position.X - gui.AbsolutePosition.X
					else position.Y - gui.AbsolutePosition.Y
				local parent = target.Parent
				while parent and not targets[parent] do
					parent = parent.Parent
				end
				pass = pass or (parent ~= nil and (offset < extent * 0.25 or offset > extent * 0.75))
			end
			if spec and not pass then
				return target
			end
			node = node.Parent
		end
		return nil
	end
	local visibilityKinds: { [Instance]: number } = setmetatable({}, { __mode = "ks" })
	local readProperty = assert(ctx.runtime.host.observation).readProperty
	local function available(node: Instance): boolean
		local parent = node.Parent
		if parent == nil then
			return false
		end
		local at: Instance? = node
		while at do
			local kind = visibilityKinds[at]
			if kind == nil then
				kind = if at:IsA("GuiObject") then 1 elseif at:IsA("ScreenGui") then 2 else 0
				visibilityKinds[at] = kind
			end
			if kind == 1 and not readProperty(at, "Visible") then
				return false
			elseif kind == 2 and not readProperty(at, "Enabled") then
				return false
			end
			at = if at == node then parent else at.Parent
		end
		return true
	end
	local function contains(node: GuiObject, at: Vector2): boolean
		local origin = node.AbsolutePosition
		local size = if node:IsA("ScrollingFrame") then node.AbsoluteWindowSize else node.AbsoluteSize
		return at.X >= origin.X and at.Y >= origin.Y and at.X <= origin.X + size.X and at.Y <= origin.Y + size.Y
	end
	local function hitTest(at: Vector2): (Instance?, RaycastResult?)
		local source = assert(active()).source
		local playerGui = source:FindFirstAncestorWhichIsA("BasePlayerGui")
		local players = ctx.config.services.Players
		if playerGui == nil and players and players.LocalPlayer then
			playerGui = players.LocalPlayer:FindFirstChildWhichIsA("PlayerGui")
		end
		if playerGui then
			for _, node in playerGui:GetGuiObjectsAtPosition(at.X, at.Y) do
				local excluded, pass = false, node:GetAttribute("FacetDropPassThrough") == true
				local parent: Instance? = node
				while parent do
					if parent:GetAttribute("FacetDragFeedback") == true then
						excluded = true
						break
					end
					parent = parent.Parent
				end
				if not excluded and available(node) then
					local target = ancestor(node)
					if target then
						return target, nil
					end
					if not pass then
						if node.Active or node:IsA("GuiButton") or node:IsA("TextBox") then
							return nil, nil
						end
						local transparency: number = node:GetStyled("BackgroundTransparency")
						if transparency < 1 then
							return nil, nil
						end
					end
				end
			end
		else
			local best: GuiObject? = nil
			for target in guiTargets do
				if
					target.Parent ~= nil
					and readProperty(target, "Visible")
					and contains(target, at)
					and available(target)
					and ancestor(target) == target
				then
					local clipped = false
					local parent = target.Parent
					while parent do
						if parent:IsA("GuiObject") and parent.ClipsDescendants and not contains(parent, at) then
							clipped = true
							break
						end
						parent = parent.Parent
					end
					if not clipped and (best == nil or target:IsDescendantOf(best) or target.ZIndex > best.ZIndex) then
						best = target
					end
				end
			end
			if best then
				return best, nil
			end
		end
		if worldTargetCount > 0 then
			local workspace = ctx.config.services.Workspace
			local camera = if workspace then workspace.CurrentCamera else nil
			if camera then
				local ray = camera:ScreenPointToRay(at.X, at.Y)
				local params = ctx.types.RaycastParams.new()
				if not source:IsA("GuiObject") then
					params.FilterDescendantsInstances = { source }
				end
				local hit = assert(workspace):Raycast(ray.Origin, ray.Direction * 10000, params)
				return if hit then ancestor(hit.Instance) else nil, hit
			end
		end
		return nil, nil
	end
	local function validate(target: Instance, proposal: Drag.Proposal): (boolean, string?)
		local session = assert(active())
		local valid = session.spec.valid
		local operations = session.spec.operations
		local spec = targets[target]
		if not spec or not available(target) then
			return false, "The destination is no longer available"
		end
		if valid and not valid() then
			return false, "The source changed"
		end
		if operations and not table.find(operations, proposal.operation) then
			return false, "This operation is not supported"
		end
		if spec.propose then
			spec.propose(session.payload, proposal)
		end
		if spec.accepts then
			return spec.accepts(session.payload, proposal)
		end
		return true, nil
	end
	local function outline(target: Instance): UIStroke | Highlight
		if target:IsA("GuiObject") then
			local stroke = ctx.Host.UIStroke {
				Name = "FacetDropOutline",
				Enabled = false,
				Thickness = function(use)
					return ctx.metric("strokes.hairline", use)
				end,
				ApplyStrokeMode = ctx.types.Enum.ApplyStrokeMode.Border,
				BorderStrokePosition = ctx.types.Enum.BorderStrokePosition.Inner,
			}
			stroke.Parent = target
			return stroke
		end
		local highlight = ctx.Host.Highlight {
			Name = "FacetDropHighlight",
			FillTransparency = 1,
			Enabled = false,
			Adornee = Compose.static(target),
			DepthMode = ctx.types.Enum.HighlightDepthMode.Occluded,
		}
		highlight.Parent = target
		return highlight
	end
	local function add(target: Instance, owned: Drag.RegisteredTarget, focusTarget: GuiObject?)
		targets[target] = owned
		if target:IsA("GuiObject") then
			guiTargets[target] = owned
		else
			worldTargetCount += 1
		end
		if focusTarget then
			proxies[focusTarget] = target
		end
	end
	local function remove(target: Instance, focusTarget: GuiObject?)
		targets[target] = nil
		if target:IsA("GuiObject") then
			guiTargets[target] = nil
		else
			worldTargetCount -= 1
		end
		if focusTarget then
			proxies[focusTarget] = nil
		end
	end
	local function autoscroll(session: Drag.Session, delta: number)
		if session.position and not session.pending then
			local node = session.target
			local destination = if node then targets[node] else nil
			if destination and destination.autoscroll == false then
				return
			end
			if node and destination and destination.scroll then
				if destination.scroll(session.position, delta) then
					return
				end
				node = node.Parent
			end
			while node do
				if node:IsA("ScrollingFrame") and node.ScrollingEnabled then
					local at = session.position - node.AbsolutePosition
					local size = node.AbsoluteWindowSize
					local function speed(p: number, extent: number)
						local edge = math.min(40, extent / 4)
						if edge <= 0 or p < 0 or p > extent then
							return 0
						end
						return if p < edge
							then -(edge - p) / edge
							elseif p > extent - edge then (p - extent + edge) / edge
							else 0
					end
					local speedX, speedY = speed(at.X, size.X), speed(at.Y, size.Y)
					local armed = session.scrollArmed or {}
					session.scrollArmed = armed
					if not armed[node] then
						local inside = at.X >= 0 and at.Y >= 0 and at.X <= size.X and at.Y <= size.Y
						armed[node] = session.source:IsDescendantOf(node) or (inside and speedX == 0 and speedY == 0)
					end
					local before = node.CanvasPosition
					local limit = node.AbsoluteCanvasSize - size
					local next = if armed[node]
						then V2.new(
							math.clamp(before.X + speedX * 600 * delta, 0, math.max(0, limit.X)),
							math.clamp(before.Y + speedY * 600 * delta, 0, math.max(0, limit.Y))
						)
						else before
					if next ~= before then
						node.CanvasPosition = next
						break
					end
				end
				node = node.Parent
			end
		end
	end
	local sessionScope: { dispose: () -> () }? = nil
	local function follow()
		if sessionScope ~= nil then
			return
		end
		local guiService = ctx.config.guiService
		if guiService == nil then
			return
		end
		sessionScope = Compose.createRootOwner(function()
			local selected = ctx.selection.observe()
			Compose.watch(function(use)
				local target = use(selected)
				local session = active()
				if session ~= nil and session.mode == "armed" and session.spec.world == nil then
					service.hover(ancestor(target), nil)
				end
			end)
		end, ctx.runtime.reactor)
	end
	local function unfollow()
		if sessionScope ~= nil then
			local scope = sessionScope
			sessionScope = nil
			scope.dispose()
		end
	end
	return {
		targets = targets,
		available = available,
		ancestor = ancestor,
		hitTest = hitTest,
		validate = validate,
		outline = outline,
		add = add,
		remove = remove,
		autoscroll = autoscroll,
		follow = follow,
		unfollow = unfollow,
	}
end
