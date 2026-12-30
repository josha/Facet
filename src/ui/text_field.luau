--!strict
local feedbackPaint = require("./feedback_paint")
local reducedMotion = require("./motion").reduced
local fieldChrome = require("./field_chrome")
local checks = require("./text_field_checks")
local frameOf = require("./text_field_frame")
local partsOf = require("./text_field_parts")
local textPress = require("./text_press")
local keyboardInset = require("./keyboard_inset")
local gameplayHold = require("./gameplay_hold")
local InputTypes = require("./input_types")
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local themeSupport = require("./theme_support")
local ControlTypes = require("./control_types")

type Spec = InputTypes.TextInputImplementationProps
local numberModule: typeof(require("./text_field_number"))? = nil

local ROOT_KEYS = { "Name", "Size", "Position", "AnchorPoint", "LayoutOrder", "Visible", "ZIndex" }

return function(ctx: Shared.Context, UI: ControlTypes.Controls): ()
	local runtime, Host, Compose = ctx.runtime, ctx.Host, ctx.Compose
	local read = ctx.read
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local chrome = fieldChrome(ctx)
	local frame, parts = frameOf(ctx, UI, chrome), partsOf(ctx, UI, chrome)
	local dynamic = ctx.live
	local function writable(source: unknown): boolean
		return type(source) == "table"
			and Compose.isValue(source)
			and type((source :: { [string]: unknown }).set) == "function"
	end
	local function attributes(node: Instance, values: Shared.Attributes)
		runtime.decorate(node, { Attributes = values })
	end
	local function build(control: string, spec: Spec): TextBox | Frame
		checks.check(ctx, control, spec, spec :: { [unknown]: unknown }, writable)
		local numeric = spec.presentation == "number"
		local invalidSource: ComposeTypes.ReadOnlyValue<boolean>? = spec.invalid
		chrome.check(control, spec)
		local lastPolicy: InputTypes.SelectOnFocus = "none"
		lastPolicy = checks.policyOf(control, read(spec.selectOnFocus))

		local framed = chrome.present(spec)
			or spec.presentation == "search"
			or spec.leading ~= nil
			or spec.trailing ~= nil
			or spec.prefix ~= nil
			or spec.suffix ~= nil
			or spec.stepButtons == true
			or spec.visibleLines ~= nil
		local enabled = function(use: ComposeTypes.Use?): boolean
			return read(spec.enabled, use) ~= false and read(spec.disabled, use) ~= true
		end
		local readOnly = function(use: ComposeTypes.Use?): boolean
			return read(spec.readOnly, use) == true
		end
		local editable = function(use: ComposeTypes.Use?): boolean
			return enabled(use) and not readOnly(use)
		end
		local editing = Compose.cell(false)
		local invalid = Compose.cell(false)
		local validationMessage = Compose.cell("")
		local mayReject = numeric or spec.invalid ~= nil
		local errorTimeline = if mayReject
			then runtime.timeline({ duration = ctx.metric("motion.durations.fieldReject"), autoplay = false })
			else nil
		local errorReduced = if errorTimeline then reducedMotion(ctx) else nil
		if errorTimeline then
			errorTimeline:seek(0.24)
		end
		local textHeight, messageHeight = Compose.cell(18), Compose.cell(0)
		local writing, disposed, snapshot = false, false, read<<string>>(spec.value)
		local node: TextBox
		local displayed = ""
		local fieldOwner = assert(Compose.currentOwner())
		local function updateValue(value: string): ()
			if read<<string>>(spec.value) == value then
				return
			end
			if spec.onChange then
				spec.onChange(value)
			else
				(spec.value :: ComposeTypes.Value<string>):set(value)
			end
		end
		local function setText(value: string): ()
			if displayed ~= value then
				writing = true
				displayed = value
				node.Text = value
				writing = false
			end
		end
		local function markInvalid(value: boolean, message: string?): ()
			invalid:set(value)
			validationMessage:set(if value then message or "Check this value." else "")
			if writable(invalidSource) then
				(invalidSource :: ComposeTypes.Value<boolean>):set(value)
			end
			if value and errorTimeline and errorReduced and not errorReduced() then
				errorTimeline:restart()
			end
		end
		local function normalize(text: string): string?
			local length = utf8.len(text)
			if length == nil then
				return nil
			end
			if spec.maxLength and length > spec.maxLength then
				text = string.sub(text, 1, (utf8.offset(text, spec.maxLength + 1) :: number) - 1)
			end
			local normalized = if spec.validate then spec.validate(text) else text
			if type(normalized) ~= "string" or utf8.len(normalized) == nil then
				return nil
			end
			return normalized
		end
		local function propose(text: string): ()
			if disposed or not editable() then
				setText(read<<string>>(spec.value))
				return
			end
			local accepted = normalize(text)
			if accepted == nil then
				setText(read<<string>>(spec.value))
				return
			end
			updateValue(accepted)
			setText(read<<string>>(spec.value))
		end
		local function releaseFocus()
			if node:IsFocused() then
				node:ReleaseFocus(false)
			end
		end
		local function cancel()
			if not editing:peek() then
				return
			end
			editing:set(false)
			updateValue(snapshot)
			setText(read<<string>>(spec.value))
			releaseFocus()
			if spec.onCancel then
				spec.onCancel()
			end
		end
		local onNumber = if numeric then spec.onCommit :: ((number, InputTypes.CommitReason) -> ())? else nil
		local numbers = if numeric then numberModule or require("./text_field_number") else nil
		if numbers then
			numberModule = numbers
		end
		local model = if numbers
			then numbers.create(
				ctx,
				spec,
				editing,
				enabled,
				editable,
				updateValue,
				setText,
				markInvalid,
				releaseFocus,
				onNumber
			)
			else nil
		local function commit(reason: InputTypes.TextCommitReason): ()
			if disposed or not editing:peek() then
				return
			end
			editing:set(false)
			if not enabled() or readOnly() then
				setText(read<<string>>(spec.value))
				return
			end
			if model then
				model.commit(reason)
				return
			end
			local value = read<<string>>(spec.value)
			local normalized = normalize(value)
			if disposed or not enabled() then
				return
			end
			if normalized == nil then
				markInvalid(true)
				return
			end
			value = normalized
			updateValue(value)
			if read<<string>>(spec.value) ~= value then
				setText(read<<string>>(spec.value))
				markInvalid(true)
				return
			end
			setText(value)
			if spec.onCommit then
				(spec.onCommit :: (string, InputTypes.TextCommitReason) -> ())(value, reason)
			end
		end

		local touchFloor = ctx.touchFloor()
		local nativeProps = ctx.props(spec, checks.KEYS, {
			Text = read<<string>>(spec.value),
			PlaceholderText = spec.placeholder or "",
			ClearTextOnFocus = false,
			MultiLine = spec.multiline == true,
			TextWrapped = spec.multiline == true,
			TextXAlignment = E.TextXAlignment.Left,
			TextYAlignment = if (mayReject and not framed) or spec.multiline == true
				then E.TextYAlignment.Top
				else E.TextYAlignment.Center,
			TextEditable = editable,
			Selectable = enabled,
			Interactable = enabled,
		})
		local rootProps: Shared.FrameProps = { Interactable = enabled }
		if framed then
			local source = nativeProps :: { [unknown]: unknown }
			local target = (rootProps :: unknown) :: { [string]: unknown }
			for _, key in ROOT_KEYS do
				target[key], source[key] = source[key], nil
			end
			local moved: { Instance } = {}
			for index = #source, 1, -1 do
				local child = source[index]
				local instanceLike = typeof(child) == "Instance"
					or (type(child) == "table" and (child :: { [string]: unknown }).IsA ~= nil)
				local node = if instanceLike then child :: Instance else nil
				if node and (node:IsA("UIFlexItem") or node:IsA("UISizeConstraint")) then
					table.insert(moved, 1, node)
					table.remove(source :: { unknown }, index)
				end
			end
			for _, child in moved do
				table.insert((rootProps :: unknown) :: { unknown }, child)
			end
			nativeProps.Name = "Field"
			nativeProps.BackgroundTransparency = 1
			nativeProps.Size = if spec.visibleLines
				then D2.new(1, 0, 0, 0)
				else function(use: ComposeTypes.Use)
					local minimum = checks.floorHeight(
						ctx,
						control,
						spec,
						use,
						if spec.multiline == true then 96 elseif spec.controlSize then 0 else 36
					)
					return D2.new(
						0,
						0,
						0,
						math.max(
							minimum,
							if spec.presentation == "search" then touchFloor(use) else 0,
							use(textHeight) + 12
						)
					)
				end
			nativeProps.AutomaticSize = if spec.visibleLines then E.AutomaticSize.Y else nil
		else
			nativeProps.Size = nativeProps.Size
				or function(use: ComposeTypes.Use)
					local message = if use(validationMessage) ~= "" then use(messageHeight) else 0
					local minimum =
						checks.floorHeight(ctx, control, spec, use, if spec.multiline == true then 96 else 44)
					return D2.new(1, 0, 0, math.max(minimum, use(textHeight) + message + 16))
				end
		end
		local attachEditing: (() -> ())?
		local disownInput: ((closing: InputObject?) -> ())? = nil
		local function disown(closing: InputObject?)
			local release = disownInput
			if release then
				disownInput = nil
				release(closing)
			end
		end
		nativeProps.Focused = function(...)
			if disownInput == nil then
				disownInput = gameplayHold.own(ctx, ctx.config.guiService)
			end
			if enabled() and not editing:peek() then
				snapshot = read<<string>>(spec.value)
				if model then
					model.snapshot = snapshot
				end
				editing:set(true)
				local attach = attachEditing
				if attach then
					attachEditing = nil
					attach()
				end
			end
			if spec.Focused then
				spec.Focused(...)
			end
		end
		nativeProps.FocusLost = function(enterPressed, input)
			disown(input)
			keyboardInset.capture(ctx, ctx.config.userInputService, node, input, fieldOwner)
			if model and model.scrubbing ~= nil then
				editing:set(false)
			elseif input and (input.KeyCode == E.KeyCode.Escape or input.KeyCode == E.KeyCode.ButtonB) then
				cancel()
			else
				commit(if enterPressed then "submit" else "focusLost")
			end
			if spec.FocusLost then
				spec.FocusLost(enterPressed, input)
			end
		end
		local padding = ctx.padding(if framed then 0 else 10, 6)
		nativeProps[#nativeProps + 1] = padding

		local messageNode: TextLabel?
		if mayReject and not framed then
			local message = parts.messageOf(validationMessage, textHeight)
			messageNode = message
			nativeProps[#nativeProps + 1] = message
		end
		local pulse = if errorTimeline and errorReduced then parts.pulseOf(errorTimeline, errorReduced) else nil
		local clear = parts.clearOf(control, spec, framed, editing, editable, textHeight, touchFloor, propose)
		if clear and not framed then
			nativeProps[#nativeProps + 1] = clear
		end
		node = ctx.styled(Host.TextBox(nativeProps), "text")
		if nativeProps.TextSize == nil then
			ctx.textRole(node, "body")
		end
		displayed = node.Text
		if not framed then
			ctx.styled(ctx.styled(node, "field"), "text-input")
		end
		local root: TextBox | Frame = node
		if framed then
			root = frame(
				control,
				spec,
				node,
				clear,
				validationMessage,
				enabled,
				editable,
				if model then model.stepBy else nil,
				rootProps
			)
		end
		local keyboard = ctx.config.userInputService
		if keyboard then
			local shown = ctx.observe.OnScreenKeyboardVisible(keyboard)
			local positionObserver = (ctx.observe :: unknown) :: {
				OnScreenKeyboardPosition: (UserInputService) -> ComposeTypes.Value<Vector2>,
			}
			local keyboardPosition = positionObserver.OnScreenKeyboardPosition(keyboard)
			parts.reveal(node, root, editing, shown, keyboardPosition)
		end

		parts.measure(spec, node, messageNode, textHeight, messageHeight)
		if mayReject then
			local wasInvalid = false
			Compose.watch(function(use: ComposeTypes.Use)
				local sourceInvalid = read(spec.invalid, use) == true
				if sourceInvalid and not wasInvalid and not invalid:peek() then
					markInvalid(true)
				end
				if not sourceInvalid and wasInvalid then
					markInvalid(false)
				end
				wasInvalid = sourceInvalid
				if assert(errorReduced)(use) then
					assert(errorTimeline):pause()
					assert(errorTimeline):seek(0.24)
				end
			end)
		end
		attachEditing = Compose.bindOwner(function()
			parts.bindEditing(node, editing, cancel, releaseFocus)
		end)
		parts.releaseOnTouchLoss(editing, releaseFocus)
		runtime.connect(node, "ReturnPressedFromOnScreenKeyboard", function()
			if spec.multiline ~= true then
				commit("submit")
				releaseFocus()
			end
		end)
		parts.describe(spec, node, invalid, validationMessage, readOnly)
		if spec.selectOnFocus ~= nil then
			attributes(node, {
				selectOnFocus = function(use: ComposeTypes.Use): string
					local ok, policy = pcall(checks.policyOf, control, read(spec.selectOnFocus, use))
					return if ok then policy else lastPolicy
				end,
			})
		end
		if spec.selectOnFocus ~= nil and dynamic(spec.selectOnFocus) then
			Compose.watch(function(use: ComposeTypes.Use)
				lastPolicy = checks.policyOf(control, read(spec.selectOnFocus, use))
			end)
		end
		Compose.cleanup(assert(runtime.host.observation).observeProperty(node, "Text", function()
			displayed = node.Text
			if not writing and editing:peek() then
				propose(displayed)
			end
		end))
		Compose.watch(function(use: ComposeTypes.Use)
			setText(read<<string>>(spec.value, use))
		end)
		Compose.watch(function(use: ComposeTypes.Use)
			themeSupport.setTag(ctx.runtime, node, "facet-disabled", not enabled(use))
			if not enabled(use) and editing:peek() then
				editing:set(false)
				releaseFocus()
			end
		end)

		local onScrub: textPress.Scrub? = nil
		if model and numbers and spec.scrub ~= nil then
			onScrub = numbers.scrub(ctx, spec, model, editing, editable, updateValue, setText, markInvalid, onNumber)
		end
		local input = ctx.config.services.UserInputService
		if input and (spec.selectOnFocus ~= nil or onScrub ~= nil) then
			Compose.cleanup(textPress({
				box = node,
				ctx = ctx,
				policy = function(): string?
					return lastPolicy
				end,
				disabled = function(): boolean
					return not enabled()
				end,
				onScrub = onScrub,
			}))
		end
		Compose.cleanup(function()
			keyboardInset.release(ctx, node)
			if model then
				model.endScrub()
				model.disposed = true
			end
			disposed = true
			disown()
		end)
		if not framed then
			ctx.skin(node, "field", {
				disabled = function(use: ComposeTypes.Use)
					return not enabled(use)
				end,
			})
		end
		if pulse then
			local geometry = if framed then rootProps else nativeProps
			feedbackPaint(ctx, root, pulse, { Size = geometry.Size, AutomaticSize = geometry.AutomaticSize })
		end
		return root
	end
	local textInput = ctx.construct("TextInput", function(spec: Spec): TextBox | Frame
		return build("TextInput", spec)
	end)
	UI.TextInput = textInput :: typeof(UI.TextInput)
	local numberInput = ctx.construct("NumberInput", function(spec: Spec): TextBox | Frame
		if spec.presentation ~= nil then
			error("Facet UI.NumberInput: NumberInput IS the number presentation; remove presentation", 0)
		end
		local number = table.clone(spec)
		number.presentation = "number"
		return build("NumberInput", number)
	end)
	UI.NumberInput = (numberInput :: unknown) :: typeof(UI.NumberInput)
end
