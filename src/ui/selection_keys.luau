--!strict
local Shared = require("./types")
local listenerCalls = require("./listener_calls")

export type Subscription = {
	codes: { [string]: boolean },
	began: (Enum.KeyCode, InputObject) -> (),
	ended: ((Enum.KeyCode, InputObject) -> ())?,
	changed: ((Enum.KeyCode, InputObject) -> ())?,
}
type Entry = { subscription: Subscription, live: boolean, names: { string } }
type Tracker = { subscribers: { Entry }, wanted: { [string]: number }, connections: { RBXScriptConnection } }

local trackers: { [UserInputService]: Tracker } = setmetatable({}, { __mode = "ks" })

local function deliver(tracker: Tracker, event: InputObject, phase: "began" | "ended" | "changed"): ()
	local code = event.KeyCode
	if code == nil or tracker.wanted[code.Name] == nil then
		return
	end
	local failures: { string }? = nil
	for _, entry in table.clone(tracker.subscribers) do
		local subscription = entry.subscription
		if entry.live and subscription.codes[code.Name] then
			local listener = if phase == "began"
				then subscription.began
				elseif phase == "ended" then subscription.ended
				else subscription.changed
			if listener then
				failures = listenerCalls.call(failures, listener, code, event)
			end
		end
	end
	listenerCalls.report(failures)
end

local function open(input: UserInputService): Tracker
	local existing = trackers[input]
	if existing then
		return existing
	end
	local tracker: Tracker = { subscribers = {}, wanted = {}, connections = {} }
	trackers[input] = tracker
	table.insert(
		tracker.connections,
		input.InputBegan:Connect(function(event: InputObject)
			deliver(tracker, event, "began")
		end)
	)
	table.insert(
		tracker.connections,
		input.InputEnded:Connect(function(event: InputObject)
			deliver(tracker, event, "ended")
		end)
	)
	table.insert(
		tracker.connections,
		input.InputChanged:Connect(function(event: InputObject)
			deliver(tracker, event, "changed")
		end)
	)
	return tracker
end

local function close(input: UserInputService, tracker: Tracker): ()
	if #tracker.subscribers > 0 or trackers[input] ~= tracker then
		return
	end
	trackers[input] = nil
	for _, connection in tracker.connections do
		connection:Disconnect()
	end
	table.clear(tracker.connections)
end

local function subscribe(ctx: Shared.Context, subscription: Subscription): () -> ()
	local input = ctx.config.userInputService
	if input == nil then
		return function() end
	end
	local tracker = open(input)
	local names: { string } = {}
	for name, on in subscription.codes do
		if on then
			table.insert(names, name)
			tracker.wanted[name] = (tracker.wanted[name] or 0) + 1
		end
	end
	local entry: Entry = { subscription = subscription, live = true, names = names }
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
		for _, name in entry.names do
			local count = (tracker.wanted[name] or 1) - 1
			tracker.wanted[name] = if count > 0 then count else nil
		end
		close(input, tracker)
	end
end

local function padHeld(input: UserInputService, code: Enum.KeyCode, pad: Enum.UserInputType): boolean
	return input.IsGamepadButtonDown ~= nil and input:IsGamepadButtonDown(pad, code)
end

local function held(ctx: Shared.Context, code: Enum.KeyCode, pad: Enum.UserInputType?): boolean
	local input = ctx.config.userInputService
	if input == nil then
		return false
	end
	local keyboard = input.IsKeyDown ~= nil and input:IsKeyDown(code)
	if pad then
		return if pad.Name == "Keyboard" then keyboard else padHeld(input, code, pad)
	end
	if keyboard then
		return true
	end
	for _, navigation in ctx.navigationGamepads() do
		if padHeld(input, code, navigation) then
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
	local Vector2 = ctx.types.Vector2
	local input = ctx.config.userInputService
	if input == nil or input.GetGamepadState == nil then
		return Vector2.zero
	end
	for _, state in input:GetGamepadState(pad) do
		if state.KeyCode.Name == "Thumbstick1" then
			return Vector2.new(state.Position.X, state.Position.Y)
		end
	end
	return Vector2.zero
end

return table.freeze({
	subscribe = subscribe,
	held = held,
	anyHeld = anyHeld,
	stick = stick,
})
