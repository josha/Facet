--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local freeze = require("./freeze")

local ANCHOR_KEYS: { [string]: boolean } = {
	target = true,
	padding = true,
	offscreen = true,
	occlusion = true,
	camera = true,
}

local function finite(value: unknown): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local HIDDEN_POINT: Env.WorldAnchorPoint = { visible = false }
local OCCLUDED_POINT: Env.WorldAnchorPoint = { visible = false, occluded = true }

return function(ctx: Shared.Context, rejectUnknown: (string, unknown, { [string]: boolean }) -> ())
	local Compose, config, runtime = ctx.Compose, ctx.config, ctx.runtime
	local anchorPollers: { [() -> ()]: true } = {}
	local stopAnchors: (() -> ())? = nil
	local function stopAnchorHook()
		local stop = stopAnchors
		if stop ~= nil and next(anchorPollers) == nil then
			stopAnchors = nil
			stop()
		end
	end
	local function stepAnchors()
		for step in anchorPollers do
			step()
		end
	end
	local function pollAnchors()
		ctx.runtime:batch(stepAnchors)
	end
	local function afterCamera(): ComposeTypes.FrameOptions
		local ok, last = pcall(function(): number
			return ctx.types.Enum.RenderPriority.Last.Value
		end)
		return { phase = "RenderStep", priority = if ok and type(last) == "number" then last else 2000 }
	end
	local function addAnchorPoller(poller: () -> ()): boolean
		local frames = runtime.host.frames
		if frames == nil then
			return false
		end
		anchorPollers[poller] = true
		if stopAnchors == nil then
			local scope = Compose.createRootOwner(function()
				if frames.onPhase == nil or not pcall(runtime.onFrame, pollAnchors, afterCamera()) then
					runtime.onFrame(pollAnchors)
				end
			end, runtime.reactor)
			stopAnchors = scope.dispose
		end
		return true
	end
	return function(options: Env.WorldAnchorOptions): Env.WorldAnchor
		assert(type(options) == "table", "Facet UI.worldAnchor expects an options table")
		rejectUnknown("worldAnchor", options, ANCHOR_KEYS)
		assert(options.target ~= nil, "Facet UI.worldAnchor: target is required")
		local padding = if options.padding == nil then 0.15 else options.padding
		assert(
			finite(padding) and padding >= 0 and padding <= 1,
			"Facet UI.worldAnchor: padding must be a fraction from 0 to 1"
		)
		assert(
			options.offscreen == nil or options.offscreen == "hide" or options.offscreen == "retain",
			"Facet UI.worldAnchor: offscreen must be hide or retain"
		)
		assert(
			options.occlusion == nil or type(options.occlusion) == "boolean",
			"Facet UI.worldAnchor: occlusion must be a boolean"
		)
		local world = config.services.Workspace
		local targetOption = options.target
		local cameraOption = options.camera
		local dynamicTarget = Compose.isValue(targetOption) or type(targetOption) == "function"
		local dynamicCamera = Compose.isValue(cameraOption) or type(cameraOption) == "function"
		local staticTarget: (BasePart | Model | Player)? = if dynamicTarget
			then nil
			else ctx.read<<BasePart | Model | Player?>>(targetOption)
		local staticCamera: Camera? = if dynamicCamera then nil else ctx.read<<Camera?>>(cameraOption)
		local retainOffscreen = options.offscreen == "retain"
		local checkOcclusion = options.occlusion == true
		local cachedFound: (BasePart | Model | Player)? = nil
		local cachedPart: BasePart? = nil
		local cachedModel: Model? = nil
		local cachedPlayer: Player? = nil
		local cornerX: { number }? = nil
		local cornerY: { number }? = nil
		local function sample(): Env.WorldAnchorPoint
			local place = world
			local found: (BasePart | Model | Player)? = if dynamicTarget
				then ctx.read<<BasePart | Model | Player?>>(targetOption)
				else staticTarget
			local chosen: Camera? = if dynamicCamera then ctx.read<<Camera?>>(cameraOption) else staticCamera
			local camera = chosen or (if place then place.CurrentCamera else nil)
			if found == nil or camera == nil or place == nil then
				return HIDDEN_POINT
			end
			if found ~= cachedFound then
				cachedFound = found
				cachedPart, cachedModel, cachedPlayer = nil, nil, nil
				if found:IsA("BasePart") then
					cachedPart = found
				elseif found:IsA("Model") then
					cachedModel = found
				elseif found:IsA("Player") then
					cachedPlayer = found
				else
					error("Facet UI.worldAnchor: target must be a BasePart, Model or Player", 0)
				end
			end
			local target: Instance?
			local frame: CFrame, size: Vector3
			if cachedPart ~= nil then
				if cachedPart.Parent ~= place and not cachedPart:IsDescendantOf(place) then
					return HIDDEN_POINT
				end
				target = cachedPart
				frame, size = cachedPart.CFrame, cachedPart.Size
			elseif cachedModel ~= nil then
				if
					not cachedModel:IsDescendantOf(place) or not cachedModel:FindFirstChildWhichIsA("BasePart", true)
				then
					return HIDDEN_POINT
				end
				target = cachedModel
				frame, size = cachedModel:GetBoundingBox()
			elseif cachedPlayer ~= nil then
				local character = cachedPlayer.Character
				if character == nil or not character:IsDescendantOf(place) then
					return HIDDEN_POINT
				end
				target = character
				if character:IsA("Model") then
					if not character:FindFirstChildWhichIsA("BasePart", true) then
						return HIDDEN_POINT
					end
					frame, size = character:GetBoundingBox()
				elseif character:IsA("BasePart") then
					frame, size = character.CFrame, character.Size
				else
					return HIDDEN_POINT
				end
			else
				return HIDDEN_POINT
			end
			if checkOcclusion and target ~= nil then
				local origin = camera.CFrame.Position
				local hit = place:Raycast(origin, frame.Position - origin)
				if hit then
					local hitInstance: Instance = hit.Instance
					local targetInstance: Instance = target
					if hitInstance ~= targetInstance and not hitInstance:IsDescendantOf(targetInstance) then
						return OCCLUDED_POINT
					end
				end
			end
			local near = math.abs(camera.NearPlaneZ)
			local view = camera.ViewportSize
			if retainOffscreen then
				local point = camera:WorldToViewportPoint(frame.Position)
				if not finite(point.X) or not finite(point.Y) or not finite(point.Z) then
					return HIDDEN_POINT
				end
				local x, y = point.X, point.Y
				local onscreen = point.Z > near and x >= 0 and y >= 0 and x <= view.X and y <= view.Y
				if point.Z <= 0 then
					local dx, dy = view.X * 0.5 - x, view.Y * 0.5 - y
					local length = math.sqrt(dx * dx + dy * dy)
					if length < 0.001 then
						dx, dy, length = 0, 1, 1
					end
					local reach = math.max(view.X, view.Y) * 2
					x, y = view.X * 0.5 + dx / length * reach, view.Y * 0.5 + dy / length * reach
				end
				return { x = x, y = y, visible = true, onscreen = onscreen, clearance = 0 }
			end
			local xs: { number } = cornerX or table.create(8, 0)
			local ys: { number } = cornerY or table.create(8, 0)
			cornerX, cornerY = xs, ys
			local pos = frame.Position
			local rx = frame.RightVector * (size.X * 0.5)
			local uy = frame.UpVector * (size.Y * 0.5)
			local lz = frame.LookVector * (size.Z * 0.5)
			local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
			local count = 0
			for sx = -1, 1, 2 do
				local cx = pos + rx * sx
				for sy = -1, 1, 2 do
					local cxy = cx + uy * sy
					for sz = -1, 1, 2 do
						local p = camera:WorldToViewportPoint(cxy + lz * sz)
						if not finite(p.X) or not finite(p.Y) or not finite(p.Z) or p.Z <= near then
							return HIDDEN_POINT
						end
						minX = math.min(minX, p.X)
						minY = math.min(minY, p.Y)
						maxX = math.max(maxX, p.X)
						maxY = math.max(maxY, p.Y)
						count += 1
						xs[count] = p.X
						ys[count] = p.Y
					end
				end
			end
			local x, y = (minX + maxX) * 0.5, (minY + maxY) * 0.5
			if x < 0 or y < 0 or x > view.X or y > view.Y then
				return HIDDEN_POINT
			end
			local maxDistSq = 0
			for i = 1, 8 do
				local dx, dy = xs[i] - x, ys[i] - y
				maxDistSq = math.max(maxDistSq, dx * dx + dy * dy)
			end
			return { x = x, y = y, clearance = math.sqrt(maxDistSq) * (1 + padding), visible = true }
		end
		local anchor = Compose.cell(sample())
		local function step()
			local ok, fresh = pcall(sample)
			local nextValue: Env.WorldAnchorPoint = if ok then fresh else HIDDEN_POINT
			local old = anchor:peek()
			if
				old.visible ~= nextValue.visible
				or old.x ~= nextValue.x
				or old.y ~= nextValue.y
				or old.clearance ~= nextValue.clearance
				or old.onscreen ~= nextValue.onscreen
				or old.occluded ~= nextValue.occluded
			then
				anchor:set(nextValue)
			end
		end
		local polled = addAnchorPoller(step)
		local disposed = false
		local function dispose()
			if disposed then
				return
			end
			disposed = true
			if polled then
				anchorPollers[step] = nil
				stopAnchorHook()
			end
			anchor:set(HIDDEN_POINT)
		end
		if Compose.currentOwner() then
			Compose.cleanup(dispose)
		end
		local handle: Env.WorldAnchor = { anchor = anchor, dispose = dispose }
		return freeze(handle)
	end
end
