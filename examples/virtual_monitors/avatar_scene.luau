--!strict
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type PartProps = typeof(require("@repo/tools/typecheck/aliases").PartProps)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = <T>(ReadOnlyValue<T>) -> T
type HatPiece = { name: string, size: Vector3, height: number, color: "tint" | "shade" | Color3 }
local Facet = require(game:GetService("ReplicatedStorage").Facet)
local Compose = Facet.Compose

local scenes = {}
function scenes.staticAvatar(
	runtime: Runtime,
	target: Instance,
	angle: ReadOnlyValue<number>,
	palette: ReadOnlyValue<string>,
	hat: ReadOnlyValue<boolean>,
	motionPolicy: ReadOnlyValue<string>,
	hatTint: ReadOnlyValue<{ number }>
): () -> ()
	local Host = Facet.host(runtime)
	local animatedAngle: ReadOnlyValue<number>
	local colors: { [string]: Color3 } = {
		sage = Color3.fromRGB(130, 158, 126),
		clay = Color3.fromRGB(195, 121, 94),
		iris = Color3.fromRGB(146, 124, 191),
	}
	local skin = Color3.fromRGB(234, 183, 138)
	local function piece(
		name: string,
		size: Vector3,
		position: Vector3,
		color: Color3 | ((Use) -> Color3),
		extra: PartProps?
	): Part
		local props: PartProps = {
			Name = name,
			Anchored = true,
			CanCollide = false,
			Size = size,
			CFrame = function(use: Use)
				local rotation = if use(motionPolicy) == "reduced" then use(angle) else use(animatedAngle)
				return CFrame.Angles(0, math.rad(rotation), 0) * CFrame.new(position)
			end,
			Color = color,
			Material = Enum.Material.SmoothPlastic,
		}
		if extra then
			for key, value in extra do
				props[key] = value
			end
		end
		return Host.Part(props)
	end
	local function outfit(use: Use): Color3
		return colors[use(palette)]
	end
	local function visibility(use: Use): number
		return if use(hat) then 0 else 1
	end
	local function crown(use: Use): Color3
		local tint = use(hatTint)
		return Color3.fromRGB(tint[1], tint[2], tint[3])
	end
	local function brim(use: Use): Color3
		local tint = use(hatTint)
		return Color3.fromRGB(tint[1] * 0.85, tint[2] * 0.85, tint[3] * 0.85)
	end
	local stop = runtime.mount(function()
		animatedAngle = runtime.spring(function(use: Use)
			return use(angle)
		end, { period = 0.55, damping = 0.9 })
		return Host.Model "Explorer" {

			piece("Shirt", Vector3.new(0.62, 1.55, 0.12), Vector3.new(0, 2.52, -0.49), Color3.fromRGB(238, 226, 202)),
			piece("JacketZip", Vector3.new(0.045, 1.52, 0.04), Vector3.new(0, 2.50, -0.58), Color3.fromRGB(79, 80, 67)),
			piece("LeftPocket", Vector3.new(0.49, 0.46, 0.10), Vector3.new(-0.54, 2.55, -0.51), outfit),
			piece("RightPocket", Vector3.new(0.49, 0.46, 0.10), Vector3.new(0.54, 2.55, -0.51), outfit),
			piece(
				"LeftPocketFlap",
				Vector3.new(0.51, 0.10, 0.13),
				Vector3.new(-0.54, 2.79, -0.53),
				Color3.fromRGB(78, 105, 88)
			),
			piece(
				"RightPocketFlap",
				Vector3.new(0.51, 0.10, 0.13),
				Vector3.new(0.54, 2.79, -0.53),
				Color3.fromRGB(78, 105, 88)
			),
			piece(
				"LeftStrap",
				Vector3.new(0.15, 1.75, 0.13),
				Vector3.new(-0.75, 2.46, -0.52),
				Color3.fromRGB(105, 74, 55)
			),
			piece(
				"RightStrap",
				Vector3.new(0.15, 1.75, 0.13),
				Vector3.new(0.75, 2.46, -0.52),
				Color3.fromRGB(105, 74, 55)
			),
			piece("Backpack", Vector3.new(1.55, 1.63, 0.60), Vector3.new(0, 2.49, 0.72), Color3.fromRGB(161, 113, 72)),
			piece("PackPocket", Vector3.new(1.25, 0.65, 0.22), Vector3.new(0, 2.15, 1.12), Color3.fromRGB(131, 90, 61)),
			piece("PackFlap", Vector3.new(1.60, 0.24, 0.66), Vector3.new(0, 3.20, 0.74), Color3.fromRGB(197, 151, 98)),
			piece("Belt", Vector3.new(1.82, 0.13, 0.95), Vector3.new(0, 1.68, 0), Color3.fromRGB(91, 67, 53)),
			piece("Buckle", Vector3.new(0.22, 0.19, 0.06), Vector3.new(0, 1.68, -0.50), Color3.fromRGB(226, 191, 121)),
			piece("Smile", Vector3.new(0.20, 0.045, 0.065), Vector3.new(0, 3.89, -0.62), Color3.fromRGB(117, 69, 49)),
			piece(
				"Nose",
				Vector3.new(0.13, 0.15, 0.10),
				Vector3.new(0, 4.02, -0.68),
				skin,
				{ Shape = Enum.PartType.Ball }
			),
			piece(
				"HatBand",
				Vector3.new(1.29, 0.14, 1.14),
				Vector3.new(0, 4.78, 0),
				Color3.fromRGB(105, 74, 55),
				{ Transparency = visibility }
			),
			piece("Body", Vector3.new(1.8, 1.8, 0.9), Vector3.new(0, 2.45, 0), outfit),
			piece("Head", Vector3.new(1.35, 1.4, 1.3), Vector3.new(0, 4.1, 0), skin, { Shape = Enum.PartType.Ball }),
			piece("LeftArm", Vector3.new(0.65, 1.65, 0.75), Vector3.new(-1.23, 2.4, 0), outfit),
			piece("RightArm", Vector3.new(0.65, 1.65, 0.75), Vector3.new(1.23, 2.4, 0), outfit),
			piece("LeftHand", Vector3.new(0.55, 0.55, 0.65), Vector3.new(-1.23, 1.5, 0), skin),
			piece("RightHand", Vector3.new(0.55, 0.55, 0.65), Vector3.new(1.23, 1.5, 0), skin),
			piece("LeftLeg", Vector3.new(0.75, 1.45, 0.85), Vector3.new(-0.48, 0.95, 0), Color3.fromRGB(65, 68, 75)),
			piece("RightLeg", Vector3.new(0.75, 1.45, 0.85), Vector3.new(0.48, 0.95, 0), Color3.fromRGB(65, 68, 75)),
			piece("LeftBoot", Vector3.new(0.85, 0.4, 1.2), Vector3.new(-0.48, 0.35, -0.12), Color3.fromRGB(96, 70, 55)),
			piece("RightBoot", Vector3.new(0.85, 0.4, 1.2), Vector3.new(0.48, 0.35, -0.12), Color3.fromRGB(96, 70, 55)),
			piece(
				"LeftEye",
				Vector3.new(0.12, 0.16, 0.08),
				Vector3.new(-0.26, 4.12, -0.62),
				Color3.fromRGB(43, 38, 39)
			),
			piece(
				"RightEye",
				Vector3.new(0.12, 0.16, 0.08),
				Vector3.new(0.26, 4.12, -0.62),
				Color3.fromRGB(43, 38, 39)
			),
			piece("HatBrim", Vector3.new(2.1, 0.13, 1.9), Vector3.new(0, 4.7, 0), brim, { Transparency = visibility }),
			piece(
				"HatCrown",
				Vector3.new(1.25, 0.55, 1.1),
				Vector3.new(0, 4.94, 0),
				crown,
				{ Transparency = visibility }
			),
		}
	end, target)
	return stop
