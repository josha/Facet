--!strict
local ComposeTypes = require("../vendor/compose/core")
local Types = require("./types")

export type Button = "Primary" | "Secondary"
export type Contact = {
	kind: "Mouse" | "Touch",
	button: Button?,
	origin: Vector2,
	position: Vector2,
	state: "Begin" | "Change" | "End" | "Cancel",
}
export type Pointer = {
	live: ComposeTypes.ReadOnlyValue<boolean>,
	mouse: ComposeTypes.ReadOnlyValue<Vector2?>,
	touch: ComposeTypes.ReadOnlyValue<Vector2?>,
	pressed: (listener: (Contact) -> ()) -> () -> (),
	moved: (listener: (Contact) -> ()) -> () -> (),
	released: (listener: (Contact) -> ()) -> () -> (),
	wheel: (listener: (notches: number, at: Vector2) -> ()) -> () -> (),
	held: (Button) -> Contact?,
}

local multiTouch = require("./multi_touch")

local INPUT_OBSERVER_PRIORITY = 1000000
local TOUCH_LONG_PRESS = 0.5
local FALLBACK_STEP = 1 / 60
local BUTTONS: { Button } = { "Primary", "Secondary" }

local resources: { [Types.Context]: ComposeTypes.AcquireSharedResource<Pointer> } = setmetatable({}, { __mode = "k" })

local function subscribe<T...>(list: { (T...) -> () }, listener: (T...) -> ()): () -> ()
	table.insert(list, listener)
	return function()
		local index = table.find(list, listener)
		if index then
			table.remove(list, index)
		end
	end
end

local function emit<T...>(list: { (T...) -> () }, ...: T...)
	for _, listener in table.clone(list) do
		if table.find(list, listener) then
			listener(...)
		end
	end
end

local function inPlugin(parent: Instance): boolean
	return parent:IsA("PluginGui") or parent:FindFirstAncestorWhichIsA("PluginGui") ~= nil
end

