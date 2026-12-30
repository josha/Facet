--!strict
local ControlTypes = require("./control_types")
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local release = require("./sheet_release")
local settle = require("./settle")
local motion = require("./motion")
local reducedMotion = motion.reduced
local NavigationProps = require("./navigation_props")
local sheetDetents = require("./nav_sheet_detents")
local sheetSpace = require("./nav_sheet_space")
local sheetGrabber = require("./nav_sheet_grabber")
local glass = require("./glass")

type Detent = sheetDetents.Detent
type Prepared = sheetDetents.Prepared
type Session = {
	source: "grip" | "panel",
	origin: number,
	start: number,
	detent: string,
	acquired: boolean,
	slop: number,
	moved: boolean,
	samples: { { height: number, at: number } },
}

export type Gesture = {
	edge: string,
	level: (ComposeTypes.Use?) -> motion.Level,
	unit: ComposeTypes.Value<number>,
	keyboard: (ComposeTypes.Use) -> number,
	extent: ComposeTypes.Value<Vector2>,
	across: (ComposeTypes.Use?) -> number,
	placed: ComposeTypes.Value<string>,
	showGrabber: (ComposeTypes.Use?) -> boolean,
	reserve: (string, ComposeTypes.Use?) -> number,
	pad: (string, ComposeTypes.Use?) -> number,
	outset: (string, ComposeTypes.Use?) -> number,
	reached: ComposeTypes.Value<glass.Reach?>?,
	hugHeight: ComposeTypes.Value<number?>,
	ready: ComposeTypes.Value<boolean>,
	painted: (ComposeTypes.Use?) -> number,
	canDismiss: (ComposeTypes.Use?) -> boolean,
	close: (string) -> boolean,
	interactive: (string) -> (),
	lowest: (ComposeTypes.Use?) -> number,
	standing: (ComposeTypes.Use?) -> number,
	pulled: (ComposeTypes.Use?) -> number,
	toward: () -> number,
	detector: (string, "grip" | "panel") -> Instance,
	tallest: ComposeTypes.Value<boolean>,
	grabber: TextButton,
	handle: TextButton,
}

