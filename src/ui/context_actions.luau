--!strict
local ComposeTypes = require("../vendor/compose/core")
local Shared = require("./types")
local reservedKeys = require("./reserved_keys")
local selectionKeys = require("./selection_keys")

type ModalPortal = { node: Instance, anchor: Instance }
type ActionSettings = {
	onReleased: (() -> ())?,
	priority: number?,
	sink: boolean?,
	capture: boolean?,
	group: string?,
	conditional: { binding: Shared.ActionBinding, when: (ComposeTypes.Use) -> boolean }?,
	direction2D: ((Vector2) -> ())?,
}

local inputRoots: { [Instance]: Instance } = setmetatable({}, { __mode = "k" })

return function(ctx: Shared.Context, config: Shared.Config)
	local Compose, runtime, Host, Enum = ctx.Compose, ctx.runtime, ctx.Host, ctx.types.Enum
	local function client(): (Player?, ReplicatedStorage?)
		local services: Shared.Services = config.services or {}
		local players, storage = services.Players, services.ReplicatedStorage
		local player: Player? = if players then players.LocalPlayer else nil
		if player == nil or storage == nil then
			return nil, nil
		end
		return player, storage
	end
	function ctx.inputRoot(): (Instance?, Instance?)
		local _, storage = client()
		if storage == nil then
			return nil, nil
		end
		local root = inputRoots[storage]
		if root == nil or root.Parent ~= storage then
			local found = storage:FindFirstChild("FacetInput")
			if found and found:IsA("Folder") then
				root = found
			else
				local folder = runtime.host.render.createNode("Folder")
				assert(typeof(folder) == "Instance" and folder:IsA("Folder"))
				folder.Name = "FacetInput"
				folder.Parent = storage
				root = folder
			end
			inputRoots[storage] = assert(root)
		end
		return root, storage.Parent
	end
	local placement = Compose.cell(0)
	do
		local chosen = config.inputParent
		local player = client()
		if chosen and player then
			local connection = chosen.AncestryChanged:Connect(function()
				placement:set(placement:peek() + 1)
			end)
			if Compose.currentOwner() then
				Compose.cleanup(function()
					connection:Disconnect()
				end)
			end
		end
	end
	function ctx.contextParent(use: ComposeTypes.Use?): (Instance?, Instance?)
		if use then
			use(placement)
		end
		local chosen = config.inputParent
		local player = client()
		if player == nil or (chosen ~= nil and not chosen:IsDescendantOf(player)) then
			return chosen, nil
		end
		return ctx.inputRoot()
	end
	local function bindingKey(binding: Shared.ActionBinding): Enum.KeyCode?
		return if type(binding) == "string"
			then assert(Enum.KeyCode:FromName(binding), `Facet action: unknown key '{binding}'`)
			elseif type(binding) == "table" then ctx.read<<Enum.KeyCode?>>(binding.KeyCode)
			else binding
	end
	local reservedModifiers = table.freeze({ Enum.ModifierKey.Ctrl, Enum.ModifierKey.Alt, Enum.ModifierKey.Meta })
	type SelectionWaiters = { waiting: { [unknown]: () -> () }, count: number, stop: (() -> ())? }
	local selectionWaiters: { [Instance]: SelectionWaiters } = {}
	function ctx.whenSelected(gui: Instance, node: Instance, callback: () -> ()): ()
		assert(runtime.host.observation, "Roblox property observation is required")
		local waiters = selectionWaiters[gui]
		if waiters == nil then
			local created: SelectionWaiters = { waiting = {}, count = 0, stop = nil }
			selectionWaiters[gui] = created
			waiters = created
		end
		local registry = waiters
		Compose.cleanup(function()
			if registry.waiting[node] == callback then
				registry.waiting[node] = nil
				registry.count -= 1
				if registry.count == 0 and registry.stop then
					registry.stop()
					registry.stop = nil
				end
			end
		end)
		registry.waiting[node] = callback
		registry.count += 1
		if registry.stop == nil then
			registry.stop = ctx.selection.changed(function()
				local target = ctx.selection.get()
				local waiting = registry.waiting[target]
				if waiting then
					waiting()
				end
			end)
		end
		if rawequal(ctx.selection.get(), node) then
			callback()
		end
	end
	local shiftRoutes: { [Instance]: () -> () } = setmetatable({}, { __mode = "k" })
	function ctx.shiftRoute(root: Instance, handler: () -> ()): ()
		shiftRoutes[root] = handler
		Compose.cleanup(function()
			if shiftRoutes[root] == handler then
				shiftRoutes[root] = nil
			end
		end)
	end
	function ctx.shiftActivation(node: Instance, input: InputObject?): (() -> ())?
		if
			not (type(input) == "table" or (typeof(input) == "Instance" and input:IsA("InputObject")))
			or input.KeyCode ~= Enum.KeyCode.Return
			or not ctx.modifiers.of(input, "Shift")
		then
			return nil
		end
		local at: Instance? = node
		while at do
			local handler = shiftRoutes[at]
			if handler then
				return handler
			end
			at = at.Parent
		end
		return nil
	end
	ctx.modalScopes = Compose.cell<<{ Instance }>>({})
	ctx.modalReturn = {}
	ctx.modalPortals = Compose.cell<<{ ModalPortal }>>({})
	function ctx.modalPortal(node: Instance, anchor: Instance)
		local entry = { node = node, anchor = anchor }
		local entries = table.clone(ctx.modalPortals:peek())
		table.insert(entries, entry)
		ctx.modalPortals:set(entries)
		Compose.cleanup(function()
			local remaining = {}
			for _, portal in ctx.modalPortals:peek() do
				if portal ~= entry then
					table.insert(remaining, portal)
				end
			end
			ctx.modalPortals:set(remaining)
		end)
	end
	local function withinModal(node: Instance, use: ComposeTypes.Use?): boolean
		local scopes = ctx.readSource(ctx.modalScopes, use)
		local modal: Instance? = scopes[#scopes]
		if modal == nil then
			return true
		end
		local portals = ctx.readSource(ctx.modalPortals, use)
		local function inside(at: Instance?, visited: { [Instance]: boolean }): boolean
			if not at or visited[at] then
				return false
			end
			visited[at] = true
			if at == modal or at:IsDescendantOf(modal) then
				return true
			end
			for _, portal in portals do
				if (at == portal.node or at:IsDescendantOf(portal.node)) and inside(portal.anchor, visited) then
					return true
				end
			end
			return false
		end
		return inside(node, {})
	end
	ctx.withinModal = withinModal
	local guiGates: { [Instance]: GuiObject } = setmetatable({}, { __mode = "kv" })
	local layerGates: { [Instance]: LayerCollector } = setmetatable({}, { __mode = "kv" })
	local openGates: { [Instance]: boolean } = setmetatable({}, { __mode = "k" })
	function ctx.available(node: Instance, use: ComposeTypes.Use?): boolean
		local at: Instance? = node
		while at do
			local gui = guiGates[at]
			local layer = if gui == nil then layerGates[at] else nil
			if gui == nil and layer == nil and not openGates[at] then
				if at:IsA("GuiObject") then
					gui = at
					guiGates[at] = at
				elseif at:IsA("LayerCollector") then
					layer = at
					layerGates[at] = at
				else
					openGates[at] = true
				end
			end
			if gui then
				if not gui.Visible or not gui.Interactable then
					return false
				end
			elseif layer and not layer.Enabled then
				return false
			end
			at = at.Parent
		end
		return withinModal(node, use)
	end
	type ActionGroup = {
		context: InputContext,
	}
	type ActionScope = {
		parent: ComposeTypes.Value<Instance?>,
		available: ComposeTypes.Value<boolean>,
		groups: { [string]: ActionGroup },
	}
	function ctx.reserveKeys(handler: Shared.ReservedKeyHandler): ()
		local input = config.userInputService
		if input == nil then
			return
		end
		Compose.cleanup(reservedKeys.add(input, reservedModifiers, handler))
	end
	function ctx.navigationGamepads(): { Enum.UserInputType }
		local service = config.userInputService
		if service and service.GetNavigationGamepads then
			local pads = service:GetNavigationGamepads()
			if #pads > 0 then
				return pads
			end
		end
		local last = if service and service.GetLastInputType then service:GetLastInputType() else nil
		if last and string.find(last.Name, "^Gamepad") then
			return { last }
		end
		return { Enum.UserInputType.Gamepad1 }
	end
	local actionScopes: { [ComposeTypes.Owner]: { [Instance]: ActionScope } } = setmetatable({}, { __mode = "k" })
	function ctx.action(
		node: Instance,
		name: string,
		keyCodes: Shared.ActionBindings,
		enabledSource: Shared.Input<boolean>?,
		onPressed: () -> (),
		actionSettings: ActionSettings?
	)
		local settings: ActionSettings = actionSettings or {}
		local owner = assert(Compose.currentOwner(), "Facet action requires a Compose owner")
		local byNode = actionScopes[owner]
		if byNode == nil then
			local nodes: { [Instance]: ActionScope } = setmetatable({}, { __mode = "k" })
			actionScopes[owner] = nodes
			byNode = nodes
		end
		local scope = byNode[node]
		if scope == nil then
			local parent = Compose.cell<<Instance?>>(nil)
			local available = Compose.cell(false)
			local ancestryOwner: ComposeTypes.Owner?
			local function locate()
				if ComposeTypes.owner.isDisposed(owner) then
					return
				end
				if ancestryOwner then
					ComposeTypes.owner.dispose(ancestryOwner)
					ancestryOwner = nil
				end
				local collector: Instance? = node
				while collector and not collector:IsA("LayerCollector") do
					collector = collector.Parent
				end
				local _, world = ctx.contextParent()
				if collector == nil or (world ~= nil and not node:IsDescendantOf(world)) then
					parent:set(nil)
					available:set(false)
					return
				end
				local childOwner = ComposeTypes.owner.createChild(owner)
				ancestryOwner = childOwner
				Compose.withOwner(childOwner, function()
					local sources: { ComposeTypes.ReadOnlyValue<boolean> } = {}
					local at: Instance? = node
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
						local placed, placedWorld = ctx.contextParent(use)
						parent:set(
							if placedWorld and not node:IsDescendantOf(placedWorld) then nil else placed or collector
						)
					end)
					Compose.watch(function(use: ComposeTypes.Use)
						local enabled = true
						for _, source in sources do
							if use(source) == false then
								enabled = false
							end
						end
						available:set(enabled)
					end)
				end)
			end
			locate()
			runtime.connect(node, "AncestryChanged", locate)
			runtime.connect(node, "Destroying", function()
				if ComposeTypes.owner.isDisposed(owner) then
					return
				end
				if ancestryOwner then
					ComposeTypes.owner.dispose(ancestryOwner)
					ancestryOwner = nil
				end
				parent:set(nil)
				available:set(false)
			end)
			local created: ActionScope = { parent = parent, available = available, groups = {} }
			scope = created
			byNode[node] = created
		end
		local activeScope = assert(scope)
		local parent, available = activeScope.parent, activeScope.available
		local groups = activeScope.groups
		local group = if settings.group then groups[settings.group] else nil
		local gui = config.guiService
		local keyInput = config.userInputService
		local captured: { by: ("action" | "keys")? }? = nil
		local function engaged(): boolean
			return ctx.readSource(available) and ctx.available(node) and ctx.read(enabledSource) ~= false
		end
		local p: Shared.InputActionProps = {
			Name = name,
			Type = if settings.direction2D then Enum.InputActionType.Direction2D else Enum.InputActionType.Bool,
			Pressed = function()
				local capture = captured
				if capture then
					if capture.by == "keys" then
						return
					end
					capture.by = "action"
				end
				if engaged() then
					onPressed()
				end
			end,
			Released = function()
				local capture = captured
				if capture then
					capture.by = nil
				end
				if settings.onReleased then
					settings.onReleased()
				end
			end,
		}
		local function bind(binding: Shared.ActionBinding): Instance
			return Host.InputBinding(if type(binding) == "table"
				then binding
				else {
					KeyCode = bindingKey(binding),
				})
		end
		local reservedBound: { [string]: boolean } = {}
		local reservedProps: Shared.InputActionProps = {
			Name = name .. "Reserved",
			Type = Enum.InputActionType.Bool,
		}
		local boundCodes: { Enum.KeyCode } = {}
		for _, binding in keyCodes do
			local code = bindingKey(binding)
			if code then
				table.insert(boundCodes, code)
			end
			if code and keyInput and reservedKeys.KEYS[code.Name] then
				reservedBound[code.Name] = true
				reservedProps[#reservedProps + 1] = bind(binding)
			else
				p[#p + 1] = bind(binding)
			end
		end
		local conditional = settings.conditional
		if conditional then
			p[#p + 1] = Compose.show(conditional.when, function()
				return bind(conditional.binding)
			end)
		end
		local action = Host.InputAction(p)
		local reservedAction = if next(reservedBound) ~= nil then Host.InputAction(reservedProps) else nil
		if settings.direction2D then
			runtime.connect(action, "StateChanged", settings.direction2D)
		end
		local function enabledBody(use: ComposeTypes.Use): boolean
			return use(parent) ~= nil
				and ctx.read(enabledSource, use) ~= false
				and use(available)
				and withinModal(node, use)
		end
		local activationGate: (InputContext | InputAction)? = nil
		if reservedAction then
			local down = false
			ctx.reserveKeys({
				keys = reservedBound,
				priority = settings.priority or 2000,
				sink = settings.sink ~= false,
				node = node,
				gui = config.guiService,
				selected = ctx.selection.get,
				enabled = function(): boolean
					local gate = activationGate
					return gate ~= nil and gate.Enabled
				end,
				press = function()
					down = true
					if engaged() then
						onPressed()
					end
				end,
				release = function()
					if not down then
						return
					end
					down = false
					if settings.onReleased then
						settings.onReleased()
					end
				end,
			})
		end
		local context: InputContext
		if group then
			context = group.context
			runtime.decorate(action, { Enabled = enabledBody })
			action.Parent = context
			if reservedAction then
				runtime.decorate(reservedAction, { Enabled = enabledBody })
				reservedAction.Parent = context
			end
		elseif settings.group then
			runtime.decorate(action, { Enabled = enabledBody })
			if reservedAction then
				runtime.decorate(reservedAction, { Enabled = enabledBody })
			end
			context = Host.InputContext("Facet" .. settings.group)({
				Parent = parent,
				Priority = settings.priority or 2000,
				Sink = settings.sink ~= false,
				Enabled = function(use: ComposeTypes.Use): boolean
					return use(parent) ~= nil and use(available)
				end,
				action,
				reservedAction,
			})
			groups[settings.group] = { context = context }
		else
			context = Host.InputContext("Facet" .. name)({
				Parent = parent,
				Priority = settings.priority or 2000,
				Sink = settings.sink ~= false,
				Enabled = enabledBody,
				action,
				reservedAction,
			})
		end
		local gate = if settings.group then action else context
		activationGate = gate
		if settings.capture and gui and gui.GetPropertyChangedSignal and keyInput then
			local selection = ctx.selection.observe()
			local enabled = ctx.observe.Enabled(gate)
			local steering: { [string]: string } = {}
			local letters: { [string]: string } = {}
			local dedicated: { [string]: boolean } = {}
			for _, binding in keyCodes do
				local code = bindingKey(binding)
				for _, direction in { "Up", "Down", "Left", "Right" } do
					local letter = ({ Up = "W", Down = "S", Left = "A", Right = "D" })[direction]
					if
						code
						and (
							code == Enum.KeyCode:FromName(direction)
							or code == Enum.KeyCode:FromName("DPad" .. direction)
							or code == Enum.KeyCode:FromName(letter)
						)
					then
						steering[code.Name] = direction
						if code == Enum.KeyCode:FromName(letter) then
							letters[letter] = direction
						else
							dedicated[direction] = true
						end
					end
				end
			end
			local directions: { string } = {}
			if next(steering) == nil then
				return action, context
			end
			local steeringCodes: { [string]: boolean } = {}
			for codeName in steering do
				steeringCodes[codeName] = true
			end
			local capture: { by: ("action" | "keys")? } = { by = nil }
			captured = capture
			local heldDirections: ComposeTypes.Value<{ [string]: boolean }> = Compose.cell({})
			for _, direction in steering do
				if not table.find(directions, direction) then
					table.insert(directions, direction)
				end
			end
			local steerable = Compose.formula(function(use: ComposeTypes.Use): boolean
				return use(enabled) and use(selection) ~= nil
			end)
			local function nextSelection(target: GuiObject, direction: string): GuiObject?
				if direction == "Up" then
					return target.NextSelectionUp
				elseif direction == "Down" then
					return target.NextSelectionDown
				elseif direction == "Left" then
					return target.NextSelectionLeft
				end
				return target.NextSelectionRight
			end
			local function setNextSelection(target: GuiObject, direction: string, value: GuiObject?): ()
				runtime.host.render.setProperty(target, "NextSelection" .. direction, value)
			end
			local departed: { from: GuiObject, to: GuiObject }? = nil
			local forget: (() -> ())? = nil
			local function settle(): ()
				departed = nil
				local stop = forget
				forget = nil
				if stop then
					stop()
				end
			end
			Compose.cleanup(settle)
			local function depart(from: GuiObject, to: GuiObject): ()
				settle()
				departed = { from = from, to = to }
				local frames = runtime.host.frames
				if frames then
					forget = frames.onFrame(settle)
				end
			end
			local pinned: GuiObject? = nil
			local pinnedLetters: { [string]: boolean }? = nil
			local pinnedDirections: { string } = {}
			local previous: { [string]: GuiObject? } = {}
			local function release(): ()
				local target = pinned
				if target then
					for _, direction in pinnedDirections do
						if nextSelection(target, direction) == target then
							setNextSelection(target, direction, previous[direction])
						end
					end
				end
				pinned = nil
				table.clear(pinnedDirections)
				table.clear(previous)
			end
			Compose.watch(function(use: ComposeTypes.Use)
				local target: GuiObject? = if use(steerable) then use(selection) else nil
				local heldLetters = use(heldDirections)
				if target == pinned and heldLetters == pinnedLetters then
					return
				end
				if target and pinned and target ~= pinned and capture.by == nil then
					for letter in letters do
						if selectionKeys.held(ctx, assert(Enum.KeyCode:FromName(letter))) then
							ctx.selection.set(pinned)
							return
						end
					end
					if next(letters) ~= nil then
						depart(pinned, target)
					end
				end
				if target ~= pinned and not selectionKeys.anyHeld(ctx, boundCodes) then
					capture.by = nil
				end
				release()
				pinnedLetters = heldLetters
				if target then
					pinned = target
					for _, direction in directions do
						if dedicated[direction] or heldLetters[direction] then
							table.insert(pinnedDirections, direction)
							previous[direction] = nextSelection(target, direction)
							setNextSelection(target, direction, target)
						end
					end
				end
			end)
			Compose.cleanup(release)
			local released = settings.onReleased
			Compose.cleanup(selectionKeys.subscribe(ctx, {
				codes = steeringCodes,
				began = function(code: Enum.KeyCode, _event: InputObject)
					if not steerable:peek() then
						return
					end
					local direction = letters[code.Name]
					local away = departed
					settle()
					local returning = if direction and away and ctx.selection.get() == away.to then away.from else nil
					if direction then
						local heldLetters = table.clone(heldDirections:peek())
						heldLetters[direction] = true
						heldDirections:set(heldLetters)
					end
					if capture.by == "action" then
						return
					end
					capture.by = "keys"
					if returning and returning.Parent ~= nil then
						ctx.selection.set(returning)
					end
					if engaged() then
						onPressed()
					end
				end,
				ended = function(code: Enum.KeyCode, _event: InputObject)
					local direction = letters[code.Name]
					if direction then
						local heldLetters = table.clone(heldDirections:peek())
						heldLetters[direction] = nil
						heldDirections:set(heldLetters)
					end
					capture.by = nil
					if released then
						released()
					end
				end,
			}))
		end
		return action, context
	end
end
