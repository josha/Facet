--!strict
local Types = require("./types")
local pointerFollow = require("./pointer_follow")
local pointerService = require("./pointer_service")

export type Phase = "press" | "begin" | "move" | "end" | "cancel"
export type Scrub = (Phase, (string | number)?) -> boolean
export type Options = {
	box: TextBox,
	ctx: Types.Context,
	policy: () -> string?,
	disabled: () -> boolean,
	onScrub: Scrub?,
}
type Press = {
	input: InputObject,
	touch: boolean,
	stop: (() -> ())?,
	start: Vector3?,
	scrub: boolean,
	promoted: boolean,
	gate: number,
}

local POINTER_SLOP, TOUCH_SLOP = 6, 14

return function(options: Options): () -> ()
	local box, ctx = options.box, options.ctx
	local Compose, E = ctx.Compose, ctx.types.Enum
	local pending: string? = nil
	local deciding: string? = nil
	local stopDeciding: (() -> ())? = nil
	local function undecide()
		deciding = nil
		local stop = stopDeciding
		stopDeciding = nil
		if stop then
			stop()
		end
	end
	local press: Press? = nil
	local mouse: InputObject? = nil
	local promoted = Compose.cell(false)
	pointerService.pointerOf(ctx)
	local function select(policy: string)
		if options.disabled() or not box:IsFocused() then
			return
		end
		box.CursorPosition = #box.Text + 1
		box.SelectionStart = if policy == "all" then 1 else -1
	end
	local function finish(phase: Phase)
		local ended = press
		if ended ~= nil then
			press = nil
			promoted:set(false)
			local stop = ended.stop
			ended.stop = nil
			if stop then
				stop()
			end
			if ended.promoted and options.onScrub then
				options.onScrub(phase)
			end
		end
	end
	local function moved(current: Press, position: Vector2)
		local start = current.start
		if press ~= current or not current.scrub or start == nil then
			return
		end
		local dx, dy = position.X - start.X, position.Y - start.Y
		if not current.promoted then
			if dx * dx + dy * dy < current.gate * current.gate then
				return
			end
			local scrub = options.onScrub
			if math.abs(dx) <= math.abs(dy) or scrub == nil or not scrub("begin") then
				current.scrub = false
				return
			end
			current.promoted, pending = true, nil
			promoted:set(true)
			if box:IsFocused() then
				box:ReleaseFocus(false)
			end
		end
		local scrub = options.onScrub
		if scrub then
			scrub("move", dx)
		end
	end
	local function ended(current: Press)
		if press ~= current then
			return
		end
		finish("end")
		if pending ~= nil then
			local policy = pending
			pending = nil
			select(policy)
		end
	end
	local movedInOwner = Compose.bindOwner(moved)
	local endedInOwner = Compose.bindOwner(ended)
	local function follow(input: InputObject, touch: boolean): Press
		local current: Press = {
			input = input,
			touch = touch,
			stop = nil,
			scrub = false,
			promoted = false,
			gate = POINTER_SLOP,
		}
		press = current
		local stop = pointerFollow.follow(ctx, input, {
			moved = function(position: Vector2)
				movedInOwner(current, position)
			end,
			ended = function()
				current.stop = nil
				endedInOwner(current)
			end,
		})
		if press == current then
			current.stop = stop
		end
		return current
	end
	if options.onScrub then
		ctx.action(box, "ScrubCancel", { E.KeyCode.ButtonB, E.KeyCode.Escape }, promoted, function()
			finish("cancel")
		end, { priority = pointerService.INPUT_OBSERVER_PRIORITY, sink = false })
	end
	local connections: { RBXScriptConnection } = {
		box.InputBegan:Connect(function(event: InputObject)
			local touch = event.UserInputType == E.UserInputType.Touch
			if not touch and event.UserInputType ~= E.UserInputType.MouseButton1 then
				return
			end
			local again = deciding
			undecide()
			if not touch then
				mouse = event
			end
			local current = press
			if not touch and current ~= nil and current.start ~= nil and not current.touch then
				finish("cancel")
				current = nil
			end
			if current ~= nil and (current.start ~= nil or touch or current.touch) then
				return
			end
			local scrub = options.onScrub ~= nil and options.onScrub("press", if touch then "touch" else "pointer")
			if current == nil then
				local policy = options.policy()
				local selects = policy == "all" or policy == "end"
				if again ~= nil and not touch and event.UserInputState == E.UserInputState.Begin then
					pending = again
				elseif not scrub and not (touch and selects) then
					return
				end
				current = follow(event, touch)
			end
			local active = assert(current)
			active.start, active.scrub = event.Position, scrub == true
			active.gate = if touch then TOUCH_SLOP else POINTER_SLOP
		end),
		box.Focused:Connect(function()
			local policy = options.policy()
			pending = nil
			undecide()
			if policy ~= "all" and policy ~= "end" then
				return
			end
			local held = mouse
			local mouseDown = held ~= nil and held.UserInputState == E.UserInputState.Begin
			if press ~= nil or mouseDown then
				pending = policy
				if press == nil and held ~= nil then
					follow(held, false)
				end
				return
			end
			local frames = ctx.runtime.host.frames
			if held ~= nil or frames == nil then
				select(policy)
				return
			end
			deciding = policy
			stopDeciding = frames.onFrame(function()
				local chosen = deciding
				undecide()
				local seen = mouse
				if chosen == nil then
					return
				end
				if seen ~= nil and seen.UserInputState == E.UserInputState.Begin and press == nil then
					pending = chosen
					follow(seen, false)
				else
					select(chosen)
				end
			end)
		end),
		box.FocusLost:Connect(function()
			pending = nil
			undecide()
		end),
	}
	return function()
		pending = nil
		undecide()
		finish("cancel")
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end
