--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local listenerCalls = require("./listener_calls")

export type Phase = "Begin" | "End"
type Observer = (event: InputObject, processed: boolean, phase: Phase) -> ()
export type Wheel = (event: InputObject, processed: boolean) -> ()
type Watch = {
	observers: { Observer },
	starts: { (event: InputObject) -> () },
	ends: { (event: InputObject) -> () },
	wheels: { Wheel },
	movers: { (Vector2) -> () },
	holders: number,
	buttons: { [string]: boolean },
	held: ComposeTypes.Value<boolean>,
	connections: { RBXScriptConnection },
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
			observers = {},
			starts = {},
			ends = {},
			wheels = {},
			movers = {},
			holders = 0,
			buttons = {},
			held = ctx.Compose.cell(false),
			connections = {},
		}
		watch = created
		watches[input] = created
	end
	return input, watch
end

local function refresh(ctx: Types.Context, input: UserInputService, watch: Watch)
	local E = ctx.types.Enum
	local wanted = #watch.observers > 0
		or #watch.starts > 0
		or #watch.ends > 0
		or #watch.wheels > 0
		or #watch.movers > 0
		or watch.holders > 0
	if not wanted then
		for _, connection in watch.connections do
			connection:Disconnect()
		end
		table.clear(watch.connections)
		table.clear(watch.buttons)
		watch.held:set(false)
		return
	end
	if #watch.connections > 0 then
		return
	end
	local function button(kind: Enum.UserInputType): boolean
		return kind == E.UserInputType.MouseButton1
			or kind == E.UserInputType.MouseButton2
			or kind == E.UserInputType.MouseButton3
	end
	local function dispatch(event: InputObject, processed: boolean, phase: Phase, failures: { string }?): { string }?
		local kind = event.UserInputType
		local mouse = button(kind)
		if mouse then
			watch.buttons[kind.Name] = if phase == "Begin" then true else nil
			watch.held:set(next(watch.buttons) ~= nil)
		end
		if mouse or kind == E.UserInputType.Touch then
			return listenerCalls.each(watch.observers, failures, event, processed, phase)
		end
		return failures
	end
	table.clear(watch.buttons)
	if input.GetMouseButtonsPressed then
		for _, event in input:GetMouseButtonsPressed() do
			if button(event.UserInputType) then
				watch.buttons[event.UserInputType.Name] = true
			end
		end
	end
	watch.held:set(next(watch.buttons) ~= nil)
	table.insert(
		watch.connections,
		input.InputBegan:Connect(function(event: InputObject, processed: boolean)
			local failures = listenerCalls.each(watch.starts, nil, event)
			listenerCalls.report(dispatch(event, processed == true, "Begin", failures))
		end)
	)
	table.insert(
		watch.connections,
		input.InputEnded:Connect(function(event: InputObject, processed: boolean)
			local failures = listenerCalls.each(watch.ends, nil, event)
			listenerCalls.report(dispatch(event, processed == true, "End", failures))
		end)
	)
	table.insert(
		watch.connections,
		input.InputChanged:Connect(function(event: InputObject, processed: boolean)
			if event.UserInputType == E.UserInputType.MouseWheel then
				listenerCalls.report(listenerCalls.each(watch.wheels, nil, event, processed == true))
			elseif event.UserInputType == E.UserInputType.MouseMovement and #watch.movers > 0 then
				listenerCalls.report(
					listenerCalls.each(watch.movers, nil, ctx.types.Vector2.new(event.Position.X, event.Position.Y))
				)
			end
		end)
	)
end

local function add<T>(ctx: Types.Context, list: (Watch) -> { T }, listener: T): () -> ()
	local input, watch = watchOf(ctx)
	if input == nil or watch == nil then
		return function() end
	end
	local listeners = list(watch)
	table.insert(listeners, listener)
	refresh(ctx, input, watch)
	local removed = false
	return function()
		if removed then
			return
		end
		removed = true
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
		refresh(ctx, input, watch)
	end
end

local function observe(ctx: Types.Context, listener: Observer): () -> ()
	return add(ctx, function(watch: Watch): { Observer }
		return watch.observers
	end, listener)
end

local function began(ctx: Types.Context, listener: (event: InputObject) -> ()): () -> ()
	return add(ctx, function(watch: Watch): { (event: InputObject) -> () }
		return watch.starts
	end, listener)
end

local function ended(ctx: Types.Context, listener: (event: InputObject) -> ()): () -> ()
	return add(ctx, function(watch: Watch): { (event: InputObject) -> () }
		return watch.ends
	end, listener)
end

local function wheel(ctx: Types.Context, listener: Wheel): () -> ()
	return add(ctx, function(watch: Watch): { Wheel }
		return watch.wheels
	end, listener)
end

local function movement(ctx: Types.Context, listener: (Vector2) -> ()): () -> ()
	return add(ctx, function(watch: Watch): { (Vector2) -> () }
		return watch.movers
	end, listener)
end

local function held(ctx: Types.Context): ComposeTypes.ReadOnlyValue<boolean>
	local input, watch = watchOf(ctx)
	if input == nil or watch == nil then
		return ctx.Compose.cell(false)
	end
	watch.holders += 1
	refresh(ctx, input, watch)
	ctx.Compose.cleanup(function()
		watch.holders -= 1
		refresh(ctx, input, watch)
	end)
	return watch.held
end

return table.freeze({
	observe = observe,
	began = began,
	ended = ended,
	held = held,
	wheel = wheel,
	movement = movement,
})
