--!strict
local Types = require("./types")
local Core = require("../vendor/compose/src/core")

local function empty(inputRoot: BasePlayerGui, point: Vector2): boolean
	for _, hit in inputRoot:GetGuiObjectsAtPosition(point.X, point.Y) do
		if
			hit.Active
			or hit:IsA("GuiButton")
			or hit:IsA("TextBox")
			or hit:FindFirstAncestorWhichIsA("SurfaceGui") ~= nil
		then
			return false
		end
	end
	return true
end
local function sunk(inputRoot: BasePlayerGui, point: Vector2): boolean
	for _, hit in inputRoot:GetGuiObjectsAtPosition(point.X, point.Y) do
		if hit.Active then
			return true
		end
	end
	return false
end

local function watchDetectors(
	ctx: Types.Context,
	owner: Core.Owner,
	workspace: Workspace,
	worldDrags: { [Instance]: boolean },
	haltInput: () -> ()
): ()
	local Compose, runtime = ctx.Compose, ctx.runtime
	local detectorOwners: { [Instance]: Core.Owner } = {}
	local function observeDetector(node: Instance)
		if not node:IsA("DragDetector") or detectorOwners[node] then
			return
		end
		local scope = Compose.owner.createChild(owner)
		detectorOwners[node] = scope
		Compose.withOwner(scope, function()
			runtime.connect(node, "DragStart", function()
				worldDrags[node] = true
				haltInput()
			end)
			runtime.connect(node, "DragEnd", function()
				worldDrags[node] = nil
			end)
			Compose.cleanup(function()
				worldDrags[node], detectorOwners[node] = nil, nil
			end)
		end)
	end
	for _, node in workspace:GetDescendants() do
		observeDetector(node)
	end
	runtime.connect(workspace, "DescendantAdded", observeDetector)
	runtime.connect(workspace, "DescendantRemoving", function(node: Instance)
		local scope = detectorOwners[node]
		if scope then
			Compose.owner.dispose(scope)
		end
	end)
end

local function bindKeys(
	ctx: Types.Context,
	context: InputContext,
	keys: { [string]: boolean },
	available: () -> boolean,
	interrupt: () -> ()
): ()
	local Compose, Host, E = ctx.Compose, ctx.Host, ctx.types.Enum
	for _, entry in
		{
			{ name = "CameraLeft", keys = { E.KeyCode.Left, E.KeyCode.A } },
			{ name = "CameraRight", keys = { E.KeyCode.Right, E.KeyCode.D } },
			{ name = "CameraUp", keys = { E.KeyCode.Up, E.KeyCode.W } },
			{ name = "CameraDown", keys = { E.KeyCode.Down, E.KeyCode.S } },
			{ name = "CameraIn", keys = { E.KeyCode.Equals, E.KeyCode.KeypadPlus, E.KeyCode.ButtonR2 } },
			{ name = "CameraOut", keys = { E.KeyCode.Minus, E.KeyCode.KeypadMinus, E.KeyCode.ButtonL2 } },
		}
	do
		local bindings: Types.InputActionProps = {
			Name = entry.name,
			Parent = Compose.static(context),
			Type = E.InputActionType.Bool,
			Pressed = function()
				if available() then
					interrupt()
					keys[entry.name] = true
				end
			end,
			Released = function()
				keys[entry.name] = nil
			end,
		}
		for _, key in entry.keys do
			bindings[#bindings + 1] = Host.InputBinding { KeyCode = key }
		end
		Host.InputAction(bindings)
	end
end

return { empty = empty, sunk = sunk, watchDetectors = watchDetectors, bindKeys = bindKeys }
