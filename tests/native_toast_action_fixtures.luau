--!strict
local Nodes = require("./lib/nodes")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local overlay = require("./lib/overlay_world")
local Vector2 = require("./lib/native_engine").types.Vector2
type Caller = {
	shown: Compose.Value<boolean>,
	changes: { boolean },
	dismissed: { string },
	onPresentedChange: (presented: boolean, reason: Facet.ToastDismissReason?) -> (),
	onDismiss: (string) -> (),
}
local function caller(accept: boolean?): Caller
	local c: Caller = {
		shown = Compose.cell(false),
		changes = {},
		dismissed = {},
		onPresentedChange = function() end,
		onDismiss = function() end,
	}
	c.onPresentedChange = function(nextValue: boolean)
		table.insert(c.changes, nextValue)
		if accept ~= false then
			c.shown:set(nextValue)
		end
	end
	c.onDismiss = function(reason: string)
		table.insert(c.dismissed, reason)
	end
	return c
end
type Entry = { c: Caller, message: string?, spec: {}? }
local noop = function() end
local UNDO: Facet.ToastAction = { label = "Undo", onActivate = noop }
type MountOptions = { motionLevel: "normal" | "limited" | "none"?, size: Vector2?, runService: boolean? }
local function mount(list: { Entry }, options: MountOptions?)
	local o: MountOptions = options or {}
	local gate = Compose.cell(true)
	local w = overlay.new(
		function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Name = "Page",
				UI.Button "Content" { label = "Content" },
				Compose.show(gate, function()
					local nodes: { Facet.Child } = {}
					for index, entry in list do
						local spec: Facet.ToastSpec = {
							isPresented = entry.c.shown,
							message = entry.message or `Message {index}`,
							onPresentedChange = entry.c.onPresentedChange,
							onDismiss = entry.c.onDismiss,
							action = UNDO,
						}
						Nodes.merge(spec, entry.spec)
						table.insert(nodes, UI.Toast(spec, `S{index}`))
					end
					return Host.Frame { Name = "Holder", table.unpack(nodes) }
				end),
			}
		end,
		{ motionLevel = o.motionLevel or "none" },
		{ size = o.size or Vector2.new(390, 844), runService = o.runService }
	)
	return Nodes.extend(w, {
		gate = gate,
		rows = function(): number
			return #w.all("Snack", "GuiObject")
		end,
		message = function(): string?
			local rows = w.all("Snack", "GuiObject")
			local label = Nodes.maybe(Nodes.find(rows[#rows], "Message"), "TextLabel")
			return if label then label.Text else nil
		end,
	})
end
local function frames(w: overlay.World, seconds: number)
	w.advance(seconds, math.max(1, math.floor(seconds * 60 + 0.5)))
end

return {
	caller = caller,
	noop = noop,
	UNDO = UNDO,
	mount = mount,
	frames = frames,
}
