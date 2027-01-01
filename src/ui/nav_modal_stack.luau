--!strict
local Types = require("./types")
local Nav = require("./navigation_types")
local ComposeTypes = require("../vendor/compose/src/core")
local surfaceKit = require("./nav_surface_kit")
local glass = require("./glass")
local gameplayHold = require("./gameplay_hold")
local entryUpgrade = require("./entry_upgrade")
local pageBack = require("./nav_page_back")

export type Modal = (() -> GuiObject, (string?) -> (), Nav.ModalOptions?) -> Frame

return function(ctx: Types.Context, kit: surfaceKit.Kit): Modal
	local Compose, Host, runtime = ctx.Compose, ctx.Host, ctx.runtime
	local E, D2, V2 = ctx.types.Enum, ctx.types.UDim2, ctx.types.Vector2
	local gui = kit.gui
	local within, displayed, firstSelectable = kit.within, kit.displayed, kit.firstSelectable
	local function modal(content: () -> GuiObject, dismiss: (string?) -> (), options: Nav.ModalOptions?): Frame
		local spec: Nav.ModalOptions = options or {}
		local exiting = spec.exiting
		local shown = spec.appearance
		local previous = if gui then ctx.selection.get() else nil
		local preferred = kit.preference()
		local focusIn = kit.selecting()
		local stackZ = spec.ZIndex or (100 + #ctx.modalScopes:peek() * 10)
		local panel = content()
		runtime.decorate(panel, {
			SelectionGroup = true,
			ZIndex = stackZ + 1,
		})
		local root: Frame
		local function near(point: Vector2): boolean
			local margin = spec.outsideMargin or 24
			local boxes: { GuiObject } = { panel }
			if root and root.AbsoluteSize.X > 0 then
				local at, size = panel.AbsolutePosition, panel.AbsoluteSize
				local start, bounds = root.AbsolutePosition, root.AbsoluteSize
				local full = at.X <= start.X + 1
					and at.Y <= start.Y + 1
					and at.X + size.X >= start.X + bounds.X - 1
					and at.Y + size.Y >= start.Y + bounds.Y - 1
				if full then
					boxes = {}
					for _, child in panel:GetChildren() do
						if child:IsA("GuiObject") and child.Visible and child.Name ~= "OutlineFade" then
							table.insert(boxes, child)
						end
					end
				end
			end
			for _, box in boxes do
				local at, size = box.AbsolutePosition, box.AbsoluteSize
				if
					size.X > 0
					and size.Y > 0
					and point.X >= at.X - margin
					and point.X <= at.X + size.X + margin
					and point.Y >= at.Y - margin
					and point.Y <= at.Y + size.Y + margin
				then
					return true
				end
			end
			return false
		end
		local back = function()
			if root and not ctx.available(root) then
				return
			end
			if ctx.read(spec.canDismiss) ~= false then
				dismiss("cancel")
			end
		end
		local props: Types.FrameProps = {
			Name = spec.Name or "Modal",
			BorderSizePixel = 0,
			Size = D2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Active = true,
			SelectionGroup = true,
			SelectionBehaviorUp = E.SelectionBehavior.Stop,
			SelectionBehaviorDown = E.SelectionBehavior.Stop,
			SelectionBehaviorLeft = E.SelectionBehavior.Stop,
			SelectionBehaviorRight = E.SelectionBehavior.Stop,
			ZIndex = stackZ,
			Host.ScrollingFrame "Scrim" {
				BorderSizePixel = 0,
				Size = D2.fromScale(1, 1),
				Active = true,
				CanvasSize = D2.new(),
				ScrollBarThickness = 0,
				BackgroundTransparency = if spec.backgroundTransparency == nil
					then nil
					else function(use: ComposeTypes.Use)
						local authored = ctx.read(spec.backgroundTransparency, use)
						local value = if type(authored) == "number" then math.clamp(authored, 0, 1) else 1
						local amount = if shown then shown(use) else 1
						return if value >= 1 then 1 else 1 - (1 - value * preferred(use)) * amount
					end,
				BackgroundColor3 = if spec.backgroundTransparency == nil then nil else ctx.types.Color3.new(0, 0, 0),
				Selectable = false,
				ZIndex = stackZ,
			},
			Host.TextButton "DismissTarget" {
				BorderSizePixel = 0,
				Size = D2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Active = true,
				Text = "",
				AutoButtonColor = false,
				Selectable = false,
				Interactable = true,
				ZIndex = stackZ,
				Activated = function(input: InputObject?)
					if
						input
						and input.UserInputType
						and input.UserInputType ~= E.UserInputType.MouseButton1
						and input.UserInputType ~= E.UserInputType.Touch
					then
						return
					end
					if root and not ctx.available(root) then
						return
					end
					if input and input.Position and near(V2.new(input.Position.X, input.Position.Y)) then
						return
					end
					if ctx.read(spec.outsideDismiss) ~= false and ctx.read(spec.canDismiss) ~= false then
						if spec.onOutside then
							spec.onOutside()
						else
							back()
						end
					end
				end,
			},
			panel,
		}
		if exiting then
			props.Interactable = function(use: ComposeTypes.Use)
				return not use(exiting)
			end
		end
		root = Host.Frame(props)
		glass.hold(ctx, root)
		local catcher = root:FindFirstChild("Scrim")
		if spec.backgroundTransparency == nil and catcher then
			catcher:AddTag("facet-scrim")
			if shown then
				kit.attach(catcher, {
					Compose.show(function(use: ComposeTypes.Use): boolean
						return shown(use) < 1
					end, function()
						return Host.UIGradient "ScrimFade" {
							Transparency = function(use: ComposeTypes.Use)
								return ctx.types.NumberSequence.new(1 - shown(use))
							end,
						}
					end),
				})
			end
		end
		if catcher and catcher:IsA("GuiObject") and gui then
			local service: GuiService = gui
			local band = ctx.observe.TopbarInset(service)
			local parent = ctx.observe.Parent(root)
			local bounds = ctx.observe.AbsoluteSize(root)
			local unit = ctx.layoutUnit(root)
			local expansion = Compose.cell({ near = V2.zero, far = V2.zero, scale = 1 })
			Compose.watch(function(use: ComposeTypes.Use)
				use(band)
				use(parent)
				use(bounds)
				local scale = math.max(use(unit), 0.001)
				local screen = root:FindFirstAncestorWhichIsA("ScreenGui")
				local near, far = V2.zero, V2.zero
				if screen then
					near, far = glass.bands(ctx, service, screen)
				end
				local prior = expansion:peek()
				if prior.near ~= near or prior.far ~= far or prior.scale ~= scale then
					expansion:set({ near = near, far = far, scale = scale })
				end
			end)
			runtime.decorate(catcher, {
				Position = function(use: ComposeTypes.Use): UDim2
					local value = use(expansion)
					return D2.fromOffset(-value.near.X / value.scale, -value.near.Y / value.scale)
				end,
				Size = function(use: ComposeTypes.Use): UDim2
					local value = use(expansion)
					return D2.new(
						1,
						(value.near.X + value.far.X) / value.scale,
						1,
						(value.near.Y + value.far.Y) / value.scale
					)
				end,
			})
		end
		local function returnable(target: GuiObject?): boolean
			return target ~= nil and target.Parent ~= nil and not within(target, root)
		end
		local released = false
		local heldTouch: (() -> ())? = nil
		local function holdTouch()
			if heldTouch == nil then
				heldTouch = gameplayHold.hold(ctx, gui, spec.keepsGameplay ~= true)
			end
		end
		local function releaseTouch()
			local release = heldTouch
			heldTouch = nil
			if release then
				release()
			end
		end
		local function entryTarget(): GuiObject?
			local chosen = if spec.entry then spec.entry() else nil
			if chosen and displayed(chosen) then
				return chosen
			end
			local initial = spec.initialFocus
			return if initial then firstSelectable(panel, initial) or firstSelectable(panel) else firstSelectable(panel)
		end
		local provisional = Compose.cell<<GuiObject?>>(nil)
		local function settleEntry(target: GuiObject?)
			local chosen = if spec.entry and target then spec.entry() else nil
			provisional:set(if spec.entry and target and chosen ~= target then target else nil)
		end
		local landed = false
		local owned = false
		local lastSelection: Instance? = nil
		local function reclaimable(selected: Instance?): boolean
			if selected == nil or selected.Parent == nil or within(selected, root) then
				return true
			end
			if not owned or selected == previous then
				return false
			end
			for _, scope in ctx.modalScopes:peek() do
				if scope ~= root and within(selected, scope) then
					return false
				end
			end
			return true
		end
		local function claim()
			local modals = table.clone(ctx.modalScopes:peek())
			table.insert(modals, root)
			ctx.modalScopes:set(modals)
			released = false
			holdTouch()
		end
		claim()
		local function release()
			if released then
				return
			end
			released = true
			releaseTouch()
			local remaining = {}
			for _, modal in ctx.modalScopes:peek() do
				if modal ~= root then
					table.insert(remaining, modal)
				end
			end
			ctx.modalScopes:set(remaining)
			local requested = if #remaining == 0 then ctx.modalReturn.target else nil
			if #remaining == 0 then
				ctx.modalReturn.target = nil
			end
			if gui then
				local selected = ctx.selection.get()
				if reclaimable(selected) then
					local target = if returnable(previous)
						then previous
						elseif returnable(requested) then requested
						else nil
					if
						target == nil
						and selected
						and selected.Parent
						and not within(selected, root)
						and ctx.available(selected)
					then
						return
					end
					if not pcall(function()
						ctx.selection.set(target)
					end) then
						ctx.selection.set(nil)
					end
				end
			end
		end
		Compose.cleanup(release)
		if exiting then
			Compose.watch(function(use: ComposeTypes.Use)
				if use(exiting) then
					release()
				elseif released then
					local selected = if gui then ctx.selection.get() else nil
					if selected and not within(selected, root) then
						previous = selected
					end
					claim()
					landed = false
					owned = false
					if gui and selected then
						local target = entryTarget()
						ctx.selection.set(target)
						settleEntry(target)
					end
				end
			end)
		end
		ctx.action(root, "ModalBack", { E.KeyCode.Escape, E.KeyCode.ButtonB }, true, function()
			if not pageBack.take(ctx, root) then
				back()
			end
		end, { priority = spec.priority or 2000 })
		if gui and spec.entry then
			entryUpgrade(ctx, {
				gui = gui,
				panel = panel,
				held = provisional,
				entry = spec.entry,
				displayed = displayed,
				ready = function(use: ComposeTypes.Use): boolean
					local scopes = use(ctx.modalScopes)
					return scopes[#scopes] == root
						and not (exiting and use(exiting))
						and use(ctx.observe.Interactable(root))
						and use(ctx.observe.Interactable(panel))
				end,
			})
		end
		if gui then
			if kit.input then
				runtime.connect(kit.input, "LastInputTypeChanged", function(value: Enum.UserInputType)
					if
						value == E.UserInputType.MouseMovement
						or value == E.UserInputType.MouseButton1
						or value == E.UserInputType.Touch
					then
						if within(ctx.selection.get(), root) then
							lastSelection = nil
							ctx.selection.set(nil)
						end
					end
				end)
			end
			local mounted = ctx.observe.Parent(root)
			local ancestry = Compose.cell(0)
			local contents = Compose.cell(0)
			Compose.watch(function(use: ComposeTypes.Use)
				for _, portal in use(ctx.modalPortals) do
					runtime.connect(portal.anchor, "AncestryChanged", function()
						ancestry:set(ancestry:peek() + 1)
					end)
				end
			end)
			runtime.connect(root, "AncestryChanged", function()
				ancestry:set(ancestry:peek() + 1)
			end)
			runtime.connect(panel, "DescendantAdded", function()
				contents:set(contents:peek() + 1)
			end)
			local rootInteractive = ctx.observe.Interactable(root)
			local rootVisible = ctx.observe.Visible(root)
			local panelInteractive = ctx.observe.Interactable(panel)
			Compose.watch(function(use: ComposeTypes.Use)
				local scopes = use(ctx.modalScopes)
				if scopes[#scopes] ~= root then
					return
				end
				local current = ctx.selection.get()
				if not use(rootInteractive) or not use(panelInteractive) then
					if reclaimable(current) then
						ctx.selection.set(if returnable(previous) then previous else nil)
					end
				elseif
					focusIn(use)
					and use(mounted)
					and use(rootVisible)
					and use(ancestry) >= 0
					and not (exiting and use(exiting))
					and not (current and ctx.withinModal(current, use))
				then
					local target = entryTarget()
					if target and displayed(target) then
						pcall(function()
							ctx.selection.set(target)
						end)
						settleEntry(target)
					end
				end
			end)
			local selection = ctx.selection.observe()
			Compose.watch(function(use: ComposeTypes.Use)
				local scopes = use(ctx.modalScopes)
				if scopes[#scopes] ~= root then
					return
				end
				local selected = use(selection)
				use(ancestry)
				use(contents)
				local usable = true
				local at: Instance? = if selected and not within(selected, root) then nil else selected or lastSelection
				while at and at ~= root do
					if at:IsA("GuiObject") then
						local visible = use(ctx.observe.Visible(at))
						local interactable = use(ctx.observe.Interactable(at))
						usable = usable and visible and interactable
					end
					at = use(ctx.observe.Parent(at))
				end
				if selected and ctx.withinModal(selected, use) then
					local replaced = lastSelection ~= nil and lastSelection ~= selected and not displayed(lastSelection)
					landed = true
					owned = true
					lastSelection = selected
					if
						replaced
						and use(rootInteractive)
						and use(panelInteractive)
						and not (exiting and use(exiting))
						and focusIn(use)
					then
						settleEntry(selected)
					end
					if
						not usable
						and use(rootInteractive)
						and use(panelInteractive)
						and not (exiting and use(exiting))
					then
						ctx.selection.set(if focusIn(use) then entryTarget() else nil)
					end
					return
				end
				if selected and not ctx.withinModal(selected, use) then
					local background = true
					for _, scope in scopes do
						background = background and not within(selected, scope)
					end
					if background then
						ctx.modalReturn.target = selected
					end
					ctx.selection.set(nil)
				end
				local lost = if selected
					then not displayed(selected)
					else lastSelection ~= nil and not displayed(lastSelection)
				if
					selected ~= nil
					and use(mounted)
					and use(rootVisible)
					and not (exiting and use(exiting))
					and not focusIn(use)
				then
					ctx.selection.set(nil)
					return
				end
				if not released and not (exiting and exiting:peek()) and root.Interactable and panel.Interactable then
					owned = false
				end
				if
					(landed and not lost and selected == nil)
					or not use(mounted)
					or not use(rootVisible)
					or (exiting and use(exiting))
					or not use(rootInteractive)
					or not use(panelInteractive)
					or not focusIn(use)
				then
					return
				end
				local target = entryTarget()
				local size = if target then use(ctx.observe.AbsoluteSize(target)) else V2.zero
				if target and size.X > 0 and size.Y > 0 and displayed(target) then
					pcall(function()
						ctx.selection.set(target)
					end)
					settleEntry(target)
				end
			end)
		end
		return root
	end
	return modal
end
