--!strict
local actions = require("./actions")
local engineLib = require("./native_engine")

export type Props = {
	UserInputType: Enum.UserInputType,
	UserInputState: Enum.UserInputState?,
	Position: Vector3?,
}

local api = {}

function api.parent(engine: engineLib.Engine): Instance
	local model = engine.new("DataModel")
	local folder = engine.new("Folder")
	folder.Name = "FacetPointerHost"
	folder.Parent = model
	return folder
end

function api.mouse(root: Instance, position: Vector2)
	local action = assert(actions.find(root, "FacetPointer", "MousePosition"), "FacetPointer MousePosition")
	action:Fire(position)
end

function api.object(engine: engineLib.Engine, props: Props): InputObject
	local value = engine.new("InputObject")
	value.UserInputType = props.UserInputType
	value.UserInputState = props.UserInputState or engine.types.Enum.UserInputState.Begin
	value.Position = props.Position or engine.types.Vector3.zero
	return value
end

return table.freeze(api)
