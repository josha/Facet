--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local activation = require("./activation")
local layoutKit = require("./layout_kit")
local selectionKeys = require("./selection_keys")
local selectionScope = require("./selection_scope")

local SLIP_SECONDS = 0.15

return function(
	ctx: Shared.Context,
	scope: selectionScope.Scope,
	registry: { [Instance]: boolean },
	responders: ComposeTypes.Value<{ selectionScope.Record }>,
	keyboardNavigation: boolean,
	inputHostSource: () -> ComposeTypes.ReadOnlyValue<Instance?>
): () -> (nil, (() -> ())?)
	local Compose, config = ctx.Compose, ctx.config
	local E = ctx.types.Enum
	local gui = config.guiService
	local input = config.userInputService
	local shown, hidden, entryOf, traverse = scope.shown, scope.hidden, scope.entryOf, scope.traverse
	local enter, snapshot, keyed, survivor = scope.enter, scope.snapshot, scope.keyed, scope.survivor

	return function(): (nil, (() -> ())?)
		local service = gui
		local keys = input
		activation.install(ctx)
		if service == nil or keys == nil or not service.GetPropertyChangedSignal then
			return nil, nil
		end
		local selectedObject = ctx.selection.observe()
		local gamepad = config.services.GamepadService
		if gamepad then
			local cursor = ctx.observe.GamepadCursorEnabled(gamepad)
			Compose.watch(function(use: ComposeTypes.Use)
				if use(cursor) then
					ctx.selection.set(nil)
				end
			end)
		end
		local keyboard = ctx.observe.KeyboardEnabled(keys)
		local preferred = ctx.observe.PreferredInput(keys)
		local padPreferred, padMade = false, false
		local function ownedByFacet(node: Instance?): boolean
			while node do
				if registry[node] then
					return true
				end
				node = node.Parent
			end
			return false
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local selected = use(selectedObject)
			padMade = ctx.selectionInput() == "Gamepad" and ownedByFacet(selected)
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			local pad = use(preferred) == E.PreferredInput.Gamepad
			if padPreferred and not pad and padMade and ctx.selection.get() ~= nil then
				ctx.selection.set(nil)
			end
			padPreferred = pad
		end)
		local record: selectionScope.Snapshot? = nil
		local pending = false
		local function recover(): ()
			pending = false
			if #ctx.modalScopes:peek() > 0 then
				return
			end
			local current = ctx.selection.get()
			if current and shown(current) then
				return
			end
			local previous = record
			if previous == nil or previous.modal or keyed(previous) then
				return
			end
			if shown(previous.node) and previous.node.Selectable then
				return
			end
			local target = survivor(previous)
			if target then
				ctx.selection.set(target)
			end
		end
		local wake = Compose.cell(0)
		Compose.watch(function(use: ComposeTypes.Use)
			if use(wake) > 0 and pending then
				recover()
			end
		end)
		local function schedule(): ()
			if pending or record == nil or record.modal or keyed(record) then
				return
			end
			pending = true
			wake:set(wake:peek() + 1)
		end
		local rescope = layoutKit.scope(Compose, assert(Compose.currentOwner()))
		local function forward(container: ScrollingFrame): boolean
			if container:GetAttribute("FacetSelectionOwner") == true then
				return false
			end
			local target = entryOf(container, if record then record.node else nil)
			if target == nil then
				return false
			end
			ctx.selection.set(target)
			return true
		end
		local function track(current: GuiObject): ()
			rescope(function()
				local sources: { ComposeTypes.ReadOnlyValue<unknown> } = { ctx.observe.Parent(current) }
				local at: Instance? = current
				while at do
					if at:IsA("GuiObject") then
						table.insert(sources, ctx.observe.Visible(at))
						table.insert(sources, ctx.observe.Interactable(at))
					elseif at:IsA("LayerCollector") then
						table.insert(sources, ctx.observe.Enabled(at))
						break
					end
					at = at.Parent
				end
				Compose.watch(function(use: ComposeTypes.Use)
					for _, source in sources do
						use(source)
					end
					if ctx.selection.get() ~= current then
						return
					end
					if not shown(current) then
						schedule()
					elseif current:IsA("ScrollingFrame") then
						forward(current)
					end
				end)
			end)
		end
		Compose.watch(function(use: ComposeTypes.Use)
			local current = use(selectedObject)
			if current and current:IsA("ScrollingFrame") and shown(current) and forward(current) then
				return
			end
			if current and shown(current) then
				if record == nil or record.node ~= current then
					record = snapshot(current)
					track(current)
				end
			else
				if current and current:IsA("ScrollingFrame") then
					track(current)
				end
				schedule()
			end
		end)
		Compose.cleanup(selectionKeys.subscribe(ctx, {
			codes = { DPadUp = true, DPadDown = true, DPadLeft = true, DPadRight = true },
			began = function()
				enter()
			end,
		}))
		local host = inputHostSource()
		if host:peek() then
			ctx.Host.InputContext {
				Name = "FacetEntry",
				Parent = host,
				Priority = 30,
				Sink = false,
				ctx.Host.InputAction {
					Name = "Enter",
					Type = E.InputActionType.Direction2D,
					StateChanged = function(value: unknown)
						if typeof(value) == "Vector2" and value.Magnitude >= 0.5 then
							enter()
						end
					end,
					ctx.Host.InputBinding { KeyCode = E.KeyCode.Thumbstick1 },
				},
			}
			local frames = ctx.runtime.host.frames
			local now = if frames then frames.now else os.clock
			local current: GuiObject?, before: GuiObject?, movedAt = ctx.selection.get(), nil, -math.huge
			Compose.watch(function(use: ComposeTypes.Use)
				local selected = use(selectedObject)
				if selected and selected ~= current then
					if now() - movedAt >= SLIP_SECONDS then
						before = current
					end
					current, movedAt = selected, now()
				end
			end)
			ctx.Host.InputContext {
				Name = "FacetStickPress",
				Parent = host,
				Priority = 5000,
				Sink = true,
				Enabled = function(use: ComposeTypes.Use): boolean
					local selected = use(selectedObject)
					return ctx.read(config.stickPress, use) ~= false
						and selected ~= nil
						and activation.has(selected)
						and ownedByFacet(selected)
				end,
				ctx.Host.InputAction {
					Name = "Press",
					Type = E.InputActionType.Bool,
					Pressed = function()
						if service.MenuIsOpen then
							return
						end
						local target = ctx.selection.get()
						local slipped = before
						if
							slipped
							and slipped ~= target
							and now() - movedAt < SLIP_SECONDS
							and activation.has(slipped)
							and ctx.available(slipped)
						then
							ctx.selection.set(slipped)
							target = slipped
						end
						if target and ctx.available(target) then
							local haptic = if target:IsA("GuiButton") then target.PressHapticEffect else nil
							if haptic then
								haptic:Play()
							end
							activation.trigger(target)
							for _, record in responders:peek() do
								if record.activated then
									record.activated(target)
								end
							end
						end
					end,
					ctx.Host.InputBinding { KeyCode = E.KeyCode.ButtonL3 },
				},
			}
			local traversable = Compose.formula(function(use: ComposeTypes.Use): boolean
				if not keyboardNavigation or use(keyboard) ~= true then
					return false
				end
				local current = use(selectedObject)
				if current ~= nil then
					if ownedByFacet(current) then
						return true
					end
					for _, record in use(responders) do
						if current == record.root or current:IsDescendantOf(record.root) then
							return true
						end
					end
					return false
				end
				local resting = false
				for _, record in use(responders) do
					if not record.passive or use(record.engaged) then
						return true
					end
					if not hidden(record.root) then
						resting = true
					end
				end
				return not resting
			end)
			local function step(event: InputObject?)
				traverse(if ctx.modifiers.of(event, "Shift") then -1 else 1)
			end
			local tabCodes = { E.KeyCode.Tab }
			local route: ("action" | "input")? = nil
			ctx.reserveKeys({
				keys = { Tab = true },
				priority = 1500,
				sink = true,
				editing = ownedByFacet,
				gui = service,
				selected = ctx.selection.get,
				enabled = function(): boolean
					return traversable:peek()
				end,
				press = function(event: InputObject?)
					if route == "action" then
						return
					end
					route = "input"
					step(event)
				end,
				release = function()
					if route == "input" then
						route = nil
					end
				end,
			})
			ctx.Host.InputContext {
				Name = "FacetTraversal",
				Parent = host,
				Priority = 1500,
				Sink = true,
				Enabled = traversable,
				ctx.Host.InputAction {
					Name = "Traverse",
					Type = E.InputActionType.Bool,
					Pressed = function()
						if route == "input" and selectionKeys.anyHeld(ctx, tabCodes) then
							return
						end
						if
							ctx.modifiers.of(nil, "Control")
							or ctx.modifiers.of(nil, "Alt")
							or ctx.modifiers.of(nil, "Meta")
						then
							return
						end
						route = "action"
						step(nil)
					end,
					Released = function()
						if route == "action" then
							route = nil
						end
					end,
					ctx.Host.InputBinding { KeyCode = E.KeyCode.Tab },
				},
			}
		end
		return nil, nil
	end
end
