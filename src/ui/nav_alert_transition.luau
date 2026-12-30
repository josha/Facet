--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local materialize = require("./materialize")
local ComposeTypes = require("../vendor/compose/src/core")
local arrival = require("./overlay_arrival")

return function(
	ctx: Types.Context,
	surfaces: Nav.Surfaces,
	transition: Nav.SourceTransition,
	phase: Nav.PresencePhase,
	modal: Frame,
	panel: Frame,
	layout: GuiObject,
	offer: ComposeTypes.ReadOnlyValue<Vector2>,
	fullScreen: boolean,
	maxWidth: number?,
	reduce: (ComposeTypes.Use?) -> boolean
)
	local Compose, runtime, read = ctx.Compose, ctx.runtime, ctx.read
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local ready = Compose.cell(false)
	local source: GuiObject? = read<<GuiObject?>>(transition.source)
	local sourcePosition: ComposeTypes.ReadOnlyValue<Vector2> = if source
		then ctx.observe.AbsolutePosition(source)
		else Compose.cell(V2.zero)
	local sourceSize: ComposeTypes.ReadOnlyValue<Vector2> = if source
		then ctx.observe.AbsoluteSize(source)
		else Compose.cell(V2.zero)
	local origin = ctx.observe.AbsolutePosition(modal)
	local arrived = arrival.ready(phase)
	local progress = runtime.tween(function(use: ComposeTypes.Use)
		return if use(phase.exiting) then 0 elseif use(ready) and (arrived == nil or use(arrived)) then 1 else 0
	end, { seconds = transition.seconds or ctx.metric("motion.normal"), ease = transition.ease })
	local function amount(use: ComposeTypes.Use): number
		return if reduce(use) then 1 else use(progress)
	end
	if fullScreen then
		local sourceParent = if source then ctx.observe.Parent(source) else Compose.cell<<Instance?>>(nil)
		local corner = ctx.Host.UICorner { CornerRadius = ctx.types.UDim.new(0, 0) }
		local sourceCorner = if source then source:FindFirstChildWhichIsA("UICorner") else nil
		local radius = if sourceCorner then sourceCorner.CornerRadius.Offset else 12
		local snapshot = if source then source:Clone() else nil
		if snapshot then
			runtime.adopt(snapshot)
			local copies: { [Instance]: Instance } = {}
			local function match(original: Instance, clone: Instance): ()
				copies[original] = clone
				local children = clone:GetChildren()
				for _, child in original:GetChildren() do
					if child.Archivable then
						for index, candidate in children do
							if candidate.Name == child.Name and candidate.ClassName == child.ClassName then
								table.remove(children, index)
								match(child, candidate)
								break
							end
						end
					end
				end
			end
			match(assert(source), snapshot)
			for original, clone in copies do
				if original:IsA("ViewportFrame") and clone:IsA("ViewportFrame") then
					local camera = original.CurrentCamera
					local copied: Instance? = if camera then copies[camera] else nil
					local linked: Camera? = if copied and copied:IsA("Camera")
						then copied
						elseif camera and not camera:IsDescendantOf(assert(source)) then camera
						else nil
					runtime.host.render.setProperty(clone, "CurrentCamera", linked)
				end
			end
			local nodes = snapshot:GetDescendants()
			table.insert(nodes, snapshot)
			for _, node in nodes do
				if node:IsA("GuiObject") then
					node.Interactable, node.Active, node.Selectable = false, false, false
				elseif node:IsA("UIDragDetector") then
					node.Enabled = false
				elseif node:IsA("InputContext") then
					node.Enabled = false
				end
			end
			runtime.decorate(snapshot, {
				Name = "SourceSnapshot",
				AnchorPoint = V2.zero,
				Position = D2.fromOffset(0, 0),
				Size = function(use: ComposeTypes.Use)
					local extent = use(sourceSize)
					return D2.fromOffset(extent.X, extent.Y)
				end,
				AutomaticSize = E.AutomaticSize.None,
			})
			surfaces.attach(panel, {
				ctx.fade {
					Name = "SourcePreview",
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 1),
					Interactable = false,
					ZIndex = 2,
					Visible = function(use: ComposeTypes.Use)
						return use(sourceParent) ~= nil and amount(use) < 0.35
					end,
					GroupTransparency = function(use: ComposeTypes.Use)
						return math.clamp(amount(use) / 0.35, 0, 1)
					end,
					snapshot,
				},
			})
		end
		runtime.decorate(layout, {
			Interactable = function(use: ComposeTypes.Use)
				return not use(phase.exiting) and amount(use) >= 0.65
			end,
		})
		runtime.decorate(panel, {
			AnchorPoint = V2.zero,
			AutomaticSize = E.AutomaticSize.None,
			ClipsDescendants = true,
			Position = function(use: ComposeTypes.Use)
				local t = amount(use)
				local at = if use(sourceParent) then use(sourcePosition) - use(origin) else V2.zero
				return D2.fromOffset(at.X * (1 - t), at.Y * (1 - t))
			end,
			Size = function(use: ComposeTypes.Use)
				local t, destination = amount(use), use(offer)
				local size = if use(sourceParent) then use(sourceSize) else destination
				return D2.fromOffset(size.X + (destination.X - size.X) * t, size.Y + (destination.Y - size.Y) * t)
			end,
		})
		ctx.fadeTo(panel, function(use: ComposeTypes.Use)
			return if use(sourceParent) then 0 else 1 - amount(use)
		end)
		runtime.decorate(corner, {
			CornerRadius = function(use: ComposeTypes.Use)
				return ctx.types.UDim.new(0, radius * (1 - amount(use)))
			end,
		})
		surfaces.attach(panel, { corner })
		local backdrop = modal:FindFirstChild("Scrim")
		local preferred = surfaces.preference()
		runtime.decorate(assert(backdrop), {
			BackgroundTransparency = function(use: ComposeTypes.Use)
				return 1 - amount(use) * (1 - 0.35 * preferred(use))
			end,
		})
	else
		ctx.fadeTo(panel, function(use: ComposeTypes.Use)
			return 1 - amount(use)
		end)
		runtime.decorate(panel, {
			Position = function(use: ComposeTypes.Use)
				local size, at, box, offset, t =
					use(offer), use(sourcePosition), use(sourceSize), use(origin), amount(use)
				local x, y = size.X / 2, size.Y / 2
				if source and source.Parent then
					x = (at.X - offset.X + box.X / 2) * (1 - t) + x * t
					y = (at.Y - offset.Y + box.Y / 2) * (1 - t) + y * t
				end
				return D2.fromOffset(x, y)
			end,
		})
		materialize(ctx, panel, {
			Size = D2.new(1, -32, 0, 0),
			AutomaticSize = E.AutomaticSize.Y,
		}, function(use: ComposeTypes.Use)
			if not source then
				return 1
			end
			local t = amount(use)
			local width = math.max(1, math.min(use(offer).X - 32, maxWidth or 440))
			return math.max(0.01, use(sourceSize).X / width) * (1 - t) + t
		end)
	end
	local parent = ctx.observe.Parent(modal)
	local measured = ctx.observe.AbsoluteSize(modal)
	Compose.watch(function(use: ComposeTypes.Use)
		local size = use(measured)
		if use(parent) and (not fullScreen or (size.X > 0 and size.Y > 0)) then
			ready:set(true)
		end
	end)
end
