--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Env = require("./environment_types")
local outsidePress = require("./outside_press")
local selectionScope = require("./selection_scope")
local selectionNavigation = require("./selection_navigation")

type Record = selectionScope.Record
export type Selection = {
	track: (Instance) -> (),
	responder: (Instance, Env.ResponderOptions?) -> Env.Responder,
	spaceActivates: (Instance) -> (ComposeTypes.Use) -> boolean,
}

local RESPONDER_KEYS =
	{ passive = true, gameplayGuard = true, traversalWrap = true, engageOnPress = true, resignOnActivate = true }

local KEYBOARD_NAVIGATION_DEFAULT = true

return function(ctx: Shared.Context): Selection
	local Compose, runtime, config = ctx.Compose, ctx.runtime, ctx.config
	local E = ctx.types.Enum
	local gui = config.guiService
	local input = config.userInputService
	local responders: ComposeTypes.Value<{ Record }> = Compose.cell({})
	local keyboardNavigation = if config.keyboardNavigation == nil
		then KEYBOARD_NAVIGATION_DEFAULT
		else config.keyboardNavigation
	local registry: { [Instance]: boolean } = setmetatable({}, { __mode = "k" })

	local scope = selectionScope(ctx, registry, responders)
	local collectorOf = scope.collectorOf

	local function inputHost(use: ComposeTypes.Use?): Instance?
		local parent = ctx.contextParent(use)
		if parent == nil then
			local players = config.services.Players
			local player = if players then players.LocalPlayer else nil
			parent = if player then player:FindFirstChildOfClass("PlayerGui") else nil
		end
		return parent
	end
	local function inputHostSource(): ComposeTypes.ReadOnlyValue<Instance?>
		return Compose.formula(function(use: ComposeTypes.Use): Instance?
			return inputHost(use)
		end)
	end

	local acquire = Compose.createSharedResource(
		selectionNavigation(ctx, scope, registry, responders, keyboardNavigation, inputHostSource)
	)

	local function track(node: Instance): ()
		if gui == nil and input == nil then
			return
		end
		registry[node] = true
		if Compose.currentOwner() ~= nil then
			Compose.cleanup(function()
				registry[node] = nil
			end)
		end
		acquire()
	end

	local function responder(root: Instance, options: Env.ResponderOptions?): Env.Responder
		assert(Compose.currentOwner() ~= nil, "Facet UI.responder must run inside a component or Compose owner")
		assert(
			(root :: Instance?) ~= nil and root.IsA ~= nil and (root:IsA("GuiObject") or root:IsA("LayerCollector")),
			"Facet UI.responder expects a GuiObject or a LayerCollector"
		)
		local settings: Env.ResponderOptions = options or {}
		for key, value in settings :: { [string]: boolean } do
			assert(RESPONDER_KEYS[key] == true, `Facet UI.responder: unknown option '{tostring(key)}'`)
			assert(type(value) == "boolean", `Facet UI.responder: {tostring(key)} must be a boolean`)
		end
		local passive = settings.passive ~= false
		local engaged = Compose.cell(not passive)
		if settings.traversalWrap == false then
			root:SetAttribute("FacetTraversalWrap", false)
		end
		if settings.gameplayGuard == false then
			root:SetAttribute("FacetGameplayGuard", false)
		end
		local record: Record = { root = root, passive = passive, engaged = engaged }
		local list = table.clone(responders:peek())
		table.insert(list, record)
		responders:set(list)
		Compose.cleanup(function()
			local remaining = table.clone(responders:peek())
			local index = table.find(remaining, record)
			if index then
				table.remove(remaining, index)
				responders:set(remaining)
			end
		end)
		local function inside(node: Instance?): boolean
			return node ~= nil and (node == (root :: Instance) or node:IsDescendantOf(root))
		end
		local function engage(): ()
			engaged:set(true)
		end
		local function resign(): ()
			if not passive then
				return
			end
			engaged:set(false)
			if gui and inside(ctx.selection.get()) then
				ctx.selection.set(nil)
			end
		end
		local host = inputHostSource()
		if passive and gui and gui.GetPropertyChangedSignal then
			local selected = ctx.selection.observe()
			Compose.watch(function(use: ComposeTypes.Use)
				local current = use(selected)
				if current == nil then
					return
				end
				if inside(current) then
					engaged:set(true)
				elseif engaged:peek() then
					engaged:set(false)
				end
			end)
			if input then
				local keys = input
				Compose.cleanup(outsidePress.observe(ctx, function(event: InputObject, _: boolean, phase)
					if phase ~= "Begin" then
						return
					end
					local kind = event.UserInputType
					if kind ~= E.UserInputType.MouseButton1 and kind ~= E.UserInputType.Touch then
						return
					end
					if settings.engageOnPress == false and not engaged:peek() then
						return
					end
					local collector = if root:IsA("LayerCollector") then root else collectorOf(root)
					local host: Instance? = if collector
						then collector:FindFirstAncestorWhichIsA("BasePlayerGui") or collector.Parent
						else nil
					local found, method = pcall(function(): unknown
						return ((host :: unknown) :: { GetGuiObjectsAtPosition: unknown? }).GetGuiObjectsAtPosition
					end)
					if host == nil or not found or method == nil then
						return
					end
					local hits = (host :: BasePlayerGui):GetGuiObjectsAtPosition(event.Position.X, event.Position.Y)
					for _, hit in hits do
						if inside(hit) then
							engaged:set(true)
							local at: Instance? = hit
							while at and at ~= root.Parent do
								if
									kind ~= E.UserInputType.Touch
									and keys.PreferredInput ~= E.PreferredInput.Touch
									and at:IsA("GuiObject")
									and at.Selectable
								then
									ctx.selection.set(at)
									break
								end
								at = at.Parent
							end
							return
						end
					end
					if engaged:peek() then
						resign()
					end
				end))
			end
			if settings.resignOnActivate then
				local function activated(button: GuiObject)
					if ctx.selection.get() ~= button or not inside(button) then
						return
					end
					local function settle()
						if ctx.selection.get() == button and ctx.withinModal(root) then
							resign()
						end
					end
					if task and task.defer then
						task.defer(settle)
					else
						settle()
					end
				end
				record.activated = activated
				local listening: { [Instance]: boolean } = setmetatable({}, { __mode = "ks" })
				local function listen(node: Instance): ()
					if not node:IsA("GuiButton") or listening[node] then
						return
					end
					listening[node] = true
					local button: GuiButton = node
					runtime.connect(button, "Activated", function(event: InputObject?)
						if event == nil or event.KeyCode ~= E.KeyCode.ButtonA then
							return
						end
						activated(button)
					end)
				end
				listen(root)
				for _, node in root:GetDescendants() do
					listen(node)
				end
				runtime.connect(root, "DescendantAdded", Compose.bindOwner(listen))
			end
			if config.escapeNavigation ~= false then
				ctx.reserveKeys({
					keys = { Escape = true },
					priority = 30,
					sink = false,
					node = root,
					gui = gui,
					selected = ctx.selection.get,
					enabled = function(): boolean
						return engaged:peek()
					end,
					press = resign,
					release = function() end,
				})
			end
			if host:peek() then
				ctx.Host.InputContext {
					Name = "FacetResponderCancel",
					Parent = host,
					Priority = 30,
					Sink = false,
					Enabled = function(use: ComposeTypes.Use): boolean
						return use(engaged)
					end,
					ctx.Host.InputAction {
						Name = "Cancel",
						Type = E.InputActionType.Bool,
						Pressed = resign,
						ctx.Host.InputBinding { KeyCode = E.KeyCode.ButtonB },
					},
				}
				if settings.gameplayGuard ~= false then
					ctx.Host.InputContext {
						Name = "FacetGameplayGuard",
						Parent = host,
						Priority = 3000,
						Sink = true,
						Enabled = function(use: ComposeTypes.Use): boolean
							return use(engaged)
						end,
						ctx.Host.InputAction {
							Name = "Guard",
							Type = E.InputActionType.Bool,
							ctx.Host.InputBinding { KeyCode = E.KeyCode.Space },
						},
					}
				end
			end
		end
		local state = Compose.formula(function(use: ComposeTypes.Use): Env.ResponderState
			return if use(engaged) then "engaged" else "passive"
		end)
		return table.freeze({
			state = state,
			engage = engage,
			resign = resign,
		})
	end

	local function spaceActivates(node: Instance): (ComposeTypes.Use) -> boolean
		return function(): boolean
			if not keyboardNavigation then
				return false
			end
			local at: Instance? = node
			while at do
				if at:GetAttribute("FacetGameplayGuard") == false then
					return false
				end
				at = at.Parent
			end
			return true
		end
	end

	return {
		track = track,
		responder = responder,
		spaceActivates = spaceActivates,
	}
end
