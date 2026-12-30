--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local toastSchedule = require("./toast_schedule")
local motion = require("./motion")
local OverlayProps = require("./overlay_props")
local visualTarget = require("./visual_target")
local stackOf = require("./nav_toast_stack")
local rowsOf = require("./nav_toast_rows")

local actionModule: typeof(require("./nav_toast_action"))? = nil

local KEYS = {
	"message",
	"content",
	"icon",
	"action",
	"closeButton",
	"isPresented",
	"onPresentedChange",
	"key",
	"priority",
	"duration",
	"readFloor",
	"reading",
	"position",
	"width",
	"fade",
	"onDismiss",
}
local PASSIVE_ONLY = { "content", "position", "width", "fade" }

return function(ctx: Types.Context, UI: ControlTypes.Controls, surfaces: Nav.Surfaces): ()
	local readParent = ctx.read<<GuiBase2d?>>
	local readReading = ctx.read<<Overlay.ToastReading>>
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local D2 = ctx.types.UDim2
	local stacks = stackOf(ctx, surfaces)
	local rows = rowsOf(ctx, surfaces)
	local status, wanted, dismiss, push = stacks.status, stacks.wanted, stacks.dismiss, stacks.push
	local passiveRow = rows.passiveRow
	local actionRow: ((stackOf.Record, stackOf.Stack, Nav.PresencePhase?) -> Instance)? = nil
	local function interactiveRow(record: stackOf.Record, stack: stackOf.Stack, phase: Nav.PresencePhase?): Instance
		local build = actionRow
		if build == nil then
			local factory = actionModule or require("./nav_toast_action")
			actionModule = factory
			local made = factory(ctx, UI, surfaces, stacks, rows)
			actionRow = made
			return made(record, stack, phase)
		end
		return build(record, stack, phase)
	end

	local function validateReading(value: Overlay.ToastReading)
		assert(type(value) == "table", "Facet UI.Toast: reading must contain duration and optional readFloor")
		assert(
			type(value.duration) == "number" and value.duration >= 0 and value.duration < math.huge,
			"Facet UI.Toast: reading.duration is seconds, 0 or more"
		)
		assert(
			value.readFloor == nil
				or (type(value.readFloor) == "number" and value.readFloor >= 0 and value.readFloor < math.huge),
			"Facet UI.Toast: reading.readFloor is seconds, 0 or more"
		)
	end

	local function validate(spec: OverlayProps.ToastSpec)
		local where = "UI.Toast"
		local fields = (spec :: unknown) :: { [string]: unknown }
		local interactive = spec.action ~= nil
		if spec.reading ~= nil then
			assert(
				spec.duration == nil and spec.readFloor == nil,
				"Facet UI.Toast: reading replaces duration and readFloor; give only one timing form"
			)
			validateReading(readReading(spec.reading))
		end
		if (spec.message == nil) == (spec.content == nil) then
			error(`Facet {where}: give exactly one of message or content`, 0)
		end
		if spec.message ~= nil and not parts.bound(ctx, spec.message, "string") then
			error(`Facet {where}: message is a string or a bound string`, 0)
		end
		if spec.content ~= nil and type(spec.content) ~= "function" then
			error(`Facet {where}: content is a factory that returns the body`, 0)
		end
		if interactive then
			for _, key in PASSIVE_ONLY do
				if fields[key] ~= nil then
					error(`Facet {where}: {key} is for a toast without an action; one with an action docks bottom`, 0)
				end
			end
			if type(spec.action) ~= "table" then
				error(`Facet {where}: action must be \{ label, onActivate }`, 0)
			end
			local action = spec.action
			parts.known(where, (action :: unknown) :: { [string]: unknown }, { "label", "onActivate" }, "action")
			if not parts.bound(ctx, action.label, "string") or type(action.onActivate) ~= "function" then
				error(`Facet {where}: action needs a label and an onActivate function`, 0)
			end
		elseif spec.closeButton ~= nil then
			error(`Facet {where}: closeButton needs an action; a toast without one is display-only`, 0)
		end
		if spec.closeButton ~= nil and type(spec.closeButton) ~= "boolean" then
			error(`Facet {where}: closeButton must be true or false`, 0)
		end
		if spec.icon ~= nil and (type(spec.icon) ~= "string" or spec.icon == "") then
			error(`Facet {where}: icon must be an icon name or an image source`, 0)
		end
		if spec.position ~= nil and spec.position ~= "top" and spec.position ~= "bottom" then
			error(`Facet {where}: position is top or bottom`, 0)
		end
		if spec.width ~= nil and spec.width ~= "fill" and spec.width ~= "hug" then
			error(`Facet {where}: width is fill or hug`, 0)
		end
		for _, key in { "duration", "readFloor" } do
			local value = fields[key]
			if value ~= nil and not (type(value) == "number" and value >= 0 and value < math.huge) then
				error(`Facet {where}: {key} is seconds, 0 or more`, 0)
			end
		end
		if spec.priority ~= nil and not (type(spec.priority) == "number" and math.abs(spec.priority) < math.huge) then
			error(`Facet {where}: priority is a finite number`, 0)
		end
		if spec.key ~= nil and type(spec.key) ~= "string" then
			error(`Facet {where}: key is a string`, 0)
		end
		if spec.fade ~= nil and type(spec.fade) ~= "boolean" then
			error(`Facet {where}: fade is a boolean`, 0)
		end
		for _, key in { "onDismiss", "onPresentedChange" } do
			if fields[key] ~= nil and type(fields[key]) ~= "function" then
				error(`Facet {where}: {key} is a function`, 0)
			end
		end
		if spec.isPresented ~= nil and not parts.bound(ctx, spec.isPresented, "boolean") then
			error(`Facet {where}: isPresented is the caller's boolean fact`, 0)
		end
		local endsItself = not interactive or spec.closeButton ~= false or spec.duration ~= nil or spec.reading ~= nil
		if spec.isPresented ~= nil and endsItself and spec.onPresentedChange == nil then
			error(
				`Facet {where}: a bound toast that can end itself (a duration or a close button) needs `
					.. "onPresentedChange. A read-only one has an action, closeButton = false and no duration.",
				0
			)
		end
		if spec.isPresented == nil and spec.onPresentedChange ~= nil then
			error(`Facet {where}: onPresentedChange answers isPresented; give both or neither`, 0)
		end
	end

	UI.Toast = ctx.construct("Toast", function(spec: OverlayProps.ToastSpec): Frame
		validate(spec)
		local interactive = spec.action ~= nil
		local level = motion.level(ctx)
		if interactive then
			stacks.trackReturn()
		end
		local properties =
			ctx.props(spec, KEYS, { Name = "Toast", BackgroundTransparency = 1, Size = D2.fromOffset(0, 0) })
		local visible = properties.Visible
		properties.Visible = false
		local root = Host.Frame(properties)
		visualTarget.create(Compose, root)
		root:SetAttribute("FacetOverlayPlaceholder", true)
		local record: stackOf.Record = {
			spec = spec,
			state = Compose.cell(""),
			root = root,
			slot = nil,
			order = 0,
			stack = nil,
			id = nil,
			pending = nil,
			torn = false,
			hovered = false,
			row = nil,
		}
		status(record, "idle")
		local armed = wanted(record)
		local ready = Compose.cell(false)
		local function sync()
			if armed and record.stack and record.id == nil then
				armed = false
				push(record)
			end
		end
		local function locate()
			local collector = root:FindFirstAncestorWhichIsA("LayerCollector")
			local configured = if not interactive then ctx.config.toastParent else nil
			local layer = if collector == nil
				then nil
				elseif configured ~= nil then readParent(configured)
				else surfaces.parent(root)
			if record.stack == nil and layer then
				local stack = stacks.stackFor(layer, if interactive then "action" else spec.position or "top")
				record.stack = stack
				stack.users += 1
				ready:set(true)
				sync()
			end
		end
		runtime.connect(root, "AncestryChanged", locate)
		if not interactive and ctx.config.toastParent ~= nil then
			Compose.watch(function(use: ComposeTypes.Use)
				readParent(ctx.config.toastParent, use)
				locate()
			end)
		end
		if spec.reading ~= nil then
			local last = readReading(spec.reading)
			Compose.watch(function(use: ComposeTypes.Use)
				local value = readReading(spec.reading, use)
				if value == last then
					return
				end
				validateReading(value)
				last = value
				local stack, id = record.stack, record.id
				if stack and id then
					local floor = value.readFloor or toastSchedule.DEFAULTS.readFloor
					local seconds = if interactive then math.max(value.duration, floor) else value.duration
					if stack.schedule.renew(id, seconds, value.readFloor) then
						record.pending = nil
					end
				end
			end)
		end
		locate()
		if spec.isPresented ~= nil then
			local last = armed
			Compose.watch(function(use: ComposeTypes.Use)
				local want = read(spec.isPresented, use) == true
				if want == last then
					return
				end
				last = want
				armed = want
				if want then
					sync()
				else
					dismiss(record, record.pending or "cancel")
				end
			end)
		end
		Compose.cleanup(function()
			record.torn = true
			armed = false
			dismiss(record, if spec.isPresented ~= nil then "cancel" else "manual")
			local stack = record.stack
			if stack then
				stack.users -= 1
				if stack.users == 0 and not stack.retained then
					stacks.releaseStack(stack)
				end
			end
		end)
		surfaces.attach(root, {
			Compose.show(ready, function()
				return surfaces.overlay(root, function(use: ComposeTypes.Use): boolean
					return use(record.state) == "shown" and read(visible, use) ~= false
				end, function(phase)
					local stack = assert(record.stack)
					return if interactive
						then interactiveRow(record, stack, phase)
						else passiveRow(record, stack, phase)
				end, {
					parent = function(): GuiBase2d?
						return if record.stack then record.stack.container else nil
					end,
					presence = {
						exit = function(): ComposeTypes.Exiting
							local current = level()
							if current == "none" then
								return { completed = Compose.cell(true) }
							end
							local seconds = if current == "limited"
								then ctx.metric("motion.reducedFade")
								else ctx.metric("motion.toast.exit")
							return { completed = runtime.timeline({ duration = seconds }).completed }
						end,
					},
				})
			end),
		})
		return root
	end)
end
