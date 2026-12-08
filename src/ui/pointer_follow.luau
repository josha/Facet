--!strict
local ComposeTypes = require("../vendor/compose/core")
local Types = require("./types")
local outsidePress = require("./outside_press")
local pointerService = require("./pointer_service")

export type Handlers = {
	moved: (Vector2) -> (),
	ended: (cancelled: boolean, at: Vector2) -> (),
}

local function follow(ctx: Types.Context, input: InputObject, handlers: Handlers): () -> ()
	local Compose, E, V2 = ctx.Compose, ctx.types.Enum, ctx.types.Vector2
	local function at(): Vector2
		local position = input.Position
		return V2.new(position.X, position.Y)
	end
	local state = input.UserInputState
	if state == E.UserInputState.End or state == E.UserInputState.Cancel then
		handlers.ended(state == E.UserInputState.Cancel, at())
		return function() end
	end
	local caller = Compose.currentOwner()
	local connections: { RBXScriptConnection } = {}
	local owner: ComposeTypes.Owner? = nil
	local done = false
	local function stop()
		if done then
			return
		end
		done = true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		local scope = owner
		owner = nil
		if scope then
			ComposeTypes.owner.dispose(scope)
		end
	end
	local function moved(position: Vector2)
		if caller == nil then
			handlers.moved(position)
		elseif ComposeTypes.owner.isDisposed(caller) then
			stop()
		else
			Compose.withOwner(caller, function()
				handlers.moved(position)
			end)
		end
	end
	local function ended(cancelled: boolean, position: Vector2)
		if caller == nil then
			handlers.ended(cancelled, position)
		elseif not ComposeTypes.owner.isDisposed(caller) then
			Compose.withOwner(caller, function()
				handlers.ended(cancelled, position)
			end)
		end
	end
	table.insert(
		connections,
		input:GetPropertyChangedSignal("UserInputState"):Connect(function()
			local now = input.UserInputState
			if done or (now ~= E.UserInputState.End and now ~= E.UserInputState.Cancel) then
				return
			end
			stop()
			ended(now == E.UserInputState.Cancel, at())
		end)
	)
	local kind = input.UserInputType
	if kind == E.UserInputType.Touch then
		table.insert(
			connections,
			input:GetPropertyChangedSignal("Position"):Connect(function()
				if not done then
					moved(at())
				end
			end)
		)
	elseif
		kind == E.UserInputType.MouseButton1
		or kind == E.UserInputType.MouseButton2
		or kind == E.UserInputType.MouseButton3
	then
		local scope = Compose.createOwner()
		owner = scope
		Compose.withOwner(scope, function()
			local pointer = pointerService.pointerOf(ctx)
			local mouse = pointer.mouse
			local last = mouse:peek()
			Compose.watch(function(use: ComposeTypes.Use)
				local position = use(mouse)
				if position and position ~= last and not done then
					last = position
					moved(position)
				end
			end)
			Compose.watch(function(use: ComposeTypes.Use)
				if use(pointer.live) then
					return
				end
				Compose.cleanup(outsidePress.movement(ctx, function(position: Vector2)
					if position ~= last and not done then
						last = position
						moved(position)
					end
				end))
			end)
		end)
	end
	return stop
end

return table.freeze({ follow = follow })
