--!strict
local Nodes = require("./lib/nodes")
local Shared = require("../src/ui/types")
local OverlayProps = require("../src/ui/overlay_props")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Compose = require("../src/vendor/compose/src/core")
local overlay = require("./lib/overlay_world")
local LIFT = 16 * math.sqrt(2) / 2
local function corner(panel: Frame): (number, number)
	return panel.Position.X.Offset - panel.AnchorPoint.X * panel.AbsoluteSize.X,
		panel.Position.Y.Offset - panel.AnchorPoint.Y * panel.AbsoluteSize.Y
end
local function near(actual: number, expected: number): boolean
	return math.abs(actual - expected) <= 1
end
type Log = { changes: { boolean }, dismissed: { string } }
local function caller(accept: boolean?): (Compose.Value<boolean>, Log, (boolean) -> ())
	local open = Compose.cell(false)
	local log: Log = { changes = {}, dismissed = {} }
	return open,
		log,
		function(nextValue: boolean)
			table.insert(log.changes, nextValue)
			if accept ~= false then
				open:set(nextValue)
			end
		end
end
local function content(UI: FacetControls, Host: RobloxHost): Frame
	return Host.Frame {
		Name = "Card",
		BackgroundTransparency = 1,
		Host.TextLabel "Line" { Text = "Popover body" },
		UI.Button "Inner" { label = "Inner" },
	}
end
type Builder = (FacetControls, RobloxHost) -> OverlayProps.PopoverSpec
type MountOptions = Shared.Config & { extra: { (FacetControls, RobloxHost) -> Compose.Child }? }
local function mount(specOf: Builder, options: MountOptions?)
	local o: MountOptions = options or {}
	local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, engine, gui)
		local children: { Compose.Child } =
			{ UI.Popover(specOf(UI, Host), "Tip"), UI.Button "Other" { label = "Other" } }
		for _, extra in o.extra or {} do
			local child: Compose.Child = extra(UI, Host)
			children[#children + 1] = child
		end
		return Host.Frame { Name = "S", table.unpack(children) }
	end, o)
	return w
end
local function standard(open: Compose.Input<boolean>, log: Log, change: (boolean) -> (), extra: Nodes.Fields?): Builder
	return function(UI: FacetControls, Host: RobloxHost)
		local spec: OverlayProps.PopoverSpec = {
			isPresented = open,
			onPresentedChange = change,
			onDismiss = function(reason: string)
				table.insert(log.dismissed, reason)
			end,
			trigger = UI.Button "Open" { label = "Open" },
			content = function(): Instance
				return content(UI, Host)
			end,
		}
		Nodes.merge(spec, extra)
		return spec
	end
end

return {
	LIFT = LIFT,
	corner = corner,
	near = near,
	caller = caller,
	content = content,
	mount = mount,
	standard = standard,
}
