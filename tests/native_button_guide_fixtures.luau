--!strict
local Nodes = require("./lib/nodes")
local overlay = require("./lib/overlay_world")
local engines = require("./lib/native_engine")
local VerifyRoblox = require("@verify/src/roblox")
type Engine = engines.Engine
local function selectables(root: Instance): { string }
	local found: { string } = {}
	for _, node in { root, table.unpack(root:GetDescendants()) } do
		if node:IsA("GuiObject") and (Nodes.as(node, "GuiObject")).Selectable then
			table.insert(found, node:GetFullName())
		end
	end
	return found
end
local guideWorld = overlay.new
local function labels(guide: Instance): string
	local shown: { { order: number, text: string } } = {}
	for _, node in guide:GetDescendants() do
		if node.Name == "Entry" and Nodes.as(node, "GuiObject").Visible then
			local entry = Nodes.as(node, "GuiObject")
			table.insert(
				shown,
				{ order = entry.LayoutOrder, text = Nodes.as(Nodes.find(node, "Label"), "TextLabel").Text }
			)
		end
	end
	table.sort(shown, function(a: { order: number, text: string }, b: { order: number, text: string })
		return a.order < b.order
	end)
	local words: { string } = {}
	for _, entry in shown do
		table.insert(words, entry.text)
	end
	return table.concat(words, " ")
end
local function boundAction(engine: Engine, name: string, key: string): InputAction
	local action: InputAction, binding: InputBinding = engine.new("InputAction"), engine.new("InputBinding")
	action.Name = name
	binding.KeyCode = assert(engine.types.Enum.KeyCode:FromName(key))
	engine.environment.poke(VerifyRoblox.assertInstance(action), "PreferredBinding", binding)
	return action
end

return {
	selectables = selectables,
	guideWorld = guideWorld,
	labels = labels,
	boundAction = boundAction,
}
