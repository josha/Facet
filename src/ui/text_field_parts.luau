--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local InputTypes = require("./input_types")
local Shared = require("./types")
local ControlTypes = require("./control_types")
local fieldChrome = require("./field_chrome")

type Spec = InputTypes.TextInputImplementationProps

return function(ctx: Shared.Context, UI: ControlTypes.Controls, chrome: fieldChrome.Chrome)
	local runtime, Host, Compose, read = ctx.runtime, ctx.Host, ctx.Compose, ctx.read
	local D2, V2, E = ctx.types.UDim2, ctx.types.Vector2, ctx.types.Enum
	local function attributes(node: Instance, values: Shared.Attributes)
		runtime.decorate(node, { Attributes = values })
	end
	local function messageOf(
		validationMessage: ComposeTypes.ReadOnlyValue<string>,
		textHeight: ComposeTypes.ReadOnlyValue<number>
	): TextLabel
		return ctx.styled(
			ctx.text({
				Name = "ValidationMessage",
				Text = validationMessage,
				Visible = function(use: ComposeTypes.Use)
					return use(validationMessage) ~= ""
				end,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				TextWrapped = true,
				Position = function(use: ComposeTypes.Use)
					return D2.fromOffset(0, use(textHeight) + 4)
				end,
			}),
			"validation"
		)
	end
	local function pulseOf(timeline: Shared.Playback, reduced: (ComposeTypes.Use?) -> boolean): UIScale
		return Host.UIScale "ValidationPulse" {
			Scale = function(use: ComposeTypes.Use)
				if reduced(use) then
					return 1
				end
				local phase = use(timeline.progress)
				return 1 - 0.03 * math.sin(math.pi * phase) * (1 - phase)
			end,
		}
	end
	local function bindEditing(
		node: TextBox,
		editing: ComposeTypes.Value<boolean>,
		cancel: () -> (),
		releaseFocus: () -> ()
	)
		ctx.action(node, "TextEditing", {
			E.KeyCode.Up,
			E.KeyCode.Down,
			E.KeyCode.Left,
			E.KeyCode.Right,
			E.KeyCode.DPadUp,
			E.KeyCode.DPadDown,
			E.KeyCode.DPadLeft,
			E.KeyCode.DPadRight,
		}, editing, function() end, { priority = 10000 })
		local _, editingContext = ctx.action(
			node,
			"Cancel",
			{ E.KeyCode.Escape, E.KeyCode.ButtonB },
			editing,
			cancel,
			{ priority = 10000 }
		)
		local nativeEditingAvailable = ctx.observe.Enabled(editingContext)
		Compose.watch(function(use: ComposeTypes.Use)
			if not use(nativeEditingAvailable) and editing:peek() then
				editing:set(false)
				releaseFocus()
			end
		end)
	end
	local function clearOf(
		control: string,
		spec: Spec,
		framed: boolean,
		editing: ComposeTypes.ReadOnlyValue<boolean>,
		editable: (ComposeTypes.Use?) -> boolean,
		textHeight: ComposeTypes.ReadOnlyValue<number>,
		touchFloor: (ComposeTypes.Use?) -> number,
		propose: (string) -> ()
	): GuiObject?
		local mode = spec.clearButtonMode
			or (if spec.clearButton or spec.presentation == "search" then "always" else "never")
		assert(
			table.find({ "always", "never", "whileEditing", "unlessEditing" }, mode),
			`Facet.{control}: invalid clearButtonMode`
		)
		return if mode ~= "never"
			then UI.Button "Clear" {
				name = "Clear",
				icon = "close",
				appearance = "utility",
				shape = "circle",
				Size = function(use: ComposeTypes.Use): UDim2
					local side = math.max(36, use(textHeight) + 12) - 8
					return D2.fromOffset(side, side)
				end,
				Host.UISizeConstraint "TouchFloor" {
					MinSize = function(use: ComposeTypes.Use): Vector2
						local floor = touchFloor(use)
						return V2.new(floor, floor)
					end,
				},
				AnchorPoint = if framed then nil else V2.new(1, 0.5),
				Position = if framed then nil else D2.fromScale(1, 0.5),
				LayoutOrder = if framed then 40 else nil,
				Visible = function(use: ComposeTypes.Use)
					return editable(use)
						and read<<string>>(spec.value, use) ~= ""
						and (
							mode == "always"
							or (mode == "whileEditing" and use(editing))
							or (mode == "unlessEditing" and not use(editing))
						)
				end,
				onActivate = function()
					propose("")
				end,
			}
			else nil
	end
	local function reveal(
		node: TextBox,
		root: GuiObject,
		editing: ComposeTypes.ReadOnlyValue<boolean>,
		shown: ComposeTypes.ReadOnlyValue<boolean>,
		keyboardPosition: ComposeTypes.ReadOnlyValue<Vector2>
	)
		local fieldPosition, fieldSize = ctx.observe.AbsolutePosition(node), ctx.observe.AbsoluteSize(node)
		Compose.watch(function(use: ComposeTypes.Use)
			if use(shown) ~= true or not use(editing) then
				return
			end
			use(fieldPosition)
			use(fieldSize)
			local page = node:FindFirstAncestorWhichIsA("ScrollingFrame")
			if page then
				use(ctx.observe.AbsoluteWindowSize(page))
			end
			local reveal = UI.scrollToVisible
			local prior = if page then page.CanvasPosition.Y else 0
			if reveal then
				reveal(root, nil, { animated = false })
			end
			local revealed = if page then page.CanvasPosition.Y - prior else 0
			local top = use(keyboardPosition).Y
			local extent = node.AbsoluteSize
			local overlap = node.AbsolutePosition.Y + extent.Y + 8 - top - revealed
			local scroll = UI.scrollTo
			if scroll and page and top > 0 and overlap > 0 then
				scroll(page, page.CanvasPosition + V2.new(0, overlap))
			end
		end)
	end
	local function measure(
		spec: Spec,
		node: TextBox,
		messageNode: TextLabel?,
		textHeight: ComposeTypes.Value<number>,
		messageHeight: ComposeTypes.Value<number>
	)
		local drawnBounds: ComposeTypes.ReadOnlyValue<Vector2>? = nil
		if spec.multiline == true then
			local shown = ctx.observe.Text(node)
			local measure = ctx.text({
				Name = "Measure",
				Text = function(use: ComposeTypes.Use): string
					local text = use(shown)
					return if string.sub(text, -1) == "\n" then text .. " " else text
				end,
				Size = D2.new(1, 0, 0, 100000),
				AutomaticSize = E.AutomaticSize.None,
				Visible = false,
				TextWrapped = true,
				TextTransparency = 1,
				TextXAlignment = E.TextXAlignment.Left,
				TextYAlignment = E.TextYAlignment.Top,
				FontFace = ctx.observeStyled.FontFace(node),
				TextSize = ctx.observeStyled.TextSize(node),
				LineHeight = ctx.observeStyled.LineHeight(node),
			})
			runtime.mount(function()
				return measure
			end, node)
			drawnBounds = ctx.observe.TextBounds(measure)
		elseif messageNode then
			drawnBounds = ctx.observe.TextBounds(node)
		end
		if drawnBounds then
			local bounds = drawnBounds
			local drawnHeight = Compose.formula(function(use: ComposeTypes.Use): number
				return use(bounds).Y
			end)
			local messageBounds = if messageNode then ctx.observe.TextBounds(messageNode) else nil
			Compose.watch(function(use: ComposeTypes.Use)
				textHeight:set(use(drawnHeight))
				if messageBounds then
					messageHeight:set(use(messageBounds).Y)
				end
			end)
		end
	end
	local function releaseOnTouchLoss(editing: ComposeTypes.ReadOnlyValue<boolean>, releaseFocus: () -> ())
		local inputService = ctx.config.services.UserInputService
		if inputService then
			local touchLive = ctx.observe.TouchEnabled(inputService)
			local keyboardLive = ctx.observe.KeyboardEnabled(inputService)
			local hadTouch = touchLive:peek() == true
			Compose.watch(function(use: ComposeTypes.Use)
				local touchNow = use(touchLive) == true
				local keyboardNow = use(keyboardLive) == true
				if hadTouch and not touchNow and not keyboardNow and editing:peek() then
					releaseFocus()
				end
				hadTouch = touchNow
			end)
		end
	end
	local function describe(
		spec: Spec,
		node: TextBox,
		invalid: ComposeTypes.ReadOnlyValue<boolean>,
		validationMessage: ComposeTypes.ReadOnlyValue<string>,
		readOnly: (ComposeTypes.Use?) -> boolean
	)
		attributes(node, {
			invalid = function(use: ComposeTypes.Use)
				return use(invalid) or read(spec.invalid, use) == true
			end,
			validationMessage = validationMessage,
			readOnly = readOnly,
		})
		if spec.label ~= nil or spec.presentation == "search" then
			attributes(node, {
				AccessibleLabel = function(use: ComposeTypes.Use): string
					if spec.label ~= nil then
						return chrome.labelText(spec, use)
					end
					local placeholder = read<<string?>>(spec.placeholder, use)
					return if placeholder ~= nil and placeholder ~= "" then placeholder else "Search"
				end,
			})
		end
	end
	return {
		messageOf = messageOf,
		pulseOf = pulseOf,
		bindEditing = bindEditing,
		clearOf = clearOf,
		reveal = reveal,
		measure = measure,
		releaseOnTouchLoss = releaseOnTouchLoss,
		describe = describe,
	}
end
