--!strict
local ComposeTypes = require("../vendor/compose/core")
local Shared = require("./types")

local OBSERVER_PRIORITY = 1000000
local SIDES: { [Shared.Modifier]: { string } } = {
	Shift = { "LeftShift", "RightShift" },
	Control = { "LeftControl", "RightControl" },
	Meta = { "LeftMeta", "RightMeta" },
	Alt = { "LeftAlt", "RightAlt" },
}

local function install(ctx: Shared.Context): Shared.Modifiers
	local Compose, Host, Enum = ctx.Compose, ctx.Host, ctx.types.Enum
	local keys: { [Shared.Modifier]: Enum.ModifierKey } = {
		Shift = Enum.ModifierKey.Shift,
		Control = Enum.ModifierKey.Ctrl,
		Meta = Enum.ModifierKey.Meta,
		Alt = Enum.ModifierKey.Alt,
	}
	local actions: { [string]: InputAction } = {}
	local placed = ctx.contextParent()
	local function side(name: string): InputAction
		local action = Host.InputAction {
			Name = name,
			Type = Enum.InputActionType.Bool,
			Host.InputBinding { KeyCode = assert(Enum.KeyCode:FromName(name)) },
		}
		actions[name] = action
		return action
	end
	if placed ~= nil or ctx.config.inputParent ~= nil then
		Host.InputContext {
			Name = "FacetModifiers",
			Parent = Compose.formula(function(use: ComposeTypes.Use): Instance?
				local parent = ctx.contextParent(use)
				return parent
			end),
			Priority = OBSERVER_PRIORITY,
			Sink = false,
			side("LeftShift"),
			side("RightShift"),
			side("LeftControl"),
			side("RightControl"),
			side("LeftMeta"),
			side("RightMeta"),
			side("LeftAlt"),
			side("RightAlt"),
		}
	end
	local function down(modifier: Shared.Modifier): boolean
		for _, name in SIDES[modifier] do
			local action = actions[name]
			if action ~= nil and action:GetState() == true then
				return true
			end
		end
		return false
	end
	local function of(input: InputObject?, modifier: Shared.Modifier): boolean
		if input ~= nil and input.IsModifierKeyDown ~= nil then
			return input:IsModifierKeyDown(keys[modifier])
		end
		return down(modifier)
	end
	local modifiers: Shared.Modifiers = { down = down, of = of }
	ctx.modifiers = modifiers
	return modifiers
end

return table.freeze({ OBSERVER_PRIORITY = OBSERVER_PRIORITY, install = install })
