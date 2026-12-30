--!strict
local Nodes = require("./lib/nodes")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../src")
local Types = require("../src/ui/types")
local Compose = require("../src/vendor/compose/src/core")
local overlay = require("./lib/overlay_world")
local FRAME = 1 / 60
local function within(node: Instance, ancestor: Instance): boolean
	local at: Instance? = node
	while at do
		if at == ancestor then
			return true
		end
		at = at.Parent
	end
	return false
end
local function dialogWorld(options: Types.Config?, setup: overlay.Setup?)
	local open = Compose.cell(false)
	local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, _, gui)
		local opener = UI.Button "Opener" { label = "About" }
		gui.SelectedObject = opener
		local done: Facet.DialogAction = {
			id = "Done",
			label = "Done",
			role = "cancel",
			onActivate = function()
				open:set(false)
			end,
		}
		return Host.Frame {
			opener,
			UI.Dialog "About" {
				isPresented = open,
				onPresentedChange = function(value: boolean)
					open:set(value)
				end,
				title = "About",
				content = function(): Instance
					return Host.TextLabel "Line" { Text = "Three apps." }
				end,
				actions = { done },
			},
		}
	end, options, setup)
	return w, open
end
local function saveMenu(UI: FacetControls, presentation: "sheet"?): Facet.Child
	local save: Facet.MenuCommand = { id = "save", label = "Save", onSelect = function() end }
	local spec: Facet.MenuSpec = { label = "Actions", presentation = presentation, items = { save } }
	return UI.Menu "Commands"(spec)
end
local function fadeOf(w: overlay.World): number
	local fade = Nodes.maybe(w.find("ScrimFade"), "UIGradient")
	return if fade then fade.Transparency.Keypoints[1].Value else 0
end

return {
	FRAME = FRAME,
	within = within,
	dialogWorld = dialogWorld,
	saveMenu = saveMenu,
	fadeOf = fadeOf,
}