return function(
	ctx: Types.Context,
	UI: ControlTypes.Controls,
	surfaces: Nav.Surfaces,
	word: (string) -> string
): (
	NavigationProps.SheetSpec,
	ComposeTypes.Value<string>,
	Prepared,
	Nav.SheetRequest?,
	Nav.PresencePhase?,
	GuiObject?,
	(() -> ())?
) -> Gesture
	local Compose, Host, runtime, read = ctx.Compose, ctx.Host, ctx.runtime, ctx.read
	local readSource = ctx.readSource
	local E, V2 = ctx.types.Enum, ctx.types.Vector2
	local frames = runtime.host.frames
	local function now(): number
		return if frames then frames.now() else os.clock()
	end
	return function(
		spec: NavigationProps.SheetSpec,
		detent: ComposeTypes.Value<string>,
		prepared: Prepared,
		request: Nav.SheetRequest?,
		phase: Nav.PresencePhase?,
		anchor: GuiObject?,
		dismiss: (() -> ())?
	): Gesture
		local detents = prepared.detents
		local input = surfaces.service("UserInputService")
		local preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>? = if input
				and input.GetPropertyChangedSignal
			then ctx.observe.PreferredInput(input)
			else nil
		local reduce = reducedMotion(ctx)
		local level = motion.level(ctx)
		local space = sheetSpace(ctx, surfaces, spec, detent, prepared, anchor, input)
		local unit, extent, placed, across = space.unit, space.extent, space.placed, space.across
		local from, showGrabber = space.from, space.showGrabber
		local available, minimum, lowest = space.available, space.minimum, space.lowest
		local heightOf, ordered, selected = space.heightOf, space.ordered, space.selected
		local dragHeight: ComposeTypes.Value<number?> = Compose.cell(nil :: number?)
		local ready = Compose.cell(frames == nil)
		local settleTo = settle(ctx, function(): number
			return heightOf(selected())
		end, ctx.motionSpring("sheet"))
		local halt, launch = settleTo.halt, settleTo.launch
		local function painted(use: ComposeTypes.Use?): number
			local drag = readSource(dragHeight, use)
			if drag then
				return drag
			end
			if reduce(use) then
				return heightOf(selected(use), use)
			end
			local settling = readSource(settleTo.value, use)
			if settling then
				return math.min(available(use), math.max(minimum(use), settling))
			end
			return heightOf(selected(use), use)
		end
		local lastDetent = selected()
		local lastGoal = heightOf(lastDetent)
		local shownHeight = lastGoal
		Compose.watch(function(use: ComposeTypes.Use)
			local drag = use(dragHeight)
			local current = selected(use)
			local goal = heightOf(current, use)
			local grew = current.hug and current == lastDetent and goal > lastGoal
			lastDetent, lastGoal = current, goal
			if drag then
				shownHeight = drag
				return
			end
			if grew then
				halt()
			elseif use(ready) and settleTo.value:peek() == nil and math.abs(goal - shownHeight) > 0.5 then
				launch(shownHeight, 0)
			end
			shownHeight = goal
		end)
		local canDismiss = function(use: ComposeTypes.Use?): boolean
			return read(spec.interactiveDismissDisabled, use) ~= true
		end
		local function close(reason: string): boolean
			if read(spec.isPresented) ~= true then
				return true
			end
			if request then
				return request(reason)
			elseif spec.onPresentedChange then
				spec.onPresentedChange(false)
			elseif dismiss then
				dismiss()
			end
			return not (read(spec.isPresented) == true)
		end
		local function interactive(reason: string)
			if canDismiss() then
				close(reason)
			end
		end
		local function select(id: string)
			dragHeight:set(nil)
			detent:set(id)
		end
		local function stepTo(direction: number, use: ComposeTypes.Use?): Detent?
			local sorted = ordered()
			return sorted[(table.find(sorted, selected(use)) or 1) + direction]
		end
		local dragged = -math.huge
		local session: Session? = nil
		local function endSession()
			session = nil
			dragHeight:set(nil)
		end
		local function stops(): { release.Stop }
			local out: { release.Stop } = {}
			for _, d in ordered() do
				table.insert(out, { id = d.id, height = heightOf(d), index = d.index })
			end
			return out
		end
		local function grab(source: "grip" | "panel", y: number): boolean
			if session then
				return false
			end
			local kind = if preferred then preferred:peek() else nil
			session = {
				source = source,
				origin = y,
				start = painted(),
				detent = selected().id,
				acquired = source == "grip",
				slop = if source == "grip" then 0 elseif kind == E.PreferredInput.Touch then 14 else 6,
				moved = false,
				samples = {},
			}
			local current = assert(session)
			if current.acquired then
				halt()
				dragHeight:set(current.start)
				table.insert(current.samples, { height = current.start, at = now() })
			end
			return true
		end
		local function move(source: "grip" | "panel", y: number)
			local current = session
			if current == nil or current.source ~= source then
				return
			end
			if source == "grip" and math.abs(y - current.origin) > 4 then
				dragged = now()
				current.moved = true
			end
			if not current.acquired then
				if math.abs(y - current.origin) < current.slop then
					return
				end
				current.acquired = true
				current.origin += if y > current.origin then current.slop else -current.slop
				halt()
				dragHeight:set(current.start)
				table.insert(current.samples, { height = current.start, at = now() })
			end
			local sorted = stops()
			local height = release.resist(
				current.start + current.origin - y,
				sorted[1].height,
				sorted[#sorted].height,
				available(),
				canDismiss(),
				ctx.metric("targetSizes.minimum")
			)
			dragHeight:set(height)
			table.insert(current.samples, { height = height, at = now() })
			if #current.samples > 8 then
				table.remove(current.samples, 1)
			end
		end
		local function velocity(samples: { { height: number, at: number } }): number
			local count = #samples
			if count < 2 then
				return 0
			end
			local last = samples[count]
			local first = last
			for index = count - 1, 1, -1 do
				if last.at - samples[index].at > 0.1 then
					break
				end
				first = samples[index]
			end
			local span = last.at - first.at
			if span < 1 / 240 or now() - last.at > 0.1 then
				return 0
			end
			return (last.height - first.height) / span
		end
		local function tapped()
			local grow = if canDismiss() then nil else stepTo(1)
			if grow then
				select(grow.id)
			else
				interactive("close")
			end
		end
		local function finish(source: "grip" | "panel")
			local current = session
			if current == nil or current.source ~= source then
				return
			end
			if source == "grip" and not current.moved then
				endSession()
				dragged = now()
				tapped()
				return
			end
			if not current.acquired then
				endSession()
				return
			end
			local height = dragHeight:peek() or current.start
			local speed = velocity(current.samples)
			local choice = release.choose(stops(), height, speed, selected().id, canDismiss())
			if choice == "dismiss" then
				session = nil
				if not close("drag") then
					select(selected().id)
				end
				return
			end
			launch(
				height,
				speed,
				if math.abs(speed) > ctx.metric("motion.fling.bounceSpeed") then ctx.motionSpring("flick") else nil
			)
			endSession()
			select(choice)
		end
		if phase then
			Compose.watch(function(use: ComposeTypes.Use)
				if not use(phase.exiting) and session == nil then
					dragHeight:set(nil)
				end
			end)
		end
		local function standing(use: ComposeTypes.Use?): number
			return math.max(painted(use), lowest(use))
		end
		local gui = ctx.config.guiService
		space.followSafeArea(standing)
		local watchedDetent = detent:peek()
		local pulled, toward, beginPull, pullTo, releasePull =
			sheetGrabber.pull(ctx, spec, space, canDismiss, now, velocity, close)
		Compose.cleanup(function()
			session = nil
		end)
		local function detector(name: string, source: "grip" | "panel"): Instance
			local function sideways(): boolean
				return source == "grip" and from() ~= "bottom"
			end
			return Host.UIDragDetector {
				Name = name,
				CursorIcon = function(use: ComposeTypes.Use): string
					if source == "panel" then
						return ""
					end
					return if from(use) == "bottom"
						then "rbxasset://SystemCursors/SizeNS"
						else "rbxasset://SystemCursors/SizeEW"
				end,
				ActivatedCursorIcon = function(): string
					return if source == "grip" then "rbxasset://SystemCursors/ClosedHand" else ""
				end,
				DragStyle = E.UIDragDetectorDragStyle.TranslateLine,
				DragAxis = function(use: ComposeTypes.Use)
					return if source == "grip" and from(use) ~= "bottom" then V2.new(1, 0) else V2.new(0, 1)
				end,
				ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
				Enabled = if source == "grip"
						and gui
						and gui.GetPropertyChangedSignal
						and preferred
					then nil
					else function(use: ComposeTypes.Use): boolean
						return use(placed) ~= "center"
							and (source ~= "grip" or showGrabber(use))
							and (source ~= "panel" or preferred == nil or use(preferred) ~= E.PreferredInput.Gamepad)
					end,
				DragStart = function(position: Vector2)
					if sideways() then
						beginPull(position.X)
					else
						grab(source, position.Y)
					end
				end,
				DragContinue = function(position: Vector2)
					if sideways() then
						if pullTo(position.X) then
							dragged = now()
						end
					else
						move(source, position.Y)
					end
				end,
				DragEnd = function()
					if sideways() then
						if releasePull() then
							dragged = now()
							tapped()
						end
					else
						finish(source)
					end
				end,
			}
		end
		local tallest = Compose.formula(function(use: ComposeTypes.Use): boolean
			local mine = heightOf(selected(use), use)
			for _, other in detents do
				if heightOf(other, use) > mine then
					return false
				end
			end
			return true
		end)
		local grabber = sheetGrabber.grabber(
			ctx,
			UI,
			surfaces,
			space,
			detector("UIDragDetector", "grip"),
			function(input: InputObject?)
				if now() - dragged < 0.3 then
					return
				end
				if
					input ~= nil
					and (
						input.UserInputType == E.UserInputType.Touch
						or input.UserInputType == E.UserInputType.MouseButton1
					)
				then
					tapped()
					return
				end
				local grow = stepTo(1)
				if grow then
					select(grow.id)
				else
					interactive("close")
				end
			end,
			gui,
			preferred,
			#detents > 1,
			canDismiss,
			stepTo,
			select
		)
		Compose.watch(function(use: ComposeTypes.Use)
			local id = use(detent)
			if id ~= watchedDetent then
				watchedDetent = id
				if session then
					endSession()
				end
			end
			grabber:SetAttribute(
				"AccessibleLabel",
				if stepTo(1, use) then "Resize: " .. word(selected(use).id) else "Close sheet"
			)
		end)
		return {
			edge = space.edge,
			level = level,
			unit = unit,
			keyboard = space.keyboard,
			extent = extent,
			across = across,
			placed = placed,
			showGrabber = showGrabber,
			reserve = space.reserve,
			pad = space.pad,
			outset = space.outset,
			reached = space.reached,
			hugHeight = space.hugHeight,
			ready = ready,
			painted = painted,
			canDismiss = canDismiss,
			close = close,
			interactive = interactive,
			lowest = lowest,
			standing = standing,
			pulled = pulled,
			toward = toward,
			detector = detector,
			tallest = tallest,
			grabber = grabber,
			handle = grabber,
		}
	end
end
