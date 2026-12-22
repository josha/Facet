--!strict
type Controls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Compose = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type WorldAnchor = typeof(require("@repo/tools/typecheck/aliases").WorldAnchor)
type Live = {
	mount: ((Controls, Host, Compose) -> Instance, { frames: number, motionLevel: string }?) -> GuiObject,
	check: (string, boolean, unknown?) -> (),
	near: (string, number, number, number?) -> (),
	note: (string, unknown) -> (),
	settle: (number?) -> (),
}

local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local ORBIT = "FacetLiveAnchorCamera"
local PROBE = "FacetLiveAnchorProbe"

local function sameFrame(t: Live)
	local camera = assert(workspace.CurrentCamera, "the live place has no camera")
	local part = Instance.new("Part")
	part.Name = "FacetLiveAnchorTarget"
	part.Anchored = true
	part.CanCollide = false
	part.Size = Vector3.new(4, 4, 4)
	part.Position = camera.CFrame.Position + camera.CFrame.LookVector * 40
	part.Parent = workspace
	local eye = camera.CFrame.Position
	local centre = part.Position
	local right = camera.CFrame.RightVector
	local kind, frame = camera.CameraType, camera.CFrame
	local panning = true
	local angle = 0
	local binding: WorldAnchor
	local marker: GuiObject
	local layer = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		C.cleanup(function()
			RunService:UnbindFromRenderStep(ORBIT)
			RunService:UnbindFromRenderStep(PROBE)
			camera.CameraType = kind
			camera.CFrame = frame
			part:Destroy()
		end)
		camera.CameraType = Enum.CameraType.Scriptable
		RunService:BindToRenderStep(ORBIT, Enum.RenderPriority.Camera.Value, function(delta: number)
			if panning then
				angle += delta * 2
			end
			camera.CFrame = CFrame.lookAt(eye, centre + right * (math.sin(angle) * 12))
		end)
		binding = UI.worldAnchor({ target = part, offscreen = "retain" })
		marker = UI.WorldMarker "Mark" { anchor = binding.anchor, UI.Badge { label = "Here" } }
		return UI.ZStack "Layer" { width = "fill", height = "fill", marker }
	end, { frames = 8, motionLevel = "none" })
	local worst, compared, moved = 0, 0, 0
	local last: number? = nil
	RunService:BindToRenderStep(PROBE, Enum.RenderPriority.Last.Value + 1, function()
		local point = camera:WorldToViewportPoint(part.Position)
		local anchor = binding.anchor:peek()
		if anchor.visible and anchor.x ~= nil and anchor.y ~= nil and point.Z > 0 then
			worst = math.max(worst, math.abs(anchor.x - point.X), math.abs(anchor.y - point.Y))
			compared += 1
			if last ~= nil then
				moved = math.max(moved, math.abs(point.X - last))
			end
			last = point.X
		end
	end)
	t.settle(150)
	RunService:UnbindFromRenderStep(PROBE)
	t.note("anchor against the camera of the same frame", { worst = worst, frames = compared, moved = moved })
	t.check("the probe compared most frames", compared >= 100, compared)
	t.check("the camera moved the target between frames", moved >= 2, moved)
	t.check("the anchor is the projection of the same frame", worst <= 0.75, worst)
	panning = false
	angle = 0
	t.settle(20)
	local screen = camera:WorldToScreenPoint(part.Position)
	local middle = marker.AbsolutePosition + marker.AbsoluteSize / 2
	t.note("marker", { layer = layer.AbsolutePosition, inset = GuiService:GetGuiInset(), middle = middle })
	t.check("the marker shows for an on-screen target", marker.Visible == true)
	t.near("the marker is centred on the target, x", middle.X, screen.X, 2)
	t.near("the marker is centred on the target, y", middle.Y, screen.Y, 2)
end

local function noWork(t: Live)
	local camera = assert(workspace.CurrentCamera, "the live place has no camera")
	local part = Instance.new("Part")
	part.Anchored = true
	part.Position = camera.CFrame.Position + camera.CFrame.LookVector * 40
	part.Parent = workspace
	local binding: WorldAnchor
	t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		C.cleanup(function()
			part:Destroy()
		end)
		binding = UI.worldAnchor({ target = part })
		return UI.ZStack "Layer" { width = "fill", height = "fill" }
	end, { frames = 8, motionLevel = "none" })
	t.check("the anchor sees the target", binding.anchor:peek().visible == true)
	local before = binding.anchor:peek()
	part.Position += camera.CFrame.RightVector * 6
	t.settle(4)
	local after = binding.anchor:peek()
	t.check("the anchor follows the target", after.x ~= before.x, { before = before.x, after = after.x })
	binding.dispose()
	part.Position += camera.CFrame.RightVector * 6
	t.settle(4)
	t.check("a disposed anchor is hidden and stops", binding.anchor:peek().visible == false)
end

return {
	{
		id = "anchor-follows-the-camera-in-the-same-frame",
		contracts = { "UI.worldAnchor", "UI.WorldMarker" },
		run = sameFrame,
	},
	{
		id = "anchor-follows-and-stops",
		contracts = { "UI.worldAnchor" },
		run = noWork,
	},
}
