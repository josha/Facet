--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local Content = require("./content_types")
local ContentProps = require("./content_props")
local ControlTypes = require("./control_types")
local InputProps = require("./input_props")
local outsidePress = require("./outside_press")

type Readable = ComposeTypes.ReadOnlyValue<boolean>
type Test = (ComposeTypes.Use) -> boolean
export type Shared = {
	spec: ContentProps.CardSpec,
	fades: boolean,
	media: boolean,
	enabled: (ComposeTypes.Use?) -> boolean,
	revealed: Readable,
	reduced: (ComposeTypes.Use?) -> boolean,
	trailing: ComposeTypes.Value<number>,
	natural: ComposeTypes.Value<number>,
	entered: ComposeTypes.Value<boolean>,
	menuOpen: ComposeTypes.Value<boolean>,
	states: ComposeTypes.Value<{ Readable }>,
	plated: (GuiObject, boolean) -> (),
	within: (Instance?, Instance) -> boolean,
}
export type Actions = {
	enter: () -> boolean,
	leave: () -> (),
	content: (inline: Test, inFlow: Test) -> ComposeTypes.Directive,
	wire: (card: Frame) -> (),
}

return function(ctx: Types.Context, UI: ControlTypes.Controls, shared: Shared): Actions
	local Host, Compose, read, runtime = ctx.Host, ctx.Compose, ctx.read, ctx.runtime
	local E, D2, D = ctx.types.Enum, ctx.types.UDim2, ctx.types.UDim
	local spec, media, enabled, revealed = shared.spec, shared.media, shared.enabled, shared.revealed
	local reduced, trailing, natural = shared.reduced, shared.trailing, shared.natural
	local entered, menuOpen, actionStates = shared.entered, shared.menuOpen, shared.states
	local plated, within = shared.plated, shared.within
	local primary, reveal = spec.primaryAction, spec.reveal or "automatic"
	local menu: Content.CardMenu? = spec.menu
	local gui, input = ctx.config.services.GuiService, ctx.config.services.UserInputService
	local selected = if gui then ctx.selection.observe() else nil
	local root: Frame? = nil
	local primaryButton: GuiObject?
	local moreTrigger: GuiObject?
	local function spaceS(use: ComposeTypes.Use): UDim
		return D.new(0, ctx.metric("space.s", use))
	end
	local fade = if shared.fades
		then runtime.tween(function(use: ComposeTypes.Use)
			return if use(revealed) then 1 else 0
		end, { seconds = ctx.metric("motion.durations.cardFade") })
		else nil
	local function holding(button: GuiObject): ComposeTypes.ReadOnlyValue<boolean>
		local down = Compose.cell(false)
		local state = ctx.observe.GuiState(button)
		local function pointer(input: InputObject): boolean
			return input.UserInputType == E.UserInputType.MouseButton1 or input.UserInputType == E.UserInputType.Touch
		end
		runtime.connect(button, "InputBegan", function(input: InputObject)
			if pointer(input) then
				down:set(true)
			end
		end)
		runtime.connect(button, "InputEnded", function(input: InputObject)
			if pointer(input) then
				down:set(false)
			end
		end)
		return Compose.formula(function(use: ComposeTypes.Use): boolean
			return use(down) or use(state) == E.GuiState.Press
		end)
	end
	local function enterActions(): boolean
		local card = root
		if not enabled() or card == nil or card.Parent == nil then
			return false
		end
		local first = if primaryButton
				and primary
				and read(primary.enabled) ~= false
				and read(primary.busy) ~= true
			then primaryButton
			else moreTrigger
		if first == nil then
			return false
		end
		entered:set(true)
		if gui then
			ctx.selection.set(first)
		end
		return true
	end
	local function leaveActions()
		if not entered:peek() then
			return
		end
		entered:set(false)
		local card = root
		if gui and card and within(ctx.selection.get(), card) then
			local target = if spec.browseTarget then spec.browseTarget() else nil
			if target and target.Parent then
				ctx.selection.set(target)
			elseif card.Parent then
				local body = card:FindFirstChild("Body")
				if body and body:IsA("GuiObject") and body.Selectable then
					ctx.selection.set(body)
				end
			end
		end
	end
	local actionEnabled = function(use: ComposeTypes.Use?): boolean
		return enabled(use) and ctx.readSource(revealed, use)
	end
	local function tuck(use: ComposeTypes.Use): number
		return 2 * ctx.metric("radii.panel", use)
	end
	local function actionRow(place: "flow" | "overlay" | "inline"): Frame
		local flowing, beside = place == "flow", place == "inline"
		local rowChildren: { Types.Child } = {}
		local states: { ComposeTypes.ReadOnlyValue<boolean> } = {}
		if primary then
			local action = primary
			local buttonProps: InputProps.ButtonPropsInput = {
				Name = "Primary",
				LayoutOrder = 1,
				label = action.label,
				icon = action.icon,
				appearance = "emphasis",
				busy = action.busy,
				enabled = function(use: ComposeTypes.Use): boolean
					return enabled(use) and read(action.enabled, use) ~= false
				end,
				onActivate = function()
					if actionEnabled() then
						action.onActivate()
					end
				end,
				if beside then nil else Host.UIFlexItem { FlexMode = E.UIFlexMode.Fill },
			}
			local button = UI.Button(buttonProps)
			primaryButton = button
			table.insert(states, holding(button))
			table.insert(rowChildren, button)
		end
		if menu then
			local more = UI.Menu {
				Name = "More",
				LayoutOrder = 2,
				trigger = UI.Button { label = "", name = menu.label or "More", icon = "more", enabled = enabled },
				items = menu.items,
				isPresented = menuOpen,
				enabled = enabled,
			}
			moreTrigger = more
			table.insert(states, holding(more))
			table.insert(rowChildren, more)
		end
		actionStates:set(states)
		Compose.cleanup(function()
			primaryButton, moreTrigger = nil, nil
			actionStates:set({})
		end)
		local function selectionBehavior(use: ComposeTypes.Use): Enum.SelectionBehavior
			return if use(entered) then E.SelectionBehavior.Stop else E.SelectionBehavior.Escape
		end
		local rowProps: Types.FrameProps = {
			Name = "Row",
			BackgroundTransparency = 1,
			Size = if beside then D2.new() else D2.fromScale(1, 0),
			AutomaticSize = if beside then E.AutomaticSize.XY else E.AutomaticSize.Y,
			SelectionGroup = true,
			SelectionBehaviorUp = selectionBehavior,
			SelectionBehaviorDown = selectionBehavior,
			SelectionBehaviorLeft = selectionBehavior,
			SelectionBehaviorRight = selectionBehavior,
			Host.UIListLayout {
				FillDirection = E.FillDirection.Horizontal,
				SortOrder = E.SortOrder.LayoutOrder,
				VerticalAlignment = E.VerticalAlignment.Center,
				Wraps = not beside,
				Padding = spaceS,
			},
		}
		for _, child in rowChildren do
			rowProps[#rowProps + 1] = child
		end
		rowProps.ZIndex = 2
		if reveal == "automatic" then
			rowProps[#rowProps + 1] = Host.UIPadding {
				PaddingLeft = spaceS,
				PaddingRight = spaceS,
				PaddingTop = function(use: ComposeTypes.Use): UDim
					return D.new(0, ctx.metric("space.s", use) + tuck(use))
				end,
				PaddingBottom = spaceS,
			}
		end
		local row = Host.Frame(rowProps)
		if beside then
			local held = Host.Frame {
				Name = "Reveal",
				AnchorPoint = ctx.types.Vector2.new(1, 0.5),
				Position = function(use: ComposeTypes.Use): UDim2
					return D2.new(1, -ctx.metric("space.s", use), 0.5, 0)
				end,
				ZIndex = 2,
				BackgroundTransparency = 1,
				Size = D2.new(),
				AutomaticSize = E.AutomaticSize.XY,
				Interactable = revealed,
				row,
			}
			local size = ctx.layoutSize(held)
			Compose.watch(function(use: ComposeTypes.Use)
				local wide = use(size).X
				if wide > 0 then
					natural:set(wide)
					trailing:set(wide + ctx.metric("space.s", use))
				end
			end)
			Compose.cleanup(function()
				trailing:set(0)
			end)
			return held
		end
		local plateLayer = ctx.styled(
			Host.Frame {
				Name = "Plate",
				Size = D2.fromScale(1, 1),
				Visible = reveal == "automatic",
			},
			"panel"
		)
		plateLayer:AddTag("facet-card-part")
		if media then
			plated(plateLayer, false)
		end
		if flowing then
			plateLayer:AddTag("facet-card-inflow")
		end
		return ctx.fade {
			Name = "Reveal",
			LayoutOrder = 2,
			AnchorPoint = ctx.types.Vector2.new(0, if flowing then 0 else 1),
			Position = D2.fromScale(0, if flowing then 0 else 1),
			ZIndex = if flowing then 0 else 2,
			BackgroundTransparency = 1,
			Size = D2.fromScale(1, 0),
			AutomaticSize = E.AutomaticSize.Y,
			Interactable = revealed,
			GroupTransparency = function(use: ComposeTypes.Use): number
				if reduced(use) then
					return if use(revealed) then 0 else 1
				end
				return if fade then 1 - use(fade) else 0
			end,
			plateLayer,
			row,
		}
	end
	local function content(inline: Test, inFlow: Test): ComposeTypes.Directive
		return Compose.switch(function(use: ComposeTypes.Use): string
			return if inline(use) then "inline" elseif inFlow(use) then "flow" else "overlay"
		end, {
			inline = function()
				return Host.Folder "ActionBeside" { actionRow("inline") }
			end,
			flow = function()
				return actionRow("flow")
			end,
			overlay = function()
				return Host.Folder "ActionOverlay" { actionRow("overlay") }
			end,
		})
	end
	local function wire(card: Frame)
		root = card
		Compose.watch(function(use: ComposeTypes.Use)
			if not enabled(use) and entered:peek() then
				leaveActions()
			end
		end)
		local source = selected
		if source then
			Compose.watch(function(use: ComposeTypes.Use)
				local node = use(source)
				if entered:peek() and not menuOpen:peek() and node ~= nil and not within(node, card) then
					entered:set(false)
				end
			end)
		end
		ctx.action(card, "CardCancel", { E.KeyCode.Escape, E.KeyCode.ButtonB }, function(use: ComposeTypes.Use)
			return use(entered) and not use(menuOpen)
		end, leaveActions, { priority = 1500 })
		if input then
			Compose.cleanup(
				outsidePress.observe(ctx, function(event: InputObject, _processed: boolean, phase: "Begin" | "End")
					if phase ~= "Begin" or not entered:peek() or menuOpen:peek() then
						return
					end
					if
						event.UserInputType ~= E.UserInputType.MouseButton1
						and event.UserInputType ~= E.UserInputType.Touch
					then
						return
					end
					local at, size, point = card.AbsolutePosition, card.AbsoluteSize, event.Position
					if point.X < at.X or point.Y < at.Y or point.X > at.X + size.X or point.Y > at.Y + size.Y then
						leaveActions()
					end
				end)
			)
		end
		Compose.cleanup(function()
			if entered:peek() and gui and within(ctx.selection.get(), card) then
				entered:set(false)
				local target = if spec.browseTarget then spec.browseTarget() else nil
				ctx.selection.set(if target and target.Parent and not within(target, card) then target else nil)
			end
		end)
	end
	return { enter = enterActions, leave = leaveActions, content = content, wire = wire }
end
