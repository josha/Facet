--!strict
local InputTypes = require("./input_types")
local InputProps = require("./input_props")
local Shared = require("./types")

export type Shortcut = {
	key: Enum.KeyCode?,
	gamepad: Enum.KeyCode?,
	modifiers: { shift: boolean? }?,
	showHint: boolean,
}

local KEYS = table.freeze({
	"grow",
	"cooldown",
	"charges",
	"haptic",
	"label",
	"compactLabel",
	"pop",
	"enabled",
	"disabled",
	"busy",
	"onActivate",
	"repeatDelay",
	"repeatInterval",
	"shortcut",
	"selected",
	"appearance",
	"help",
	"disclose",
	"controlSize",
	"corners",
	"role",
	"dialogAction",
	"icon",
	"glyph",
	"shortcutHint",
	"trailingIcon",
	"image",
	"imageAspectRatio",
	"imageFraming",
	"subtitle",
	"caption",
	"row",
	"name",
	"hint",
	"shape",
	"onPointerDown",
	"onPointerUp",
	"onPointerCancel",
	"textSize",
	"underline",
	"target",
})

return function(ctx: Shared.Context, typeRoles: { [string]: boolean })
	local E, read = ctx.types.Enum, ctx.read
	local function validTextSize(value: (string | number)?): boolean
		return value == nil
			or (type(value) == "string" and typeRoles[value] == true)
			or (type(value) == "number" and value > 0 and value < math.huge)
	end
	local function isGamepadKey(code: Enum.KeyCode): boolean
		local name = code.Name
		return string.find(name, "^Button") ~= nil
			or string.find(name, "^DPad") ~= nil
			or string.find(name, "^Thumbstick") ~= nil
	end
	local function resolveKeyCode(raw: InputTypes.ShortcutKey?): Enum.KeyCode?
		if raw == nil then
			return nil
		end
		if type(raw) == "string" then
			return if raw ~= "" then E.KeyCode:FromName(raw) else nil
		end
		return raw
	end
	local function normalizeShortcut(raw: InputTypes.Shortcut?): Shortcut?
		if raw == nil then
			return nil
		end
		if typeof(raw) == "EnumItem" then
			local resolved = E.KeyCode:FromName(raw.Name)
			if resolved then
				if isGamepadKey(resolved) then
					return { key = nil, gamepad = resolved, modifiers = nil, showHint = true }
				end
				return { key = resolved, gamepad = nil, modifiers = nil, showHint = true }
			end
			return nil
		end
		if typeof(raw) ~= "table" then
			return nil
		end
		local primaryRaw = if raw.key ~= nil then raw.key else raw.keyCode
		local primaryCode = resolveKeyCode(primaryRaw)
		local padCode = resolveKeyCode(raw.gamepad)
		if primaryCode ~= nil and isGamepadKey(primaryCode) and padCode == nil then
			padCode = primaryCode
			primaryCode = nil
		end
		return {
			key = primaryCode,
			gamepad = padCode,
			modifiers = raw.modifiers,
			showHint = raw.showHint ~= false,
		}
	end
	local function validate(spec: InputProps.ButtonProps)
		assert(
			spec.onActivate == nil or type(spec.onActivate) == "function",
			"Facet.Button: onActivate must be a function"
		)
		assert(
			spec.shape == nil or spec.shape == "rect" or spec.shape == "circle",
			"Facet.Button: shape must be rect or circle"
		)
		assert(
			spec.target == nil or spec.target == "hit" or spec.target == "thumb" or spec.target == "inline",
			"Facet.Button: target must be hit, thumb or inline"
		)
		assert(
			spec.dialogAction == nil or spec.dialogAction == "default" or spec.dialogAction == "cancel",
			"Facet.Button: invalid dialogAction"
		)
		assert(
			spec.imageFraming == nil or spec.imageFraming == "fit" or spec.imageFraming == "crop",
			"Facet.Button: imageFraming must be fit or crop"
		)
		local declaredSize = read<<(number | Shared.TextRole)?>>(spec.textSize)
		assert(validTextSize(declaredSize), "Facet.Button: textSize must be a type role or a positive number")
		assert(
			spec.underline == nil or spec.underline == "always" or spec.underline == "hover",
			"Facet.Button: underline must be always or hover"
		)
	end
	return {
		keys = KEYS,
		validTextSize = validTextSize,
		normalizeShortcut = normalizeShortcut,
		validate = validate,
	}
end
