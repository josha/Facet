--!strict
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local OverlayProps = require("../src/ui/overlay_props")
local Types = require("../src/ui/types")
local engineTypes = require("./lib/native_engine").types
local Nodes = require("./lib/nodes")
local overlay = require("./lib/overlay_world")
type Builder = (Facet.Controls, Facet.Host) -> OverlayProps.DialogSpec
type Log = { changes: { boolean }, dismissed: { string }, pressed: { string } }
local V2, UIT = engineTypes.Vector2, engineTypes.Enum.UserInputType
local noop = function() end
local function act(
	id: string,
	role: ("default" | "cancel" | "destructive")?,
	onActivate: (() -> ())?,
	extra: { enabled: boolean?, busy: boolean?, keepOpen: boolean? }?
): Facet.DialogAction
	return {
		id = id,
		label = id,
		role = role,
		enabled = if extra then extra.enabled else nil,
		busy = if extra then extra.busy else nil,
		keepOpen = if extra then extra.keepOpen else nil,
		onActivate = onActivate or noop,
	}
end
local function caller(accept: boolean?): (Compose.Value<boolean>, Log, (boolean) -> ())
	local open = Compose.cell(true)
	local log: Log = { changes = {}, dismissed = {}, pressed = {} }
	return open,
		log,
		function(nextValue: boolean)
			table.insert(log.changes, nextValue)
			if accept ~= false then
				open:set(nextValue)
			end
		end
end
local function standard(open: Compose.Value<boolean>, log: Log, change: (boolean) -> (), extra: Nodes.Fields?): Builder
	return function(_UI: Facet.Controls, Host: Facet.Host)
		local spec: OverlayProps.DialogSpec = {
			isPresented = open,
			onPresentedChange = change,
			onDismiss = function(reason: string)
				table.insert(log.dismissed, reason)
			end,
			title = "Leave the race?",
			content = function(): Instance
				return Host.TextLabel "Line" { Text = "Your lap will not count." }
			end,
			actions = {
				act("Stay", "cancel", function()
					table.insert(log.pressed, "Stay")
				end),
				act("Leave", "default", function()
					table.insert(log.pressed, "Leave")
				end),
			},
		}
		Nodes.merge(spec, extra)
		return spec
	end
end
local function mount(specOf: Builder, options: Types.Config?, setup: overlay.Setup?)
	return overlay.new(function(UI: Facet.Controls, Host: Facet.Host, _, gui)
		local opener = UI.Button "Opener" { label = "Open" }
		gui.SelectedObject = opener
		return Host.Frame { opener, UI.Dialog(specOf(UI, Host), "Confirm") }
	end, options, setup)
end
local function openDialog(
	own: (() -> ()) -> (),
	extra: Nodes.Fields?,
	options: Types.Config?,
	setup: overlay.Setup?,
	accept: boolean?
): (overlay.World, Compose.Value<boolean>, Log, (boolean) -> ())
	local open, log, change = caller(accept)
	local w = mount(standard(open, log, change, extra), options, setup)
	own(w.stop)
	return w, open, log, change
end
local function btn(w: overlay.World, id: string): TextButton
	return Nodes.as(Nodes.find(w.get("Actions", "Frame"), id), "TextButton")
end
local function listOf(w: overlay.World): UIListLayout
	return assert(w.get("Actions", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
end
local function poke(w: overlay.World, node: Instance, prop: string, value: unknown)
	w.engine.environment.poke(node, prop, value)
end
local function findTraverse(w: overlay.World): InputAction?
	for _, node in assert(w.screen.Parent):GetDescendants() do
		if node:IsA("InputAction") and node.Name == "Traverse" then
			return node
		end
	end
	return nil
end

return {
	V2 = V2,
	UIT = UIT,
	noop = noop,
	act = act,
	caller = caller,
	standard = standard,
	mount = mount,
	openDialog = openDialog,
	btn = btn,
	listOf = listOf,
	poke = poke,
	findTraverse = findTraverse,
}
