--!strict
--!native
local sizeLimits = require("./size_limits")
local feedbackPaint = require("./feedback_paint")
local richText = require("./rich_text")
local help = require("./help")
local activation = require("./activation")
local inputKit = require("./input_kit")
local buttonContent = require("./input_button_content")
local buttonDress = require("./input_button_dress")
local buttonShape = require("./input_button_shape")
local buttonKeyboard = require("./input_button_keyboard")
local buttonOptions = require("./input_button_options")
local buttonState = require("./input_button_state")
local buttonText = require("./input_button_text")
local Shared = require("./types")
local ThemeTypes = require("./theme_types")
local ControlTypes = require("./control_types")
local InputProps = require("./input_props")
local ComposeTypes = require("../vendor/compose/src/core")

type Hold = { held: boolean, repeated: boolean }
local IDLE: Hold = { held = false, repeated = false }

return function(ctx: Shared.Context, UI: ControlTypes.Controls, kit: inputKit.Kit): ()
	local runtime, Host, Compose = ctx.runtime, ctx.Host, ctx.Compose
	local read = ctx.read
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local dynamic, enabled = kit.dynamic, kit.enabled
	local limits = sizeLimits(ctx)
	local dialogOrder = 0
	local options = buttonOptions(ctx, kit.typeRoles)
	local validate = options.validate
	local captions = buttonText(ctx, kit, options.validTextSize)
	local applyState = buttonState(ctx, kit)
	local keyboard = buttonKeyboard(ctx)
	local shapes = buttonShape(ctx, kit)
	local dress = buttonDress(ctx, kit)
	local attachKeyboard, captioned = keyboard.attach, captions.captioned
	local function createConstraint(): UISizeConstraint
		return runtime.host.render.createNode("UISizeConstraint") :: UISizeConstraint
	end
	local lastHeight: number?, lastSize: UDim2?
	local function heightSize(rung: Shared.Input<Shared.ControlSize?>?, use: ComposeTypes.Use?): UDim2
		local height = ctx.controlSize(rung, "height", use)
		if height ~= lastHeight then
			lastHeight, lastSize = height, D2.fromOffset(0, height)
		end
		return assert(lastSize)
	end

	local function busyDot(index: number, transparency: (ComposeTypes.Use) -> number): Frame
		return ctx.styled(
			Host.Frame(`Dot{index}`)({
				Size = D2.fromOffset(4, 4),
				Position = D2.fromOffset((index - 1) * 6, 7),
				BorderSizePixel = 0,
				BackgroundTransparency = transparency,
				ctx.corner(2),
			}),
			"fill"
		)
	end
	UI.Button = ctx.construct("Button", function(spec: InputProps.ButtonProps): TextButton
		validate(spec)
		local onActivate = spec.onActivate
		local enabledLive = dynamic(spec.enabled) or dynamic(spec.disabled) or dynamic(spec.busy)
		local enabledSource: ComposeTypes.ReadOnlyValue<boolean>? = if enabledLive
			then Compose.formula(function(use: ComposeTypes.Use): boolean
				return enabled(spec, use)
			end)
			else nil
		local enabledFixed = if enabledLive then true else enabled(spec)
		local function isEnabled(use: ComposeTypes.Use?): boolean
			local source = enabledSource
			if source == nil then
				return enabledFixed
			end
			return if use then use(source) else source:peek()
		end
		local hinted = spec.shortcutHint
		local shortcutInfo = options.normalizeShortcut(spec.shortcut)
		local autoShortcutHint = shortcutInfo ~= nil
			and shortcutInfo.showHint
			and (shortcutInfo.key ~= nil or shortcutInfo.gamepad ~= nil)
			and hinted == nil
			and spec.underline == nil
		local underline = spec.underline
		local pop = if spec.pop then require("./input_button_press").pop(ctx) else nil

		local node: TextButton
		local iconState: ComposeTypes.Value<ThemeTypes.SkinState>?
		local icon, trailingIcon = spec.icon or (spec.row and spec.row.icon), spec.trailingIcon
		if
			(icon ~= nil or trailingIcon ~= nil)
			and (
				ctx.iconVaries(icon)
				or ctx.iconVaries(trailingIcon)
				or (spec.row ~= nil and spec.onActivate ~= nil and ctx.iconVaries("chevron.trailing"))
			)
		then
			local initial: ThemeTypes.SkinState = "default"
			iconState = Compose.cell(initial)
		end
		local repeatable = spec.repeatDelay ~= nil or spec.repeatInterval ~= nil
		local hold: Hold = if repeatable
				or spec.onPointerDown
				or spec.onPointerUp
				or spec.onPointerCancel
			then { held = false, repeated = false }
			else IDLE
		local repeatDelay, repeatInterval =
			spec.repeatDelay or kit.repeatDelay, spec.repeatInterval or kit.repeatInterval
		assert(
			repeatDelay > 0 and repeatDelay < math.huge and repeatInterval > 0 and repeatInterval < math.huge,
			"Facet.Button: repeat timings must be finite and positive"
		)
		local function activate(input: InputObject?, clicks: number?)
			local pressed: Instance? = node
			if
				activation.consumed(input)
				or (pressed and (help.consume(pressed) or activation.intercepted(pressed, input)))
			then
				return
			end
			local route = if node then ctx.shiftActivation(node, input) else nil
			local live = isEnabled()
			local open = live and node and ctx.available(node)
			if route and open then
				route()
				return
			end
			if open and onActivate then
				if pop and not hold.held then
					pop.play()
				end
				onActivate(input, clicks)
				open = ctx.available(node)
			end
			if open then
				activation.notify(node, input, clicks)
			end
		end
		local function activateShortcut()
			activate(nil, nil)
		end
		local rich = spec.icon ~= nil
			or spec.glyph ~= nil
			or spec.trailingIcon ~= nil
			or spec.image ~= nil
			or spec.row ~= nil
			or spec.subtitle ~= nil
			or spec.hint ~= nil
			or hinted ~= nil
			or autoShortcutHint
		assert(
			underline == nil or (not rich and spec.compactLabel == nil and spec.shape ~= "circle"),
			"Facet.Button: underline belongs to a text button with no icon, image, row or compactLabel"
		)
		local enabledProperty: Shared.Input<boolean> = if enabledSource then enabledSource else enabledFixed
		local function controlSize(use)
			return heightSize(spec.controlSize, use)
		end
		local defaults: Shared.TextButtonProps = {
			Text = if rich then "" else spec.label or "",
			Size = if dynamic(ctx.config.theme) or dynamic(spec.controlSize) then controlSize else controlSize(),
			AutomaticSize = E.AutomaticSize.XY,
			AutoButtonColor = false,
		}
		local bare = spec.appearance == "bare"
		if bare then
			defaults.Size = D2.new()
			defaults.BackgroundTransparency = 1
		end
		local bounded = shapes.bound(spec, defaults, rich)
		if enabledProperty ~= true then
			defaults.Selectable = enabledProperty
			defaults.Interactable = enabledProperty
		end
		local p = ctx.props(spec, options.keys, defaults)
		local reserveBusyInset = spec.busy ~= nil
		if reserveBusyInset then
			for index = 1, #p do
				local child = p[index]
				if
					type(child) == "function"
					or (typeof(child) == "Instance" and (child:IsA("GuiObject") or child:IsA("Folder")))
				then
					reserveBusyInset = false
					break
				end
			end
		end
		local flex = limits.grow(spec.grow)
		if flex ~= nil then
			p[#p + 1] = flex
		end
		local thumb = spec.target == "thumb" and ctx.config.userInputService ~= nil
		local targetFloor: ((ComposeTypes.Use?) -> number)? = if thumb
			then ctx.thumbFloor(if UI.environment ~= nil
				then UI.environment().thumbTarget
				else Compose.formula(function(use: ComposeTypes.Use): number
					return ctx.metric("targetSizes.thumb", use)
				end))
			elseif ctx.config.userInputService ~= nil then ctx.touchFloor()
			else nil
		local effective = if targetFloor then ctx.effectiveInput() else nil
		local leadingArt = icon ~= nil or spec.glyph ~= nil
		local circled = spec.shape == "circle" and (spec.icon ~= nil or spec.glyph ~= nil)
		local hasText = kit.hasText
		local function worded(use: ComposeTypes.Use?): boolean
			if circled or bare then
				return false
			end
			local row = spec.row
			return hasText(spec.label, use)
				or hasText(spec.subtitle, use)
				or hasText(spec.hint, use)
				or (not rich and hasText(spec.Text, use))
				or (rich and not leadingArt and hasText(spec.name, use))
				or (
					row ~= nil
					and (
						hasText(row.title, use)
						or hasText(row.description, use)
						or (row.value ~= nil and row.value ~= "")
					)
				)
		end
		local function recharging(use: ComposeTypes.Use?): boolean
			local pending = spec.cooldown
			if pending == nil or read<<number>>(pending.remaining, use) <= 0 then
				return false
			end
			return (spec.charges == nil or read<<number>>(spec.charges, use) <= 0) and worded(use)
		end
		local function touching(use: ComposeTypes.Use?): boolean
			return effective ~= nil and effective(use) == "Touch"
		end
		local function plateFloor(use: ComposeTypes.Use?): number
			local floor = targetFloor
			if floor == nil or not ((thumb and touching(use)) or worded(use)) then
				return 0
			end
			return floor(use)
		end
		local function reachFloor(use: ComposeTypes.Use?): number
			local floor = targetFloor
			if floor == nil or thumb or not touching(use) or worded(use) then
				return 0
			end
			return floor(use)
		end
		local constrainedCaption = bounded
			and not dynamic(spec.AutomaticSize)
			and spec.label ~= nil
			and spec.label ~= ""
			and spec.shape ~= "circle"
			and (spec.AutomaticSize == nil or rich)
		local function targetWidth(minimum: number, use: ComposeTypes.Use?): number
			return if spec.target == "inline" then math.min(minimum, ctx.metric("targetSizes.inline", use)) else minimum
		end
		if constrainedCaption then
			p[#p + 1] = captions.floor(spec, plateFloor, targetWidth)
		end
		if not rich and p.TextTruncate == nil then
			local automatic = p.AutomaticSize
			local function truncate(use: ComposeTypes.Use?): Enum.TextTruncate
				local sizing = read(automatic, use)
				return if sizing == E.AutomaticSize.X or sizing == E.AutomaticSize.XY
					then E.TextTruncate.None
					else E.TextTruncate.AtEnd
			end
			p.TextTruncate = if dynamic(automatic) then truncate else truncate()
		end
		local engaged = if underline == "hover" then Compose.cell(false) else nil
		local fillsGlyph = false
		if underline ~= nil then
			p.RichText = true
			p.Text = function(use: ComposeTypes.Use): string
				local words = richText.escape(tostring(read(spec.label, use) or ""))
				return if underline == "always" or use(assert(engaged)) then `<u>{words}</u>` else words
			end
		end
		local function activated(input: InputObject, clicks: number)
			if not hold.repeated then
				activate(input, clicks)
			end
			if hold ~= IDLE then
				hold.repeated = false
			end
			if spec.Activated then
				spec.Activated(input, clicks)
			end
		end
		local press: (InputObject, number) -> () = if repeatable or spec.Activated then activated else activate
		p.Activated = press

		if spec.Size ~= nil or spec.shape == "circle" or spec.corners ~= nil then
			shapes.shape(spec, p)
		end
		local busyOverlay: ComposeTypes.Directive?
		if spec.busy ~= nil then
			local indicator = require("./input_button_busy")(ctx, spec, p, reserveBusyInset, function(): TextButton
				return node
			end, busyDot)
			if reserveBusyInset then
				p[#p + 1] = indicator
			else
				busyOverlay = indicator
			end
		end
		local inputHint: GuiObject? = nil
		local corner = spec.shape == "circle"
		if hinted ~= nil or autoShortcutHint then
			inputHint = require("./input_button_hint").build(
				ctx,
				UI,
				kit,
				spec,
				corner,
				shortcutInfo,
				options.normalizeShortcut
			)
		end
		local rowHint = if corner then nil else inputHint
		local markRow: ((GuiObject) -> ())? = nil
		if rich then
			fillsGlyph, markRow = buttonContent(ctx, kit, spec, p, iconState, bounded, captions.sized, rowHint)
		end
		local captionFits: ComposeTypes.Value<boolean>? = nil
		local tighten: (() -> ())? = nil
		local hapticSwitch = p.PressHapticEffect == nil and dynamic(spec.haptic)
		if p.PressHapticEffect == nil and not hapticSwitch then
			local effect = ctx.haptic(read(spec.haptic))
			if effect then
				p.PressHapticEffect = Compose.static(effect)
			end
		end
		node = ctx.styled(Host.TextButton(p), "button")
		if reserveBusyInset then
			node:AddTag("facet-busy-inset")
		elseif busyOverlay then
			runtime.mount(function()
				return Host.Folder "BusyOverlay" { busyOverlay }
			end, node)
		end
		if fillsGlyph then
			node:AddTag("facet-button-glyph")
		end
		if rich and spec.image ~= nil then
			node:AddTag("facet-button-media")
		end
		if markRow then
			markRow(node)
		end
		Compose.cleanup(activation.own(node, activate))
		if spec.caption ~= nil then
			dress.caption(node, spec)
		end
		if inputHint and corner then
			inputHint:AddTag("facet-button-outside")
			node.ClipsDescendants = false
			inputHint.Parent = node
		end
		if not rich then
			captions.sized(node, spec.textSize)
			if spec.shape ~= "circle" then
				tighten = captions.fit(node, spec.controlSize, function(): ComposeTypes.Value<boolean>?
					return captionFits
				end)
			end
		end
		if hapticSwitch then
			dress.haptic(node, spec)
		end
		if rich and (spec.subtitle ~= nil or spec.hint ~= nil or (spec.row ~= nil and spec.row.description ~= nil)) then
			dress.described(node, spec)
		end
		assert(spec.disclose == nil or type(spec.disclose) == "boolean", "Facet.Button: disclose must be a boolean")
		local fits: ComposeTypes.ReadOnlyValue<boolean>? = nil
		if spec.disclose then
			local title = node:FindFirstChild("Title", true)
			local textFits = ctx.observe.TextFits(if title and title:IsA("TextLabel") then title else node)
			fits = textFits
			help.attach(ctx, node, spec.label or "", {
				name = "Disclosure",
				gate = function(use: ComposeTypes.Use): boolean
					return not use(textFits)
				end,
			})
		end
		if spec.help ~= nil then
			help.attach(ctx, node, spec.help, if fits then { gate = fits } else nil)
		end
		local owner = assert(Compose.currentOwner(), "Facet.Button requires a Compose owner")
		attachKeyboard(node, owner, enabledLive, isEnabled, activateShortcut, engaged)
		if not rich and ctx.config.theme ~= nil then
			ctx.whenTheme("caption", captioned, function()
				local function needsCaption(use: ComposeTypes.Use?)
					return captioned(read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme, use))
				end
				local function ensureCaptionFits(): ComposeTypes.Value<boolean>
					local cell = captionFits
					if cell ~= nil then
						return cell
					end
					local created = Compose.cell(true)
					captionFits = created
					return created
				end
				runtime.mount(function()
					return captions.caption(node, needsCaption, ensureCaptionFits, tighten)
				end, node)
			end)
		end
		if spec.compactLabel then
			assert(not rich, "Facet.Button: compactLabel requires a text button")
			captions.compact(node, spec)
		end

		if ctx.config.theme ~= nil and not kit.unskinned[spec] then
			dress.skin(node, spec, isEnabled)
		end
		applyState(node, spec, iconState, isEnabled, recharging)
		local pressBegan: ((InputObject) -> ())? = nil
		local pressEnded: ((InputObject) -> ())? = nil
		local pressCancelled: (() -> ())? = nil
		if repeatable or spec.onPointerDown or spec.onPointerUp or spec.onPointerCancel then
			pressBegan, pressEnded, pressCancelled = require("./input_button_press").press(
				ctx,
				kit,
				node,
				spec,
				hold,
				repeatable,
				repeatDelay,
				repeatInterval,
				isEnabled,
				activateShortcut
			)
		end

		if shortcutInfo ~= nil or spec.dialogAction ~= nil then
			dialogOrder = require("./input_button_hint").bind(
				ctx,
				node,
				spec,
				shortcutInfo,
				dialogOrder,
				kit.noKey,
				keyboard.active(node, isEnabled),
				activateShortcut
			)
		end
		if targetFloor then
			local floorsMounted = false
			local function arm(active: boolean)
				if active and not floorsMounted then
					floorsMounted = true
					require("./input_button_floor")(
						ctx,
						createConstraint,
						owner,
						node,
						constrainedCaption,
						spec.busy ~= nil,
						enabledProperty,
						plateFloor,
						reachFloor,
						targetWidth,
						press,
						pressBegan,
						pressEnded,
						pressCancelled
					)
				end
			end
			local touchFloorActive = ctx.touchFloorActive()
			arm(touchFloorActive:peek())
			if not floorsMounted then
				Compose.owner.watchStatic(owner, touchFloorActive, arm)
			end
		end

		if pop then
			feedbackPaint(
				ctx,
				node,
				Host.UIScale "Pop" { Scale = pop.scale },
				{ Size = p.Size, AutomaticSize = p.AutomaticSize }
			)
		end
		if spec.cooldown ~= nil or spec.charges ~= nil then
			require("./input_button_cooldown")(ctx, UI, node, spec.cooldown, spec.charges, worded)
		end
		return node
	end)
end