local function create(ctx: Types.Context): (Pointer, (() -> ())?)
	local Compose, Host, E = ctx.Compose, ctx.Host, ctx.types.Enum
	local gui = ctx.config.guiService
	local frames = ctx.runtime.host.frames
	local mouse = Compose.cell<<Vector2?>>(nil)
	local touch = Compose.cell<<Vector2?>>(nil)
	local pressedListeners: { (Contact) -> () } = {}
	local movedListeners: { (Contact) -> () } = {}
	local releasedListeners: { (Contact) -> () } = {}
	local wheelListeners: { (number, Vector2) -> () } = {}
	local contacts: { [Button]: Contact } = {}
	local touchContact: Contact? = nil
	local touchPending = false
	local touchLifted = false
	local stopLifts: (() -> ())? = nil
	local stopSettle: (() -> ())? = nil
	local step = FALLBACK_STEP
	local stopFrames: (() -> ())? = nil
	local positionAction: InputAction? = nil

	local parent = Compose.formula(function(use: ComposeTypes.Use): Instance?
		local placed = ctx.contextParent(use)
		return if placed and not inPlugin(placed) then placed else nil
	end)

	local function toGui(value: Vector2): Vector2
		return if gui then value - gui:GetGuiInset() else value
	end
	local function fromDevice(value: Vector2): Vector2
		return if gui then value + gui:GetInsetArea(E.ScreenInsets.None).Min else value
	end
	local function current(): Vector2?
		local known = mouse:peek()
		if known then
			return known
		end
		local action = positionAction
		local state: unknown = if action then action:GetState() else nil
		return if typeof(state) == "Vector2" then toGui(state) else nil
	end

	local function finish(button: Button, state: "End" | "Cancel")
		local contact = contacts[button]
		if contact == nil then
			return
		end
		contacts[button] = nil
		contact.state = state
		contact.position = current() or contact.position
		emit(releasedListeners, contact)
	end
	local function press(button: Button)
		if contacts[button] then
			finish(button, "Cancel")
		end
		local at = current()
		if at == nil or parent:peek() == nil then
			return
		end
		local contact: Contact = { kind = "Mouse", button = button, origin = at, position = at, state = "Begin" }
		contacts[button] = contact
		emit(pressedListeners, contact)
	end
	local function bool(name: string, button: Button, code: Enum.KeyCode): InputAction
		return Host.InputAction {
			Name = name,
			Type = E.InputActionType.Bool,
			Pressed = function()
				press(button)
			end,
			Released = function()
				finish(button, "End")
			end,
			Host.InputBinding { KeyCode = code },
		}
	end

	local function unwatchLifts()
		local stop = stopLifts
		stopLifts = nil
		if stop then
			stop()
		end
		local settle = stopSettle
		stopSettle = nil
		if settle then
			settle()
		end
	end
	local function endTouch(state: "End" | "Cancel")
		unwatchLifts()
		touchPending = false
		local contact = touchContact
		if contact == nil then
			return
		end
		touchContact = nil
		contact.state = state
		emit(releasedListeners, contact)
	end
	local function startTouch(at: Vector2)
		touchPending = false
		local contact: Contact = { kind = "Touch", button = nil, origin = at, position = at, state = "Begin" }
		touchContact = contact
		emit(pressedListeners, contact)
	end
	local function touchPressed()
		endTouch("Cancel")
		if parent:peek() == nil then
			return
		end
		touchLifted = false
		stopLifts = multiTouch.contacts(ctx, function(_: InputObject, _: boolean, phase: multiTouch.Phase)
			if phase == "End" then
				touchLifted = true
			end
		end)
		local at = touch:peek()
		if at then
			startTouch(at)
		else
			touchPending = true
		end
	end
	local function touchReleased()
		if touchContact == nil then
			endTouch("Cancel")
			return
		end
		local function settle()
			endTouch(if touchLifted then "End" else "Cancel")
		end
		local clock = frames
		if touchLifted or clock == nil then
			settle()
			return
		end
		stopSettle = clock.onFrame(function()
			settle()
		end)
	end

	positionAction = Host.InputAction {
		Name = "MousePosition",
		Type = E.InputActionType.ViewportPosition,
		StateChanged = function(value: unknown)
			if typeof(value) ~= "Vector2" or parent:peek() == nil then
				return
			end
			local at = toGui(value)
			mouse:set(at)
			for _, button in BUTTONS do
				local contact = contacts[button]
				if contact then
					contact.position = at
					contact.state = "Change"
					emit(movedListeners, contact)
				end
			end
		end,
		Host.InputBinding { KeyCode = E.KeyCode.MousePosition },
	}
	Host.InputContext {
		Name = "FacetPointer",
		Parent = parent,
		Priority = INPUT_OBSERVER_PRIORITY,
		Sink = false,
		positionAction,
		bool("MousePrimary", "Primary", E.KeyCode.MouseLeftButton),
		bool("MouseSecondary", "Secondary", E.KeyCode.MouseRightButton),
		Host.InputAction {
			Name = "Wheel",
			Type = E.InputActionType.Direction1D,
			StateChanged = function(value: unknown)
				if type(value) ~= "number" or value == 0 or parent:peek() == nil then
					return
				end
				local at = current()
				if at == nil then
					return
				end
				local notches = math.round(value * step)
				emit(wheelListeners, if notches == 0 then math.sign(value) else notches, at)
			end,
			Host.InputBinding { KeyCode = E.KeyCode.MouseWheel },
		},
		Host.InputAction {
			Name = "TouchPosition",
			Type = E.InputActionType.ViewportPosition,
			StateChanged = function(value: unknown)
				if typeof(value) ~= "Vector2" or parent:peek() == nil then
					return
				end
				if value.X == -1 and value.Y == -1 then
					touch:set(nil)
					return
				end
				local at = fromDevice(value)
				touch:set(at)
				if touchPending then
					startTouch(at)
					return
				end
				local contact = touchContact
				if contact and stopSettle == nil and contact.position ~= at then
					contact.position = at
					contact.state = "Change"
					emit(movedListeners, contact)
				end
			end,
			Host.InputBinding { KeyCode = E.KeyCode.TouchPosition },
		},
		Host.InputAction {
			Name = "TouchPrimary",
			Type = E.InputActionType.Bool,
			Pressed = touchPressed,
			Released = touchReleased,
			Host.InputBinding { KeyCode = E.KeyCode.TouchPosition },
		},
	}

	Compose.watch(function(use: ComposeTypes.Use)
		if use(parent) == nil then
			mouse:set(nil)
			touch:set(nil)
			finish("Primary", "Cancel")
			finish("Secondary", "Cancel")
			endTouch("Cancel")
		end
	end)

	local function watchFrames()
		if #wheelListeners > 0 and stopFrames == nil and frames then
			stopFrames = frames.onFrame(function(delta: number)
				if delta > 0 then
					step = delta
				end
			end)
		elseif #wheelListeners == 0 and stopFrames then
			local stop = stopFrames
			stopFrames = nil
			stop()
			step = FALLBACK_STEP
		end
	end

	local live = Compose.formula(function(use: ComposeTypes.Use): boolean
		return use(parent) ~= nil
	end)
	local pointer: Pointer = {
		live = live,
		mouse = mouse,
		touch = touch,
		pressed = function(listener: (Contact) -> ()): () -> ()
			return subscribe(pressedListeners, listener)
		end,
		moved = function(listener: (Contact) -> ()): () -> ()
			return subscribe(movedListeners, listener)
		end,
		released = function(listener: (Contact) -> ()): () -> ()
			return subscribe(releasedListeners, listener)
		end,
		wheel = function(listener: (number, Vector2) -> ()): () -> ()
			local stop = subscribe(wheelListeners, listener)
			watchFrames()
			return function()
				stop()
				watchFrames()
			end
		end,
		held = function(button: Button): Contact?
			return contacts[button]
		end,
	}
	return pointer,
		function()
			unwatchLifts()
			if stopFrames then
				stopFrames()
				stopFrames = nil
			end
			resources[ctx] = nil
		end
end

local function pointerOf(ctx: Types.Context): Pointer
	local acquire = resources[ctx]
	if not acquire then
		acquire = ctx.Compose.createSharedResource(function(): (Pointer, (() -> ())?)
			return create(ctx)
		end)
		resources[ctx] = acquire
	end
	return assert(acquire)()
end

return table.freeze({
	INPUT_OBSERVER_PRIORITY = INPUT_OBSERVER_PRIORITY,
	TOUCH_LONG_PRESS = TOUCH_LONG_PRESS,
	pointerOf = pointerOf,
})
