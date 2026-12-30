--!strict
local pointerDragOf = require("./pointer_drag")
local activation = require("./activation")
local outsidePress = require("./outside_press")
local pointerFollow = require("./pointer_follow")
local pointerService = require("./pointer_service")
local scrollLock = require("./scroll_lock")
local settling = require("./settle")
local ComposeTypes = require("../vendor/compose/src/core")
local Types = require("./types")
local CollectionTypes = require("./collection_types")
local CollectionProps = require("./collection_props")
type RowEdge = CollectionTypes.RowEdge
type RowAction = CollectionTypes.RowAction
type Commit = { action: RowAction, edge: RowEdge, from: number }
local FULL_SWIPE = 0.6
local RESISTANCE = 0.55
local function ignore(_: Vector2) end
local function collectionRow(root: Instance): Instance?
	local host = root.Parent
	while host and host:GetAttribute("FacetCollectionRow") ~= true do
		host = host.Parent
	end
	return host
end
local function rowHit(root: Instance): Instance?
	local host = collectionRow(root)
	return if host then host:FindFirstChild("RowHit") else nil
end

local function create(
	ctx: Types.Context,
	spec: CollectionProps.RowActionsSpec,
	content: GuiObject,
	editable: boolean,
	open: ComposeTypes.Value<RowEdge?>,
	menuOpen: ComposeTypes.Value<boolean>,
	drag: ComposeTypes.Value<number?>,
	dimensions: ComposeTypes.ReadOnlyValue<Vector2>,
	committing: ComposeTypes.ReadOnlyValue<Commit?>,
	traysBuilt: ComposeTypes.ReadOnlyValue<boolean>,
	preferred: ComposeTypes.ReadOnlyValue<Enum.PreferredInput>?,
	rowSettle: settling.Settle,
	actions: (string, ComposeTypes.Use?) -> { RowAction },
	bandWidth: (string, ComposeTypes.Use?) -> number,
	fullSwipe: (RowEdge) -> boolean,
	setOpen: (RowEdge?) -> (),
	current: () -> number,
	execute: (RowAction, string?) -> ()
): (Types.Child, Types.Child, (Frame, Frame, () -> ()) -> ())
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local read, readSource = ctx.read, ctx.readSource
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local pointer = pointerDragOf(ctx)
	local frames = assert(runtime.host.frames)
	local root: Frame
	local contentFrame: Frame
	local reveal: () -> ()
	local activeInput: InputObject?
	local listening: { RBXScriptConnection }? = nil
	local following: (() -> ())? = nil
	local function unlisten(): ()
		local stop = following
		following = nil
		if stop then
			stop()
		end
		if listening then
			for _, connection in listening do
				connection:Disconnect()
			end
			listening = nil
		end
	end
	Compose.cleanup(unlisten)
	local listen: () -> ()
	local function began(input: InputObject): ()
		if input.UserInputType == E.UserInputType.Touch or input.UserInputType == E.UserInputType.MouseButton1 then
			activeInput = input
			listen()
		end
	end
	local start: Vector2? = nil
	local startOffset = 0
	local axis: ("horizontal" | "vertical")? = nil
	local function cancelDrag()
		start, axis, activeInput = nil, nil, nil
		unlisten()
		drag:set(nil)
	end
	local previousX, previousTime, velocity = 0, 0, 0
	local now = frames.now
	local function begin(position: Vector2): ()
		if committing:peek() or read(spec.enabled) == false or not ctx.available(root) then
			return
		end
		start, startOffset, axis = position, current(), nil
		rowSettle.halt()
		previousX, previousTime, velocity = position.X, now(), 0
	end
	local function move(position: Vector2): ()
		if start == nil or read(spec.enabled) == false then
			return
		end
		local currentTime = now()
		local elapsed = currentTime - previousTime
		if elapsed >= 0.005 then
			velocity = (position.X - previousX) / elapsed
			previousX, previousTime = position.X, currentTime
		end
		local delta = position - start
		if axis == nil and math.max(math.abs(delta.X), math.abs(delta.Y)) >= 8 then
			axis = if math.abs(delta.X) > math.abs(delta.Y) then "horizontal" else "vertical"
		end
		if axis == "horizontal" then
			local maxLeading = if #actions("leading") > 0 then dimensions:peek().X else 0
			local maxTrailing = if #actions("trailing") > 0 then dimensions:peek().X else 0
			local raw = startOffset + delta.X
			local edge: RowEdge = if raw > 0 then "leading" else "trailing"
			local band = bandWidth(edge)
			if not fullSwipe(edge) and math.abs(raw) > band then
				raw = math.sign(raw) * (band + (math.abs(raw) - band) * RESISTANCE)
			end
			drag:set(math.clamp(raw, -maxTrailing, maxLeading))
		end
	end
	local pressed: InputObject?
	local function tap(input: InputObject?): ()
		if readSource(open) ~= nil then
			setOpen(nil)
			return
		end
		local hit = rowHit(root)
		if hit and activation.trigger(hit, input or pressed) then
			return
		end
		for _, node in contentFrame:GetDescendants() do
			if activation.trigger(node) then
				return
			end
		end
	end
	local function finish()
		if read(spec.enabled) == false then
			start, axis = nil, nil
			drag:set(nil)
			return
		end
		local value = drag:peek()
		local fling = if now() - previousTime < 0.1 then velocity else 0
		if value ~= nil and value ~= 0 and axis == "horizontal" and dimensions:peek().X > 0 then
			local edge: RowEdge = if value > 0 then "leading" else "trailing"
			local available = actions(edge)
			local width = dimensions:peek().X
			local flung = if now() - previousTime < 0.1 then velocity * ctx.metric("motion.fling.projection") else 0
			local projected = if flung * value > 0 then value + flung else value
			if fullSwipe(edge) and #available > 0 and width > 0 and math.abs(projected) >= width * FULL_SWIPE then
				execute(available[1], edge)
			elseif
				#available > 0
				and value ~= 0
				and (
					math.abs(value) >= bandWidth(edge) * 0.5
					or (math.abs(velocity) > 600 and velocity * value > 0 and now() - previousTime < 0.1)
				)
			then
				setOpen(edge)
			else
				setOpen(nil)
			end
		end
		start, axis = nil, nil
		unlisten()
		drag:set(nil)
		if value ~= nil and committing:peek() == nil then
			rowSettle.launch(value, fling)
		end
	end
	local function release(): ()
		local tapped = start ~= nil and axis == nil and committing:peek() == nil
		finish()
		if tapped and read(spec.enabled) ~= false then
			tap()
		end
	end
	local function touchFirst(use: ComposeTypes.Use?): boolean
		return preferred ~= nil and readSource(preferred, use) == E.PreferredInput.Touch
	end
	local panned = false
	local stopPan: (() -> ())? = nil
	local function haltPan()
		if stopPan then
			stopPan()
			stopPan = nil
		end
	end
	local function settlePan(): ()
		if stopPan then
			return
		end
		stopPan = frames.onFrame(function()
			haltPan()
			panned = false
		end)
	end
	Compose.cleanup(haltPan)
	local releaseScrollers: (() -> ())? = nil
	local function freeScrollers(): ()
		if releaseScrollers then
			releaseScrollers()
			releaseScrollers = nil
		end
	end
	local function holdScrollers(): ()
		if releaseScrollers == nil then
			releaseScrollers = scrollLock.holdOwnedAncestors(root)
		end
	end
	Compose.cleanup(freeScrollers)
	local function pan(
		positions: { Vector2 },
		translation: Vector2,
		panVelocity: Vector2,
		state: Enum.UserInputState
	): ()
		if state == E.UserInputState.Begin then
			local position: Vector2? = positions[1]
			if position == nil then
				return
			end
			panned = true
			begin(position - translation)
		end
		if state == E.UserInputState.Begin or state == E.UserInputState.Change or state == E.UserInputState.End then
			if start then
				move(start + translation)
				velocity, previousTime = panVelocity.X, now()
			end
			if state == E.UserInputState.End then
				freeScrollers()
				finish()
				settlePan()
			elseif axis == "horizontal" then
				holdScrollers()
			end
		else
			freeScrollers()
			cancelDrag()
			settlePan()
		end
	end
	local function swipeable(use: ComposeTypes.Use): boolean
		return not editable
			and use(committing) == nil
			and read(spec.editing, use) ~= true
			and read(spec.swipeEnabled, use) ~= false
			and read(spec.enabled, use) ~= false
			and (#actions("leading", use) + #actions("trailing", use)) > 0
	end
	local function swipeCapable(use: ComposeTypes.Use): boolean
		return not editable
			and read(spec.swipeEnabled, use) ~= false
			and (#actions("leading", use) + #actions("trailing", use)) > 0
	end
	local function swipeDetector(use: ComposeTypes.Use): boolean
		return swipeable(use)
			and pointer(use)
			and not touchFirst(use)
			and not (preferred ~= nil and readSource(preferred, use) == E.PreferredInput.Gamepad)
	end
	local detectorDrag = false
	Compose.watch(function(use: ComposeTypes.Use)
		if not swipeDetector(use) and detectorDrag then
			detectorDrag = false
			cancelDrag()
		end
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		if read(spec.enabled, use) == false then
			start, axis = nil, nil
			drag:set(nil)
			menuOpen:set(false)
			setOpen(nil)
		end
	end)
	local function longPress(_: { Vector2 }, state: Enum.UserInputState): ()
		if state == E.UserInputState.Begin and not editable then
			reveal()
		end
	end
	local grip = Compose.show(swipeCapable, function()
		local grip = Host.TextButton "SwipeGrip" {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			ZIndex = if content:IsA("GuiButton") then 4 else 0,
			Visible = swipeable,
			InputBegan = function(input: InputObject)
				began(input)
				pressed = input
				local hit = rowHit(root)
				if hit then
					activation.press(hit, input)
				end
			end,
			Activated = function(input: InputObject?)
				if touchFirst() and not panned and start == nil then
					tap(input)
				end
			end,
			Host.UIDragDetector {
				Enabled = swipeDetector,
				DragStyle = E.UIDragDetectorDragStyle.TranslateLine,
				DragAxis = V2.new(1, 0),
				ResponseStyle = E.UIDragDetectorResponseStyle.CustomOffset,
				DragStart = function(position: Vector2)
					detectorDrag = true
					activation.drag(root, "start", position)
					begin(position)
				end,
				DragContinue = function(position: Vector2)
					if detectorDrag then
						if activation.drag(root, "move", position) then
							return
						end
						move(position)
					end
				end,
				DragEnd = function()
					if detectorDrag then
						detectorDrag = false
						activation.drag(root, "end", nil)
						release()
					end
				end,
			},
		}
		runtime.connect(grip, "TouchPan", pan)
		runtime.connect(grip, "TouchLongPress", longPress)
		return grip
	end)
	local dismissal = Compose.show(traysBuilt, function()
		local function dismiss()
			if readSource(open) ~= nil and committing:peek() == nil then
				setOpen(nil)
			end
		end
		return Host.TextButton "DismissTray" {
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			Active = true,
			AutoButtonColor = false,
			Selectable = false,
			ZIndex = 5,
			Visible = function(use: ComposeTypes.Use)
				return readSource(open, use) ~= nil and use(committing) == nil
			end,
			InputBegan = function(input: InputObject)
				if
					input.UserInputType ~= E.UserInputType.MouseButton1
					and input.UserInputType ~= E.UserInputType.Touch
				then
					return
				end
				local hit = rowHit(root)
				if hit then
					activation.press(hit, input)
				end
				dismiss()
			end,
			Activated = dismiss,
		}
	end)
	local function attach(frame: Frame, body: Frame, show: () -> ()): ()
		root, contentFrame, reveal = frame, body, show
		runtime.connect(root, "InputBegan", began)
		pointerService.pointerOf(ctx)
		local followEnded = Compose.bindOwner(function(input: InputObject, cancelled: boolean)
			if activeInput ~= input then
				return
			end
			if cancelled then
				cancelDrag()
			elseif start == nil then
				unlisten()
			end
		end)
		local followed: InputObject? = nil
		listen = function()
			local input = activeInput
			if input == nil then
				return
			end
			local current = listening
			if current == nil then
				local created: { RBXScriptConnection } = {}
				current = created
				listening = created
				local service = ctx.config.userInputService
				if service then
					table.insert(created, service.WindowFocusReleased:Connect(cancelDrag))
				end
			elseif followed == input and following ~= nil then
				return
			end
			local previous = following
			following, followed = nil, input
			if previous then
				previous()
			end
			local stop = pointerFollow.follow(ctx, input, {
				moved = ignore,
				ended = function(cancelled: boolean, _: Vector2)
					if followed == input then
						following = nil
					end
					followEnded(input, cancelled)
				end,
			})
			if
				listening == current
				and followed == input
				and input.UserInputState ~= E.UserInputState.End
				and input.UserInputState ~= E.UserInputState.Cancel
			then
				following = stop
			else
				stop()
			end
		end
		local function outside(input: InputObject): boolean
			local layer = root:FindFirstAncestorWhichIsA("LayerCollector")
			if layer == nil or not layer:IsA("ScreenGui") then
				return false
			end
			local point = V2.new(input.Position.X, input.Position.Y)
			local guiService = ctx.config.guiService
			if layer.IgnoreGuiInset and guiService then
				point += guiService:GetGuiInset()
			end
			local at, size = root.AbsolutePosition, root.AbsoluteSize
			return point.X < at.X or point.Y < at.Y or point.X > at.X + size.X or point.Y > at.Y + size.Y
		end
		local stopOutside: (() -> ())? = nil
		local function release(): ()
			local stop = stopOutside
			stopOutside = nil
			if stop then
				stop()
			end
		end
		Compose.watch(function(use: ComposeTypes.Use)
			if readSource(open, use) == nil then
				release()
			elseif stopOutside == nil then
				stopOutside = outsidePress.observe(
					ctx,
					function(input: InputObject, _: boolean, phase: outsidePress.Phase)
						local kind = input.UserInputType
						if
							phase == "Begin"
							and (kind == E.UserInputType.MouseButton1 or kind == E.UserInputType.Touch)
							and committing:peek() == nil
							and readSource(open) ~= nil
							and outside(input)
						then
							setOpen(nil)
						end
					end
				)
			end
		end)
		Compose.cleanup(release)
		runtime.connect(root, "TouchLongPress", longPress)
	end
	return grip, dismissal, attach
end

return { create = create, collectionRow = collectionRow, fullSwipe = FULL_SWIPE }
