--!strict
local Nodes = require("./lib/nodes")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local overlay = require("./lib/overlay_world")
local function dialog(
	UI: FacetControls,
	Host: RobloxHost,
	name: string,
	open: typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
): GuiObject
	return UI.Dialog(name)({
		isPresented = open,
		onPresentedChange = function(value: boolean)
			open:set(value)
		end,
		title = name,
		content = function(): Instance
			return Host.TextLabel "Line" { Text = name }
		end,
	})
end
local function modalOf(w: overlay.World, name: string): Frame
	for _, modal in w.all("DialogModal", "GuiObject") do
		if modal:IsA("Frame") and Nodes.as(Nodes.find(modal, "Title"), "TextLabel").Text == name then
			return modal
		end
	end
	error(`missing modal {name}`)
end

return {
	dialog = dialog,
	modalOf = modalOf,
}
