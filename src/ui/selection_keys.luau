--!strict
local Shared = require("./types")

export type Subscription = {
	codes: { [string]: boolean },
	began: (Enum.KeyCode, InputObject) -> (),
	ended: ((Enum.KeyCode, InputObject) -> ())?,
	changed: ((Enum.KeyCode, InputObject) -> ())?,
}
type Entry = { subscription: Subscription, live: boolean }
type Tracker = {
	users: number,
	subscribers: { Entry },
	pressed: { [string]: { [string]: boolean } },
	sticks: { [string]: Vector2 },
	connections: { RBXScriptConnection },
}

local trackers: { [UserInputService]: Tracker } = setmetatable({}, { __mode = "k" })

local function codeOf(event: InputObject): (Enum.KeyCode?, string?)
	local code = event.KeyCode
	if code == nil or code.Name == "Unknown" then
		return nil, nil
	end
	return code, code.Name
end

local function deliver(tracker: Tracker, event: InputObject, phase: "began" | "ended" | "changed"): ()
	local code, name = codeOf(event)
	if code == nil or name == nil then
		return
	end
	for _, entry in table.clone(tracker.subscribers) do
		local subscription = entry.subscription
		if entry.live and subscription.codes[name] then
			local listener = if phase == "began"
				then subscription.began
				elseif phase == "ended" then subscription.ended
				else subscription.changed
			if listener then
				listener(code, event)
			end
		end
	end
end

local function open(ctx: Shared.Context, input: UserInputService): Tracker
	local existing = trackers[input]
	if existing then
		existing.users += 1
		return existing
	end
	local zero = ctx.types.Vector2.zero
	local tracker: Tracker = { users = 1, subscribers = {}, pressed = {}, sticks = {}, connections = {} }
	trackers[input] = tracker
	local function device(event: InputObject): string
		local kind = event.UserInputType
		return if kind then kind.Name else "None"
	end
	local function stick(event: InputObject, ended: boolean): ()
		if event.KeyCode.Name ~= "Thumbstick1" then
			return
		end
		local position = event.Position
		tracker.sticks[device(event)] = if ended or position == nil
			then zero
			else ctx.types.Vector2.new(position.X, position.Y)
	end
	table.insert(
		tracker.connections,
		input.InputBegan:Connect(function(event: InputObject)
			local _, name = codeOf(event)
			if name == nil then
				return
			end
			local held = tracker.pressed[device(event)]
			if held == nil then
				held = {}
				tracker.pressed[device(event)] = held
			end
			assert(held)[name] = true
			stick(event, false)
			deliver(tracker, event, "began")
		end)
	)
	table.insert(
		tracker.connections,
		input.InputEnded:Connect(function(event: InputObject)
			local _, name = codeOf(event)
			if name == nil then
				return
			end
			local held = tracker.pressed[device(event)]
			if held then
				held[name] = nil
			end
			stick(event, true)
			deliver(tracker, event, "ended")
		end)
	)
	table.insert(
		tracker.connections,
		input.InputChanged:Connect(function(event: InputObject)
			local _, name = codeOf(event)
			if name == nil then
				return
			end
			stick(event, false)
			deliver(tracker, event, "changed")
		end)
	)
	return tracker
end

local function close(input: UserInputService, tracker: Tracker): ()
	tracker.users -= 1
	if tracker.users > 0 or trackers[input] ~= tracker then
		return
	end
	trackers[input] = nil
	for _, connection in tracker.connections do
		connection:Disconnect()
	end
	table.clear(tracker.connections)
	table.clear(tracker.subscribers)
	table.clear(tracker.pressed)
	table.clear(tracker.sticks)
end

local function acquire(ctx: Shared.Context): () -> ()
	local input = ctx.config.userInputService
	if input == nil then
		return function() end
	end
	local tracker = open(ctx, input)
	local released = false
	return function()
		if not released then
			released = true
			close(input, tracker)
		end
	end
end

local function subscribe(ctx: Shared.Context, subscription: Subscription): () -> ()
	local input = ctx.config.userInputService
	if input == nil then
		return function() end
	end
	local tracker = open(ctx, input)
	local entry: Entry = { subscription = subscription, live = true }
	table.insert(tracker.subscribers, entry)
	return function()
		if not entry.live then
			return
		end
		entry.live = false
		local index = table.find(tracker.subscribers, entry)
		if index then
			table.remove(tracker.subscribers, index)
		end
		close(input, tracker)
	end
end

local function trackerOf(ctx: Shared.Context): Tracker?
	local input = ctx.config.userInputService
	return if input then trackers[input] else nil
end

local function held(ctx: Shared.Context, code: Enum.KeyCode, pad: Enum.UserInputType?): boolean
	local tracker = trackerOf(ctx)
	if tracker == nil then
		return false
	end
	if pad then
		local keys = tracker.pressed[pad.Name]
		return keys ~= nil and keys[code.Name] == true
	end
	for _, keys in tracker.pressed do
		if keys[code.Name] then
			return true
		end
	end
	return false
end

local function anyHeld(ctx: Shared.Context, codes: { Enum.KeyCode }): boolean
	for _, code in codes do
		if held(ctx, code) then
			return true
		end
	end
	return false
end

local function stick(ctx: Shared.Context, pad: Enum.UserInputType): Vector2
	local tracker = trackerOf(ctx)
	local position = if tracker then tracker.sticks[pad.Name] else nil
	return position or ctx.types.Vector2.zero
end

return table.freeze({
	acquire = acquire,
	subscribe = subscribe,
	held = held,
	anyHeld = anyHeld,
	stick = stick,
})
