--!strict
local actions = require("./actions")
local engineLib = require("./native_engine")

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

return table.freeze(api)
