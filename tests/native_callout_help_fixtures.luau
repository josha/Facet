--!strict
local Shared = require("../src/ui/types")
local OverlayTypes = require("../src/ui/overlay_types")
local NavigationProps = require("../src/ui/navigation_props")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Compose = require("../src/vendor/compose/src/core")
local overlay = require("./lib/overlay_world")
local TIP = "Post Avatars to Marketplace"
local LIFT = 16 * math.sqrt(2) / 2
local function corner(panel: Frame): (number, number)
	return panel.Position.X.Offset - panel.AnchorPoint.X * panel.AbsoluteSize.X,
		panel.Position.Y.Offset - panel.AnchorPoint.Y * panel.AbsoluteSize.Y
end
local function near(actual: number, expected: number): boolean
	return math.abs(actual - expected) <= 1
end
local function edgeCell(value: OverlayTypes.Edge): Compose.Value<OverlayTypes.Edge>
	return Compose.cell(value)
end
local function tip(Host: RobloxHost): () -> TextLabel
	return function()
		return Host.TextLabel "Body" { Text = TIP }
	end
end
local function mount(
	specOf: (FacetControls, RobloxHost, GuiObject) -> NavigationProps.CalloutSpec,
	options: Shared.Config?
)
	return overlay.new(function(UI: FacetControls, Host: RobloxHost)
		local anchor = UI.Button "Plus" { label = "+" }
		local spec = specOf(UI, Host, anchor)
		return Host.Frame {
			Name = "Editor",
			Host.Frame { Name = "Bar", anchor },
			UI.Callout "Callout"(spec),
		}
	end, options)
end
local function buttons(root: Frame): { string }
	local out = {}
	for _, node in root:GetDescendants() do
		if node:IsA("TextButton") and node.Name ~= "DismissTarget" then
			table.insert(out, `{assert(node.Parent).Name}/{node.Name}`)
		end
	end
	table.sort(out)
	return out
end

return {
	TIP = TIP,
	LIFT = LIFT,
	corner = corner,
	near = near,
	edgeCell = edgeCell,
	tip = tip,
	mount = mount,
	buttons = buttons,
}
