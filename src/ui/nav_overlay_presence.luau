--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local motion = require("./motion")
local fontReadiness = require("./font_readiness")
local arrival = require("./overlay_arrival")
local textMeasure = require("./text_measure")
local geometrySignature = require("./geometry_signature")
type Departure = { exit: ({ ComposeTypes.Node }) -> ComposeTypes.Exiting }

export type Presence = {
	appearance: (Nav.PresencePhase?, Nav.MotionTiming, ComposeTypes.ReadOnlyValue<boolean>?) -> Nav.Presence,
	atRest: (
		Nav.Appearance,
		ComposeTypes.Value<boolean>,
		{ GuiObject },
		((ComposeTypes.Use) -> string)?
	) -> ({ ComposeTypes.ReadOnlyValue<Vector2> }, ComposeTypes.ReadOnlyValue<boolean>),
	departure: (Nav.MotionTiming, GuiObject, () -> boolean) -> Departure,
}

return function(ctx: Types.Context): Presence
	local Compose, runtime = ctx.Compose, ctx.runtime
	local function appearance(
		phase: Nav.PresencePhase?,
		timing: Nav.MotionTiming,
		ready: ComposeTypes.ReadOnlyValue<boolean>?
	): Nav.Presence
		local level = motion.level(ctx)
		local arrivalReady = arrival.ready(phase)
		local function placed(use: ComposeTypes.Use?): boolean
			return (ready == nil or ctx.readSource(ready, use))
				and (arrivalReady == nil or ctx.readSource(arrivalReady, use))
		end
		local exiting: ComposeTypes.ReadOnlyValue<boolean> = if phase then phase.exiting else Compose.cell(false)
		local shown = if placed() then Compose.cell(false) else nil
		local fadeIn, fadeOut = ctx.metric("motion.presentFadeIn"), ctx.metric("motion.presentFadeOut")
		local present, fade = ctx.motionEase("present"), ctx.motionEase("fade")
		local progress = runtime.tween(function(use: ComposeTypes.Use): number
			return if use(exiting) or (shown and not use(shown)) or not placed(use) then 0 else 1
		end, {
			seconds = function(_: ComposeTypes.Use): number
				if level() == "limited" then
					return ctx.metric("motion.reducedFade")
				end
				return if exiting:peek() then timing.exit else timing.enter
			end,
			ease = function(t: number): number
				return if level() == "limited" then fade(t) else present(t)
			end,
		})
		if shown then
			shown:set(true)
		end
		local function raw(use: ComposeTypes.Use?): number
			if not placed(use) then
				return 0
			end
			return if level(use) == "none" then 1 else ctx.readSource(progress, use)
		end
		local function travel(use: ComposeTypes.Use?): number
			if not placed(use) then
				return 0
			end
			return if level(use) == "normal" then ctx.readSource(progress, use) else 1
		end
		local last = 0
		type Anchor = { p: number, o: number }
		local anchor = Compose.cell<<Anchor>>({ p = 0, o = 0 })
		local function opacity(use: ComposeTypes.Use?): number
			local p = raw(use)
			if level(use) ~= "normal" then
				last = p
				return p
			end
			local from: Anchor = if use then use(anchor) else anchor:peek()
			local value
			if ctx.read(exiting, use) then
				local cleared = 1 - present(fadeOut)
				value = if from.p > cleared
					then from.o * math.clamp((p - cleared) / (from.p - cleared), 0, 1)
					elseif from.p > 0 then from.o * math.clamp(p / from.p, 0, 1)
					else 0
			else
				local opaque = math.max(present(fadeIn), from.p + 1e-3)
				value = from.o + (1 - from.o) * math.clamp((p - from.p) / (opaque - from.p), 0, 1)
			end
			last = value
			return value
		end
		Compose.watch(function(use: ComposeTypes.Use)
			use(exiting)
			anchor:set({ p = raw(), o = last })
		end)
		return { opacity = opacity, travel = travel }
	end
	local function atRest(
		amount: Nav.Appearance,
		ready: ComposeTypes.Value<boolean>,
		nodes: { GuiObject },
		restart: ((ComposeTypes.Use) -> string)?
	): ({ ComposeTypes.ReadOnlyValue<Vector2> }, ComposeTypes.ReadOnlyValue<boolean>)
		local live: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
		for index, node in nodes do
			live[index] = ctx.observe.AbsoluteSize(node)
		end
		local fontsReady = fontReadiness(ctx, nodes)
		local sampled: { Vector2 } = {}
		local signature = geometrySignature()
		local guis: { [Instance]: GuiObject } = {}
		local lettered: { [Instance]: TextLabel | TextButton | TextBox } = {}
		local others: { [Instance]: boolean } = {}
		local snapshot, complete = 0, false
		local allowed: boolean? = nil
		local rested = ctx.runtime.settled {
			sample = function(): number
				return snapshot
			end,
			ready = function(): boolean
				local filled = false
				local measured = true
				local origin = nodes[1].AbsolutePosition
				local descendants = nodes[1]:GetDescendants()
				for index, node in nodes do
					table.insert(descendants, node)
					local size = node.AbsoluteSize
					sampled[index] = size
					filled = filled or (size.X > 0 and size.Y > 0)
				end
				for _, node in descendants do
					local gui = guis[node]
					if gui == nil and not others[node] then
						if node:IsA("GuiObject") then
							gui = node
							guis[node] = node
							if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
								lettered[node] = node
							end
						else
							others[node] = true
						end
					end
					if gui then
						signature.push(gui.AbsolutePosition - origin)
						signature.push(gui.AbsoluteSize)
						signature.push(gui.Visible)
						local text = lettered[node]
						if text then
							measured = measured and not textMeasure.pending(text)
							signature.push(text.TextBounds)
						end
					end
				end
				snapshot, complete, allowed = signature.finish(), filled, nodes[1].Visible and fontsReady() and measured
				return allowed ~= false
			end,
			equals = function(a: number, b: number): boolean
				return complete and a == b
			end,
			restart = restart,
			timeout = ctx.metric("motion.restLimit"),
		}
		local held: { ComposeTypes.ReadOnlyValue<Vector2> } = {}
		local naturalSizes: { ComposeTypes.Value<Vector2> } = {}
		for index, size in live do
			local natural = Compose.cell(size:peek())
			naturalSizes[index] = natural
			held[index] = natural
		end
		local wasRested = false
		Compose.watch(function(use: ComposeTypes.Use)
			local resting = use(rested)
			for index, size in live do
				local value = use(size)
				if not resting or amount() >= 1 then
					naturalSizes[index]:set(if resting then nodes[index].AbsoluteSize else value)
				end
			end
			if resting and not wasRested then
				for index, natural in naturalSizes do
					natural:set(sampled[index])
				end
				ready:set(true)
			end
			wasRested = resting
		end)
		return held, rested
	end
	local function attached(anchor: GuiObject): boolean
		local at: Instance? = anchor
		while at do
			if at:IsA("GuiObject") and not at.Visible then
				return false
			end
			if at:IsA("LayerCollector") then
				return at.Enabled
			end
			at = at.Parent
		end
		return false
	end
	local function departure(timing: Nav.MotionTiming, anchor: GuiObject, shown: () -> boolean): Departure
		local level = motion.level(ctx)
		local scheduler = runtime.scheduler()
		return {
			exit = function(_nodes: { ComposeTypes.Node })
				local current = level()
				if not shown() or not attached(anchor) or current == "none" then
					scheduler.cancel("exit")
					return { completed = Compose.cell(true) }
				end
				local completed = Compose.cell(false)
				scheduler.replace(
					"exit",
					if current == "limited" then ctx.metric("motion.reducedFade") else timing.exit,
					function()
						completed:set(true)
					end
				)
				return { completed = completed }
			end,
		}
	end
	return { appearance = appearance, atRest = atRest, departure = departure }
end
