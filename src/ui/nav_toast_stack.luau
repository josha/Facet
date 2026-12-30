--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local Overlay = require("./overlay_types")
local ComposeTypes = require("../vendor/compose/src/core")
local parts = require("./overlay_parts")
local toastSchedule = require("./toast_schedule")
local reservations = require("./reservations")
local OverlayProps = require("./overlay_props")

export type Reason = Overlay.ToastDismissReason
export type Record = {
	spec: OverlayProps.ToastSpec,
	state: ComposeTypes.Value<string>,
	root: Frame,
	slot: Frame?,
	order: number,
	stack: Stack?,
	id: number?,
	pending: Reason?,
	torn: boolean,
	hovered: boolean,
	row: GuiObject?,
}
export type Stack = {
	schedule: toastSchedule.Schedule<Record, Reason>,
	inset: ComposeTypes.Value<number>,
	time: number,
	stop: (() -> ())?,
	lane: "action" | reservations.Edge,
	layer: GuiBase2d,
	container: Frame?,
	owner: ComposeTypes.Owner?,
	users: number,
	retained: boolean,
}

local MARGIN, GAP, ROW_Z = 8, 8, 70

return function(ctx: Types.Context, surfaces: Nav.Surfaces)
	local readReading = ctx.read<<Overlay.ToastReading>>
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local E, D2, V2, UD = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2, ctx.types.UDim
	local frames = runtime.host.frames
	local gui = surfaces.service("GuiService")
	local maxVisible = ctx.config.toastMaxVisible
	local queueCapacity = ctx.config.toastQueueCapacity
	assert(
		maxVisible == nil or (maxVisible >= 1 and maxVisible < math.huge and maxVisible % 1 == 0),
		"Facet toastMaxVisible must be a positive integer"
	)
	assert(
		queueCapacity == nil
			or queueCapacity == math.huge
			or (queueCapacity >= 1 and queueCapacity < math.huge and queueCapacity % 1 == 0),
		"Facet toastQueueCapacity must be a positive integer or math.huge"
	)
	local stacks: { [Instance]: { [string]: Stack } } = {}
	setmetatable(stacks, { __mode = "ks" })
	local actionRows: { [GuiObject]: boolean } = setmetatable({}, { __mode = "k" })
	local actionTokens: { [unknown]: boolean } = setmetatable({}, { __mode = "ks" })
	local selection: { returnTo: GuiObject? } = { returnTo = nil }
	local function status(record: Record, value: string)
		if record.state:peek() ~= value then
			record.state:set(value)
			value = record.state:peek()
			record.root:SetAttribute("ToastVisible", value == "shown")
			record.root:SetAttribute("ToastQueued", value == "queued")
		end
	end

	local function wanted(record: Record): boolean
		return not record.torn and (record.spec.isPresented == nil or read(record.spec.isPresented) == true)
	end

	local function restoreSelection(row: GuiObject?)
		if gui and row and surfaces.within(ctx.selection.get(), row) then
			local returnTo = selection.returnTo
			ctx.selection.set(if returnTo and returnTo.Parent then returnTo else nil)
		end
	end

	local function retire(record: Record, reason: Reason)
		record.id = nil
		status(record, "idle")
		local spec = record.spec
		restoreSelection(record.row)
		local change = spec.onPresentedChange
		if spec.isPresented ~= nil and change and not record.torn and wanted(record) then
			parts.call(change, nil, false, reason)
		end
		record.pending = nil
		if spec.onDismiss then
			spec.onDismiss(reason)
		end
	end

	local function offer(record: Record, reason: Reason, fn: () -> ())
		record.pending = reason
		parts.call(fn, function()
			if record.id ~= nil and wanted(record) then
				record.pending = nil
			end
		end)
	end

	local function dismiss(record: Record, reason: Reason)
		local stack, id = record.stack, record.id
		if stack and id then
			stack.schedule.dismiss(id, reason)
		end
	end

	local function finish(record: Record, reason: Reason)
		if record.torn or record.id == nil then
			return
		end
		local change = record.spec.onPresentedChange
		if record.spec.isPresented ~= nil and change then
			offer(record, reason, function()
				change(false, reason)
			end)
		else
			dismiss(record, reason)
		end
	end

	local function paused(stack: Stack): boolean
		if stack.lane ~= "action" and read(ctx.config.toastPaused) == true then
			return true
		end
		local top = stack.schedule.visible()[1]
		if stack.lane ~= "action" or top == nil then
			return false
		end
		local record = top.data
		if record.row == nil or record.hovered then
			return true
		end
		return (gui ~= nil and surfaces.within(ctx.selection.get(), record.row)) or #ctx.modalScopes:peek() > 0
	end

	local function releaseStack(stack: Stack)
		local lanes = stacks[stack.layer]
		if lanes and lanes[stack.lane] == stack then
			lanes[stack.lane] = nil
		end
		local owner = stack.owner
		stack.owner = nil
		if owner and not Compose.owner.isDisposed(owner) then
			Compose.owner.dispose(owner)
		end
	end

	local function stackFor(layer: GuiBase2d, lane: "action" | reservations.Edge): Stack
		local byLane = stacks[layer] or {}
		stacks[layer] = byLane
		local existing = byLane[lane]
		if existing then
			return existing
		end
		local stack: Stack
		local schedule: toastSchedule.Schedule<Record, Reason> = toastSchedule.new<<Record, Reason>>({
			maxVisible = if lane == "action" then 1 else maxVisible,
			queueCap = if lane == "action" then nil else queueCapacity,
			now = function(): number
				return stack.time
			end,
			onDismiss = function(entry: toastSchedule.Entry<Record>, reason: Reason)
				retire(entry.data, reason)
			end,
			onPropose = function(entry: toastSchedule.Entry<Record>, reason: Reason)
				finish(entry.data, reason)
			end,
			onChange = function()
				for _, entry in stack.schedule.queued() do
					entry.data.id = entry.id
					status(entry.data, "queued")
				end
				for index, entry in stack.schedule.visible() do
					local record = entry.data
					record.id = entry.id
					local order = if lane == "bottom" then -index else index
					if record.order ~= order then
						record.order = order
						if record.slot then
							record.slot.LayoutOrder = order
						end
					end
					status(record, "shown")
				end
				if stack.schedule.isEmpty() and stack.stop then
					stack.stop()
					stack.stop = nil
				end
			end,
		})
		local created: Stack = {
			schedule = schedule,
			inset = Compose.cell(0),
			time = 0,
			stop = nil,
			lane = lane,
			layer = layer,
			container = nil,
			owner = nil,
			users = 0,
			retained = false,
		}
		stack = created
		if lane ~= "action" then
			local lifetime = ctx.lifetime
			local retained = not Compose.owner.isDisposed(lifetime)
			local owner = if retained
				then Compose.owner.createChild(lifetime)
				else Compose.createRootOwner(function() end, runtime.reactor).owner
			stack.owner = owner
			stack.retained = retained
			Compose.withOwner(owner, function()
				local frame: Frame
				runtime.mount(function()
					local properties: Types.FrameNativeProps = {
						Name = "ToastStack",
						BackgroundTransparency = 1,
						Size = D2.new(1, -32, 1, 0),
						AnchorPoint = V2.new(0.5, 0),
						Position = D2.fromScale(0.5, 0),
						ZIndex = ROW_Z,
						Host.UIPadding {
							PaddingTop = function(use: ComposeTypes.Use)
								return UD.new(0, MARGIN + (if lane == "top" then use(stack.inset) else 0))
							end,
							PaddingBottom = function(use: ComposeTypes.Use)
								return UD.new(0, MARGIN + (if lane == "bottom" then use(stack.inset) else 0))
							end,
						},
						Host.UIListLayout {
							FillDirection = E.FillDirection.Vertical,
							HorizontalAlignment = E.HorizontalAlignment.Center,
							VerticalAlignment = if lane == "bottom"
								then E.VerticalAlignment.Bottom
								else E.VerticalAlignment.Top,
							SortOrder = E.SortOrder.LayoutOrder,
							Padding = UD.new(0, GAP),
						},
					}
					frame = Host.Frame(properties)
					return frame
				end, layer)
				stack.container = frame
				runtime.connect(frame, "AncestryChanged", function()
					if frame.Parent ~= layer then
						releaseStack(stack)
					end
				end)
			end)
		end
		byLane[lane] = stack
		return stack
	end

	local function clearReserved(stack: Stack)
		stack.inset:set(
			if stack.lane == "action"
				then reservations.reserved(stack.layer, "bottom", actionTokens)
				else reservations.reserved(stack.layer, stack.lane)
		)
	end

	local function push(record: Record)
		local stack = assert(record.stack)
		clearReserved(stack)
		if stack.stop == nil and frames then
			stack.stop = frames.onFrame(function(dt: number)
				if not paused(stack) then
					stack.time += dt
				end
				clearReserved(stack)
				stack.schedule.update()
			end)
		end
		local spec = record.spec
		local reading = if spec.reading then readReading(spec.reading) else nil
		local duration = if reading then reading.duration else spec.duration
		local readFloor = if reading then reading.readFloor else spec.readFloor
		if spec.action then
			duration = if duration then math.max(duration, readFloor or toastSchedule.DEFAULTS.readFloor) else math.huge
		end
		local id = stack.schedule.push({
			key = spec.key,
			priority = spec.priority,
			duration = duration,
			readFloor = readFloor,
			data = record,
			held = spec.isPresented ~= nil,
		})
		if record.state:peek() ~= "idle" then
			record.id = id
		end
	end
	local function trackReturn()
		if gui and gui.GetPropertyChangedSignal then
			local selected = ctx.selection.observe()
			Compose.watch(function(use: ComposeTypes.Use)
				local current = use(selected)
				if current == nil then
					return
				end
				for row in actionRows do
					if surfaces.within(current, row) then
						return
					end
				end
				selection.returnTo = current
			end)
		end
	end

	return {
		selection = selection,
		actionRows = actionRows,
		actionTokens = actionTokens,
		status = status,
		wanted = wanted,
		restoreSelection = restoreSelection,
		offer = offer,
		dismiss = dismiss,
		finish = finish,
		releaseStack = releaseStack,
		stackFor = stackFor,
		push = push,
		trackReturn = trackReturn,
	}
end
