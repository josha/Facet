--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local listenerCalls = require("./listener_calls")

export type Phase = "Begin" | "Change" | "End"
export type ContactListener = (event: InputObject, processed: boolean, phase: Phase) -> ()
export type PanListener = (
	points: { Vector2 },
	translation: Vector2,
	velocity: Vector2,
	state: Enum.UserInputState,
	processed: boolean
) -> ()
export type PinchListener = (
	points: { Vector2 },
	scale: number,
	velocity: number,
	state: Enum.UserInputState,
	processed: boolean
) -> ()
export type LongPressListener = (points: { Vector2 }, state: Enum.UserInputState, processed: boolean) -> ()
export type Fingers = {
	free: ComposeTypes.ReadOnlyValue<boolean>,
	lifted: ComposeTypes.ReadOnlyValue<boolean>,
}
type Tracker = {
	fingers: { [InputObject]: boolean },
	free: ComposeTypes.Value<boolean>,
	lifted: ComposeTypes.Value<boolean>,
}
type Group = { count: number, connections: { RBXScriptConnection } }
type Watch = {
	contacts: { ContactListener },
	pans: { PanListener },
	pinches: { PinchListener },
	longPresses: { LongPressListener },
	trackers: { Tracker },
	groups: { [string]: Group },
}

local watches: { [UserInputService]: Watch } = setmetatable({}, { __mode = "ks" })

local function watchOf(ctx: Types.Context): (UserInputService?, Watch?)
	local input = ctx.config.userInputService
	if input == nil then
		return nil, nil
	end
	local watch = watches[input]
	if watch == nil then
		local created: Watch = {
			contacts = {},
			pans = {},
			pinches = {},
			longPresses = {},
			trackers = {},
			groups = {},
		}
		watch = created
		watches[input] = created
	end
	return input, watch
end

local function lifted(tracker: Tracker, event: InputObject): ()
	tracker.fingers[event] = nil
	tracker.free:set(next(tracker.fingers) == nil)
	tracker.lifted:set(true)
end

local function landed(tracker: Tracker, event: InputObject): ()
	tracker.fingers[event] = true
	tracker.free:set(false)
end

local function connect(
	input: UserInputService,
	watch: Watch,
	name: string,
	touch: Enum.UserInputType
): { RBXScriptConnection }
	local function emit(event: InputObject, processed: boolean?, phase: Phase)
		if event.UserInputType ~= touch then
			return
		end
		listenerCalls.report(listenerCalls.each(watch.contacts, nil, event, processed == true, phase))
	end
	local function lift(event: InputObject)
		local failures: { string }? = nil
		for _, tracker in table.clone(watch.trackers) do
			if table.find(watch.trackers, tracker) then
				failures = listenerCalls.call(failures, lifted, tracker, event)
			end
		end
		listenerCalls.report(failures)
	end
	if name == "contacts" then
		return {
			input.InputBegan:Connect(function(event: InputObject, processed: boolean)
				emit(event, processed, "Begin")
			end),
			input.InputChanged:Connect(function(event: InputObject, processed: boolean)
				emit(event, processed, "Change")
			end),
			input.InputEnded:Connect(function(event: InputObject, processed: boolean)
				emit(event, processed, "End")
			end),
		}
	elseif name == "fingers" then
		return {
			input.TouchStarted:Connect(function(event: InputObject)
				local failures: { string }? = nil
				for _, tracker in table.clone(watch.trackers) do
					if table.find(watch.trackers, tracker) then
						failures = listenerCalls.call(failures, landed, tracker, event)
					end
				end
				listenerCalls.report(failures)
			end),
			input.TouchEnded:Connect(lift),
			input.InputEnded:Connect(function(event: InputObject)
				if event.UserInputType == touch then
					lift(event)
				end
			end),
		}
	elseif name == "longPress" then
		return {
			input.TouchLongPress:Connect(function(points: { Vector2 }, state: Enum.UserInputState, processed: boolean)
				listenerCalls.report(listenerCalls.each(watch.longPresses, nil, points, state, processed == true))
			end),
		}
	elseif name == "pan" then
		return {
			input.TouchPan:Connect(
				function(
					points: { Vector2 },
					translation: Vector2,
					velocity: Vector2,
					state: Enum.UserInputState,
					processed: boolean
				)
					listenerCalls.report(
						listenerCalls.each(watch.pans, nil, points, translation, velocity, state, processed)
					)
				end
			),
		}
	end
	return {
		input.TouchPinch:Connect(
			function(
				points: { Vector2 },
				scale: number,
				velocity: number,
				state: Enum.UserInputState,
				processed: boolean
			)
				listenerCalls.report(listenerCalls.each(watch.pinches, nil, points, scale, velocity, state, processed))
			end
		),
	}
end

local function hold(ctx: Types.Context, name: string): (() -> ())?
	local input, watch = watchOf(ctx)
	if input == nil or watch == nil then
		return nil
	end
	local group = watch.groups[name]
	if group == nil then
		local created: Group = { count = 0, connections = {} }
		group = created
		watch.groups[name] = created
	end
	local current = assert(group)
	current.count += 1
	if current.count == 1 then
		current.connections = connect(input, watch, name, ctx.types.Enum.UserInputType.Touch)
	end
	local released = false
	return function()
		if released then
			return
		end
		released = true
		current.count -= 1
		if current.count == 0 then
			for _, connection in current.connections do
				connection:Disconnect()
			end
			table.clear(current.connections)
		end
	end
end

local function add<T>(ctx: Types.Context, name: string, list: (Watch) -> { T }, listener: T): () -> ()
	local _, watch = watchOf(ctx)
	local release = hold(ctx, name)
	if watch == nil or release == nil then
		return function() end
	end
	local listeners = list(watch)
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
		release()
	end
end

local function contacts(ctx: Types.Context, listener: ContactListener): () -> ()
	return add(ctx, "contacts", function(watch: Watch): { ContactListener }
		return watch.contacts
	end, listener)
end

local function pan(ctx: Types.Context, listener: PanListener): () -> ()
	return add(ctx, "pan", function(watch: Watch): { PanListener }
		return watch.pans
	end, listener)
end

local function longPress(ctx: Types.Context, listener: LongPressListener): () -> ()
	return add(ctx, "longPress", function(watch: Watch): { LongPressListener }
		return watch.longPresses
	end, listener)
end

local function pinch(ctx: Types.Context, listener: PinchListener): () -> ()
	return add(ctx, "pinch", function(watch: Watch): { PinchListener }
		return watch.pinches
	end, listener)
end

local function track(ctx: Types.Context): Fingers
	local fingers: { [InputObject]: boolean } = {}
	local tracker: Tracker = { fingers = fingers, free = ctx.Compose.cell(true), lifted = ctx.Compose.cell(false) }
	ctx.Compose.cleanup(add(ctx, "fingers", function(watch: Watch): { Tracker }
		return watch.trackers
	end, tracker))
	return { free = tracker.free, lifted = tracker.lifted }
end

return table.freeze({ contacts = contacts, track = track, pan = pan, pinch = pinch, longPress = longPress })
