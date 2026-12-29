--!strict
local T = require("./catalog_types")
type Context = T.Context
type Properties = T.Properties
type PageDefinition = T.PageDefinition

export type Shared = {
	sizes: T.Axis,
	none: Properties,
	state: T.StateMaker,
	liveState: T.LiveStateMaker,
}
export type Pages = {
	ShortcutHint: PageDefinition,
	ButtonGuide: PageDefinition,
	sheetGuide: T.Builder,
	buttonHint: T.Builder,
	circleHint: T.Builder,
}

local function entries(): { Properties }
	return {
		{ keyCode = Enum.KeyCode.ButtonA, label = "Buy" },
		{ keyCode = Enum.KeyCode.ButtonB, label = "Back" },
		{ keyCode = { Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1 }, label = "Tabs" },
	}
end

return function(shared: Shared): Pages
	local NONE, state, liveState = shared.none, shared.state, shared.liveState
	local ShortcutHint: PageDefinition = {
		family = "actions",
		alias = "Shortcut",
		purpose = "Shows the key or button for an action, adapting to the live input device.",
		alternatives = "Button.shortcut to bind the key on the action itself.",
		scenarios = { "shortcut_hint" },
		snippet = 'UI.ShortcutHint { keys = { { "Ctrl", "S" } } }',
		base = function()
			return { keys = { { "Ctrl", "S" } } }
		end,
		axes = { shared.sizes },
		states = {
			liveState("action (device-adaptive)", function(c: Context)
				return {
					keys = NONE,
					action = c.Host.InputAction {
						Name = "LabSave",
						c.Host.InputBinding { KeyCode = Enum.KeyCode.F2, UIButton = nil },
					},
				}
			end),
			liveState("adaptive key + gamepad", function(_: Context): Properties
				return {
					keys = NONE,
					key = Enum.KeyCode.E,
					gamepad = Enum.KeyCode.ButtonX,
					modifiers = { shift = true },
				}
			end),
			state("alternatives", { keys = { { "Ctrl", "S" }, { "F2" } }, separator = " or " }),
			state("label after", { label = "Save" }),
			state("label before", { label = "Save", labelPosition = "start" }),
			state("no cap", { cap = false }),
		},
		valid = function(p: Properties)
			return (if p.action ~= nil then 1 else 0)
					+ (if p.keys ~= nil then 1 else 0)
					+ (if p.key ~= nil or p.gamepad ~= nil then 1 else 0)
				== 1
		end,
	}
	local ButtonGuide: PageDefinition = {
		family = "actions",
		alias = "ButtonGuide · button legend",
		purpose = "A console legend for commands without a control of their own; a readout, never a focus stop.",
		alternatives = "ShortcutHint with cap = false on a control that carries its own command.",
		snippet = 'UI.ButtonGuide { entries = { { action = buy, label = "Buy" } } }',
		base = function()
			return { inputs = { "Gamepad", "KeyboardAndMouse" }, entries = entries() }
		end,
		axes = { shared.sizes },
		states = {
			state("gamepad only (the default)", { inputs = NONE }),
			liveState("a disabled action hides", function(c: Context)
				local list = entries()
				list[1] = { action = c.Host.InputAction { Name = "LabGuideBuy", Enabled = false }, label = "Buy" }
				return { entries = list }
			end),
			state("written keys", { entries = { { keys = { { "Ctrl", "S" } }, label = "Save" } } }),
		},
	}
	local function boost(c: Context): unknown
		return c.Host.InputAction {
			Name = "LabBoost",
			c.Host.InputBinding { KeyCode = Enum.KeyCode.ButtonX, UIButton = nil },
			c.Host.InputBinding { KeyCode = Enum.KeyCode.B, UIButton = nil },
		}
	end
	return {
		ShortcutHint = ShortcutHint,
		ButtonGuide = ButtonGuide,
		sheetGuide = function(): Properties
			return {
				guide = { inputs = { "Gamepad", "KeyboardAndMouse" }, entries = entries() },
				guideAlignment = "start",
			}
		end,
		buttonHint = function(c: Context): Properties
			return { label = "Boost", shortcutHint = boost(c) }
		end,
		circleHint = function(c: Context): Properties
			return { shape = "circle", icon = "flag", caption = "Boost", shortcutHint = boost(c) }
		end,
	}
end
