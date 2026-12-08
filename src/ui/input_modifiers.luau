--!strict
local Shared = require("./types")
local selectionKeys = require("./selection_keys")

local SIDES: { [Shared.Modifier]: { string } } = {
	Shift = { "LeftShift", "RightShift" },
	Control = { "LeftControl", "RightControl" },
	Meta = { "LeftMeta", "RightMeta" },
	Alt = { "LeftAlt", "RightAlt" },
}

local function install(ctx: Shared.Context): Shared.Modifiers
	local Enum = ctx.types.Enum
	local keys: { [Shared.Modifier]: Enum.ModifierKey } = {
		Shift = Enum.ModifierKey.Shift,
		Control = Enum.ModifierKey.Ctrl,
		Meta = Enum.ModifierKey.Meta,
		Alt = Enum.ModifierKey.Alt,
	}
	local function of(input: InputObject?, modifier: Shared.Modifier): boolean
		if input ~= nil and input.IsModifierKeyDown ~= nil then
			return input:IsModifierKeyDown(keys[modifier])
		end
		for _, name in SIDES[modifier] do
			if selectionKeys.held(ctx, assert(Enum.KeyCode:FromName(name)), Enum.UserInputType.Keyboard) then
				return true
			end
		end
		return false
	end
	local modifiers: Shared.Modifiers = { of = of }
	ctx.modifiers = modifiers
	return modifiers
end

return table.freeze({ install = install })
