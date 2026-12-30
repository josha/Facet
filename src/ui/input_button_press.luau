--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local InputProps = require("./input_props")
local inputKit = require("./input_kit")
local reducedMotion = require("./motion").reduced

export type Hold = { held: boolean, repeated: boolean }
export type Pop = { scale: ComposeTypes.ReadOnlyValue<number>, play: () -> () }

local function pop(ctx: Shared.Context): Pop
	local Compose = ctx.Compose
	local seconds = ctx.metric("motion.durations.buttonPop")
	local timeline = ctx.runtime.timeline({ duration = seconds, autoplay = false })
	local reduced = reducedMotion(ctx)
	local start = Compose.cell(1)
	timeline:seek(seconds)
	local present = ctx.motionEase("present")
	local overshoot = ctx.metric("motion.materialize.popOvershoot")
	local decay = ctx.metric("motion.materialize.popDecay")
	local scale = Compose.formula(function(use: ComposeTypes.Use): number
		if reduced(use) then
			return 1
		end
		local phase = use(timeline.progress)
		return 1
			+ (use(start) - 1) * (1 - present(phase))
			+ overshoot * math.sin(math.pi * phase) * math.exp(-decay * phase)
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		if reduced(use) then
			timeline:pause()
			timeline:seek(seconds)
		end
	end)
	return {
		scale = scale,
		play = function()
			if not reduced() then
				start:set(scale:peek())
				timeline:restart()
			end
		end,
	}
end

local function press(
	ctx: Shared.Context,
	kit: inputKit.Kit,
	node: TextButton,
	spec: InputProps.ButtonProps,
	hold: Hold,
	repeatable: boolean,
	repeatDelay: number,
	repeatInterval: number,
	isEnabled: (ComposeTypes.Use?) -> boolean,
	activateShortcut: () -> ()
): ((InputObject) -> (), (InputObject) -> (), () -> ())
	local runtime, Compose, E = ctx.runtime, ctx.Compose, ctx.types.Enum
	local stopFrame: (() -> ())?
	local function release()
		hold.held = false
		if stopFrame then
			stopFrame()
			stopFrame = nil
		end
	end
	local function cancel()
		local wasHeld = hold.held
		release()
		if wasHeld and spec.onPointerCancel then
			spec.onPointerCancel()
		end
	end
	local function startRepeat()
		if stopFrame or not repeatable then
			return
		end
		stopFrame = kit.repeatHeld(assert(runtime.host.frames), repeatDelay, repeatInterval, function(): boolean
			if not hold.held or not isEnabled() or not ctx.available(node) then
				release()
				return false
			end
			return true
		end, function()
			hold.repeated = true
			activateShortcut()
		end)
	end
	Compose.cleanup(cancel)
	runtime.connect(node, "Destroying", cancel)
	local function began(input: InputObject)
		local kind = input.UserInputType.Name
		if
			isEnabled()
			and (
				kind == "MouseButton1"
				or kind == "Touch"
				or input.KeyCode == E.KeyCode.ButtonA
				or input.KeyCode == E.KeyCode.Return
				or input.KeyCode == E.KeyCode.Space
			)
		then
			hold.held, hold.repeated = true, false
			startRepeat()
			local pointerDown = spec.onPointerDown
			if pointerDown then
				pointerDown(input)
			end
		end
	end
	local function ended(input: InputObject)
		if hold.held then
			release()
			local pointerUp = spec.onPointerUp
			if pointerUp then
				pointerUp(input)
			end
		end
	end
	runtime.connect(node, "InputBegan", began)
	runtime.connect(node, "InputEnded", ended)
	runtime.connect(node, "MouseLeave", cancel)
	return began, ended, cancel
end

return { pop = pop, press = press }