end
local avatarTemplate: Model?
local avatarIsPlayer = false
function scenes.prepareAvatar()
	if avatarTemplate then
		return
	end

	local players = game:GetService("Players")
	local player = players.LocalPlayer
	local fetched, playerDescription = pcall(function()
		return if player and player.UserId > 0
			then players:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
			else nil
	end)
	local description = if fetched and playerDescription then playerDescription else Instance.new("HumanoidDescription")
	avatarIsPlayer = fetched and playerDescription ~= nil
	local ok, rig = pcall(function()
		return players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	end)
	description:Destroy()
	if not ok then
		warn("Avatar preview: " .. tostring(rig))
		return
	end
	local animate = assert(rig:FindFirstChild("Animate"))
	local idleSet = assert(animate:FindFirstChild("idle"))
	local idle = assert(idleSet:FindFirstChild("Animation1")):Clone()
	idle.Name = "PreviewIdle"
	idle.Parent = rig
	for _, node in rig:GetDescendants() do
		if node:IsA("BaseScript") then
			node:Destroy()
		end
		if node:IsA("BasePart") then
			node.Anchored = node.Name == "HumanoidRootPart"
			node.CanCollide = false
			node.CastShadow = false
		end
	end
	rig.Name = "Explorer"
	assert(rig:FindFirstChildWhichIsA("Humanoid")).DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	avatarTemplate = rig
end
function scenes.disposeAvatar()
	if avatarTemplate then
		avatarTemplate:Destroy()
		avatarTemplate = nil
	end
