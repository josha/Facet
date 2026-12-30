--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local expect = Verify.expect
local Facet = require("../src")
type Use = Facet.Use
local toast_schedule = require("../src/ui/toast_schedule")
local Compose = require("../src/vendor/compose/src/core")
local overlay = require("./lib/overlay_world")
type ScheduleOptions = toast_schedule.Options
type ScheduleEntry = toast_schedule.Entry
type Fixture = {
	schedule: toast_schedule.Schedule,
	advance: (seconds: number) -> (),
	events: { { id: number, key: string?, reason: string } },
	keys: () -> string,
}
local function fixture(opts: ScheduleOptions?): Fixture
	local now = 0
	local events: { { id: number, key: string?, reason: string } } = {}
	local options: ScheduleOptions = opts or {}
	options.now = function()
		return now
	end
	options.onDismiss = function(entry: ScheduleEntry, reason: string)
		table.insert(events, { id = entry.id, key = entry.key, reason = reason })
	end
	local schedule = toast_schedule.new<<unknown, string>>(options)
	return {
		schedule = schedule,
		events = events,
		advance = function(seconds: number)
			now += seconds
			schedule.update()
		end,
		keys = function(): string
			local out: { string } = {}
			for _, entry in schedule.visible() do
				table.insert(out, tostring(entry.data))
			end
			return table.concat(out, ",")
		end,
	}
end
type Toasts = { world: overlay.World, shown: { Compose.Value<boolean> }, reasons: { string } }
local function toasts(specs: { Facet.ToastSpec }, options: ControlOptions?): Toasts
	local reasons: { string } = {}
	local shown: { Compose.Value<boolean> } = {}
	for index, spec in specs do
		shown[index] = Compose.cell(true)
		Nodes.merge(spec, {
			onDismiss = function(reason: string)
				table.insert(reasons, `{spec.message or "content"}:{reason}`)
			end,
		})
	end
	local world = overlay.new(function(UI: FacetControls, Host: RobloxHost)
		local children: { Facet.Child } = { UI.Button "Under" { label = "Under" } }
		for index, spec in specs do
			table.insert(
				children,
				Compose.show(function(use: Use)
					return use(shown[index])
				end, function()
					return UI.Toast(spec, `T{index}`)
				end)
			)
		end
		return Host.Frame { Name = "S", table.unpack(children) }
	end, options or { motionLevel = "none" })
	return { world = world, shown = shown, reasons = reasons }
end
local function slotOrder(row: Instance): number
	local slot = row:FindFirstAncestor("ToastSlot")
	assert(slot and slot:IsA("GuiObject"))
	return slot.LayoutOrder
end
local function rows(world: overlay.World): { GuiObject }
	local out = world.all("ToastRow", "GuiObject")
	table.sort(out, function(a: Instance, b: Instance)
		return slotOrder(a) < slotOrder(b)
	end)
	return out
end
local function messages(world: overlay.World): string
	local out = {}
	for _, row in rows(world) do
		table.insert(out, Nodes.as(Nodes.find(row, "Message"), "TextLabel").Text)
	end
	return table.concat(out, ",")
end

return {
	expect = expect,
	fixture = fixture,
	toasts = toasts,
	slotOrder = slotOrder,
	rows = rows,
	messages = messages,
}
