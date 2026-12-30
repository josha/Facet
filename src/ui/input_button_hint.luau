--!strict
local Shared = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local ControlTypes = require("./control_types")
local InputTypes = require("./input_types")
local InputProps = require("./input_props")
local inputKit = require("./input_kit")
local Options = require("./input_button_options")

local RIM = 0.5 + 0.5 * math.sqrt(0.5)
local SMALLER: { [string]: Shared.ControlSize } =
	{ large = "regular", regular = "compact", compact = "xsmall", xsmall = "xsmall" }

type Normalize = (InputTypes.Shortcut?) -> Options.Shortcut?

local function build(
	ctx: Shared.Context,
	UI: ControlTypes.Controls,
	kit: inputKit.Kit,
	spec: InputProps.ButtonProps,
	corner: boolean,
	shortcut: Options.Shortcut?,
	normalizeShortcut: Normalize
): GuiObject?
	local read, V2, D2 = ctx.read, ctx.types.Vector2, ctx.types.UDim2
	local function splitHint(raw: InputTypes.ShortcutHintValue): ({
		read key: InputTypes.ShortcutKey?,
		read gamepad: InputTypes.ShortcutKey?,
		read modifiers: { shift: boolean? }?,
	}?, (InputAction | ComposeTypes.Source<InputAction?>)?)
		if typeof(raw) == "table" then
			if raw.peek == nil then
				return if raw.key ~= nil or raw.gamepad ~= nil then raw else nil, nil
			end
			return nil, raw
		end
		if typeof(raw) == "function" then
			return nil, raw
		end
		if typeof(raw) == "EnumItem" then
			return normalizeShortcut(raw), nil
		end
		return nil, raw
	end
	local function cornerSize(use: ComposeTypes.Use): Shared.ControlSize
		return SMALLER[read<<Shared.ControlSize?>>(spec.controlSize, use) or "regular"]
	end
	local function buildAdaptiveHint(
		key: InputTypes.ShortcutKey?,
		gamepad: InputTypes.ShortcutKey?,
		modifiers: { shift: boolean? }?
	): GuiObject?
		if key ~= nil then
			return UI.ShortcutHint({
				Name = "ShortcutHint",
				key = key,
				gamepad = gamepad,
				modifiers = modifiers,
				cap = false,
				controlSize = if corner then cornerSize else spec.controlSize,
				AnchorPoint = if corner then V2.new(0.5, 0.5) else nil,
				Position = if corner then D2.fromScale(RIM, RIM) else nil,
				ZIndex = if corner then 2 else nil,
			})
		elseif gamepad ~= nil then
			return UI.ShortcutHint({
				Name = "ShortcutHint",
				gamepad = gamepad,
				modifiers = modifiers,
				cap = false,
				controlSize = if corner then cornerSize else spec.controlSize,
				AnchorPoint = if corner then V2.new(0.5, 0.5) else nil,
				Position = if corner then D2.fromScale(RIM, RIM) else nil,
				ZIndex = if corner then 2 else nil,
			})
		end
		return nil
	end
	local hinted = spec.shortcutHint
	if hinted == nil then
		return if shortcut then buildAdaptiveHint(shortcut.key, shortcut.gamepad, shortcut.modifiers) else nil
	end
	local inlineHint, actionSource = splitHint(hinted)
	if inlineHint ~= nil then
		return buildAdaptiveHint(inlineHint.key, inlineHint.gamepad, inlineHint.modifiers)
	else
		assert(
			actionSource ~= nil,
			"Facet.Button: shortcutHint must be a native InputAction, KeyCode, declarative hint, or a cell or function that gives an InputAction or nil"
		)
		local effective = ctx.effectiveInput()
		local facts = kit.actionFacts(
			actionSource,
			"Facet.Button: shortcutHint must be a native InputAction, KeyCode, declarative hint, or a cell or function that gives an InputAction or nil"
		)
		local live, binding = facts.enabled, facts.binding
		return UI.ShortcutHint({
			Name = "ShortcutHint",
			action = actionSource,
			cap = false,
			controlSize = if corner then cornerSize else spec.controlSize,
			AnchorPoint = if corner then V2.new(0.5, 0.5) else nil,
			Position = if corner then D2.fromScale(RIM, RIM) else nil,
			ZIndex = if corner then 2 else nil,
			Visible = function(use: ComposeTypes.Use): boolean
				if effective(use) == "Touch" or use(live) == false then
					return false
				end
				return if use(binding) then true else false
			end,
		})
	end
end

local function bind(
	ctx: Shared.Context,
	node: TextButton,
	spec: InputProps.ButtonProps,
	shortcutInfo: Options.Shortcut?,
	dialogOrder: number,
	noKey: Enum.KeyCode,
	shortcutActive: (ComposeTypes.Use) -> boolean,
	activateShortcut: () -> ()
): number
	local E = ctx.types.Enum
	local bindings: { Shared.InputBindingNativeProps } = {}
	if shortcutInfo ~= nil then
		if shortcutInfo.key ~= nil then
			local keyName = shortcutInfo.key.Name
			assert(
				keyName ~= "Escape" and keyName ~= "Tab",
				"Facet.Button: Escape and Tab retain native navigation ownership"
			)
			local modifiers: { shift: boolean? } = shortcutInfo.modifiers or {}
			local shifts: { Enum.KeyCode } = if modifiers.shift
				then { E.KeyCode.LeftShift, E.KeyCode.RightShift }
				else { noKey }
			for _, shift in shifts do
				bindings[#bindings + 1] = { KeyCode = shortcutInfo.key, PrimaryModifier = shift }
			end
		end
		if shortcutInfo.gamepad ~= nil then
			bindings[#bindings + 1] = { KeyCode = shortcutInfo.gamepad, PrimaryModifier = noKey }
		end
	end
	if spec.dialogAction then
		local key = if spec.dialogAction == "default" then E.KeyCode.Return else E.KeyCode.ButtonB
		local duplicate = false
		for _, binding in bindings do
			if binding.KeyCode == key and binding.PrimaryModifier == noKey then
				duplicate = true
			end
		end
		if not duplicate then
			bindings[#bindings + 1] = { KeyCode = key }
		end
	end
	if #bindings > 0 then
		local modified = shortcutInfo ~= nil and shortcutInfo.modifiers ~= nil and shortcutInfo.modifiers.shift == true
		local priority = if modified then 2001 else 2000
		if spec.dialogAction then
			dialogOrder += 1
			priority -= dialogOrder
		end
		ctx.action(node, "Shortcut", bindings, shortcutActive, activateShortcut, {
			priority = priority,
			sink = spec.dialogAction ~= nil or modified,
		})
	end
	return dialogOrder
end

return { build = build, bind = bind }