end
function scenes.avatar(
	runtime: Runtime,
	target: Instance,
	angle: ReadOnlyValue<number>,
	palette: ReadOnlyValue<string>,
	hat: ReadOnlyValue<boolean>,
	motionPolicy: ReadOnlyValue<string>,
	active: ((Use) -> boolean)?,
	hatTint: ReadOnlyValue<{ number }>
): () -> ()
	local template = avatarTemplate
	if not template then
		return scenes.staticAvatar(runtime, target, angle, palette, hat, motionPolicy, hatTint)
	end
	local Host = Facet.host(runtime)
	local colors: { [string]: Color3 } = {
		sage = Color3.fromRGB(130, 158, 126),
		clay = Color3.fromRGB(195, 121, 94),
		iris = Color3.fromRGB(146, 124, 191),
	}
	local rig = template:Clone()
	local stop = runtime.mount(function()
		local model = rig
		runtime.adopt(model)
		local rotation = runtime.spring(function(use: Use)
			return use(angle)
		end, { period = 0.55, damping = 1 })
		runtime.decorate(assert(model:FindFirstChild("HumanoidRootPart")), {
			CFrame = function(use: Use)
				local degrees = if use(motionPolicy) == "reduced" then use(angle) else use(rotation)
				return CFrame.new(0, 3, 0) * CFrame.Angles(0, math.rad(degrees), 0)
			end,
		})
		for _, accessory in model:GetChildren() do
			local handle = if accessory:IsA("Accessory") then accessory:FindFirstChild("Handle") else nil
			if
				handle
				and handle:IsA("BasePart")
				and accessory:IsA("Accessory")
				and accessory.AccessoryType == Enum.AccessoryType.Hat
			then
				local resting = handle.Transparency
				runtime.decorate(handle, {
					Transparency = function(use: Use)
						return if use(hat) then 1 else resting
					end,
				})
			end
		end
		for _, part in model:GetChildren() do
			if not avatarIsPlayer and part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				local name = part.Name
				runtime.decorate(part, {
					Color = function(use: Use): Color3
						if name == "Head" or name:find("Hand") then
							return Color3.fromRGB(234, 183, 138)
						end
						if name:find("Leg") or name:find("Foot") then
							return Color3.fromRGB(65, 68, 75)
						end
						return colors[use(palette)]
					end,
				})
			end
		end
		local head = model:FindFirstChild("Head")
		if head == nil or not head:IsA("BasePart") then
			error("Avatar preview has no head")
		end
		local anchor = head:FindFirstChild("HatAttachment")
		local crownBase = if anchor and anchor:IsA("Attachment") then anchor.CFrame else CFrame.new(0, 0.6, 0)
		local fit = math.clamp(head.Size.X / 1.2, 0.55, 1.3)
		runtime.mountFragment(function()
			local pieces: { Instance } = {}
			local hatPieces: { HatPiece } = {
				{ name = "Brim", size = Vector3.new(2.1, 0.13, 1.9), height = -0.16, color = "shade" },
				{ name = "Crown", size = Vector3.new(1.25, 0.55, 1.1), height = 0.12, color = "tint" },
				{
					name = "Band",
					size = Vector3.new(1.28, 0.14, 1.14),
					height = -0.08,
					color = Color3.fromRGB(105, 74, 55),
				},
			}
			for _, spec in hatPieces do
				local fixed = spec.color
				local color: Color3 | (Use) -> Color3
				if typeof(fixed) == "Color3" then
					color = fixed
				else
					local k = if fixed == "shade" then 0.85 else 1
					color = function(use: Use): Color3
						local tint = use(hatTint)
						return Color3.fromRGB(tint[1] * k, tint[2] * k, tint[3] * k)
					end
				end
				local part = Host.Part {
					Name = "Hat" .. spec.name,
					Size = spec.size * fit,
					Color = color,
					CFrame = head.CFrame * crownBase * CFrame.new(0, spec.height * fit, 0),
					CanCollide = false,
					Massless = true,
					Transparency = function(use: Use)
						return if use(hat) then 0 else 1
					end,
				}
				table.insert(pieces, part)
				table.insert(
					pieces,
					Host.Weld {
						Part0 = Compose.static(head),
						Part1 = Compose.static(part),
						C0 = crownBase * CFrame.new(0, spec.height * fit, 0),
					}
				)
			end
			return pieces
		end, model)
		return model
	end, target)
	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	local ok, track = pcall(function(): AnimationTrack
		local animation = rig:FindFirstChild("PreviewIdle")
		if animator and animation and animation:IsA("Animation") then
			return animator:LoadAnimation(animation)
		end
		error("the avatar rig has no Animator or PreviewIdle animation")
	end)
	if ok then
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Idle
		track:Play(0.2)
		runtime:watch(function(use: Use)
			local moving = use(motionPolicy) ~= "reduced" and (not active or active(use))
			track:AdjustSpeed(if moving then 1 else 0)
		end)
	else
		warn("Avatar idle animation: " .. tostring(track))
	end
	return function()
		if ok then
			track:Stop(0)
			track:Destroy()
		end
		stop()
	end
end

return scenes
