--!strict
local inputKit = require("./input_kit")
local keyGlyph = require("./input_key_glyph")
local InputTypes = require("./input_types")
local Shared = require("./types")
local ControlTypes = require("./control_types")
local ComposeTypes = require("../vendor/compose/src/core")

return function(ctx: Shared.Context, UI: ControlTypes.Controls, kit: inputKit.Kit): ()
	local runtime, Host, Compose = ctx.runtime, ctx.Host, ctx.Compose
	local read, props = ctx.read, ctx.props
	local D2, E = ctx.types.UDim2, ctx.types.Enum
	local glyph = keyGlyph(ctx, kit.noKey)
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
		if typeof(raw) == "EnumItem" then
			return raw
		end
		if type(raw) == "string" and raw ~= "" then
			return E.KeyCode:FromName(raw)
		end
		return nil
	end
	local function buildHint(spec: InputTypes.ShortcutHintImplementationProps, bareName: string?): TextLabel | Frame
		local hasAdaptive = spec.key ~= nil or spec.gamepad ~= nil
		local modeCount = (if spec.action ~= nil then 1 else 0)
			+ (if spec.keys ~= nil then 1 else 0)
			+ (if hasAdaptive then 1 else 0)
		assert(modeCount == 1, "Facet.ShortcutHint: supply action, keys, or key/gamepad")
		assert(spec.action == nil or spec.separator == nil, "Facet.ShortcutHint: separator applies only to keys")
		assert(spec.cap == nil or type(spec.cap) == "boolean", "Facet.ShortcutHint: cap must be a boolean")
		local semantic = { "action", "keys", "key", "gamepad", "modifiers", "separator", "controlSize", "cap" }
		local function capped<N>(node: N): N
			ctx.styled(node, "shortcut-hint")
			if spec.cap == false then
				ctx.styled(node, "shortcut-hint-bare")
			end
			return node
		end
		if bareName == nil and spec.label ~= nil then
			assert(
				spec.labelPosition == nil or spec.labelPosition == "start" or spec.labelPosition == "end",
				"Facet.ShortcutHint: labelPosition must be start or end"
			)
			local hint = buildHint(spec, "Keys")
			local caption = ctx.styled(
				ctx.text({ Name = "Label", Text = spec.label, AutomaticSize = E.AutomaticSize.XY }),
				"secondary"
			)
			return ctx.row(
				if spec.labelPosition == "start" then { caption, hint } else { hint, caption },
				props(spec :: Shared.GuiObjectNativeProps, {
					"action",
					"keys",
					"key",
					"gamepad",
					"modifiers",
					"separator",
					"controlSize",
					"label",
					"labelPosition",
					"cap",
				}, {
					Name = "ShortcutHint",
					Size = D2.fromOffset(0, 0),
					AutomaticSize = E.AutomaticSize.XY,
					BackgroundTransparency = 1,
				}) :: Shared.FrameNativeProps
			)
		end
		local hostSpec: Shared.GuiObjectProps = if bareName ~= nil
			then { Name = bareName }
			else spec :: Shared.GuiObjectProps
		if hasAdaptive then
			local input = ctx.effectiveInput()
			local tenFoot = ctx.tenFoot()
			local shiftMod = if spec.modifiers and spec.modifiers.shift == true then E.KeyCode.LeftShift else nil
			local function activeCode(use: ComposeTypes.Use): (Enum.KeyCode?, Enum.KeyCode?)
				local mode = input(use)
				if mode == "Touch" then
					return nil, nil
				end
				local keyCode = resolveKeyCode(read<<InputTypes.ShortcutKey?>>(spec.key, use))
				local padCode = resolveKeyCode(read<<InputTypes.ShortcutKey?>>(spec.gamepad, use))
				if mode == "Gamepad" or tenFoot(use) then
					if padCode ~= nil then
						return padCode, nil
					end
					if keyCode ~= nil and isGamepadKey(keyCode) then
						return keyCode, nil
					end
					return nil, nil
				end
				if keyCode ~= nil and not isGamepadKey(keyCode) then
					return keyCode, shiftMod
				end
				return nil, nil
			end
			local adaptiveSemantic = {
				"action",
				"keys",
				"key",
				"gamepad",
				"modifiers",
				"separator",
				"controlSize",
				"cap",
				"Visible",
			}
			local p = props(hostSpec, adaptiveSemantic, {
				Size = D2.fromOffset(0, 0),
				AutomaticSize = E.AutomaticSize.XY,
				Visible = function(use: ComposeTypes.Use): boolean
					local code = activeCode(use)
					return code ~= nil and (bareName ~= nil or read<<boolean?>>(spec.Visible, use) ~= false)
				end,
				BackgroundTransparency = function(use: ComposeTypes.Use): number
					local code = activeCode(use)
					return if spec.cap == false or code == nil then 1 else 0
				end,
			})
			p[#p + 1] = Compose.keyed({
				from = function(use: ComposeTypes.Use)
					local code = activeCode(use)
					local list: { Enum.KeyCode } = if code then { code } else {}
					return list
				end,
				render = function(_, _, code: Enum.KeyCode)
					local primary = if not isGamepadKey(code) then shiftMod else nil
					return glyph("AdaptiveBinding", spec.controlSize, {
						key = code,
						primary = primary,
					})
				end,
			})
			return capped(Host.Frame(p :: Shared.FrameNativeProps))
		end
		if spec.keys then
			local cap = capped(
				ctx.styled(
					Host.TextLabel(props(if bareName ~= nil then { Name = bareName } else spec, semantic, {
						Text = function(use: ComposeTypes.Use)
							local chords = read<<{ { string } }>>(assert(spec.keys), use)
							assert(
								type(chords) == "table" and #chords > 0,
								"Facet.ShortcutHint: keys must be a nonempty list of chords"
							)
							local parts: { string } = {}
							for _, chord in chords do
								assert(
									type(chord) == "table" and #chord > 0,
									"Facet.ShortcutHint: chords cannot be empty"
								)
								for _, key in chord do
									assert(
										type(key) == "string" and key ~= "",
										"Facet.ShortcutHint: key names must be nonempty strings"
									)
								end
								table.insert(parts, table.concat(chord, "+"))
							end
							local separator = read(spec.separator, use) or " / "
							assert(
								type(separator) == "string" and separator ~= "",
								"Facet.ShortcutHint: separator must be a nonempty string"
							)
							if string.find(separator, "^%a+$") then
								separator = ` {separator} `
							end
							return table.concat(parts, separator)
						end,
						Size = function(use: ComposeTypes.Use)
							local side = ctx.controlSize(spec.controlSize, "iconSize", use) + 8
							return D2.fromOffset(side, side)
						end,
						AutomaticSize = E.AutomaticSize.XY,
						BackgroundTransparency = if spec.cap == false then 1 else 0,
						BorderSizePixel = 0,
						TextXAlignment = E.TextXAlignment.Center,
						Host.UIPadding {},
					})),
					"Text"
				)
			)
			ctx.textRole(cap, "caption")
			ctx.textLayout(cap, nil, true)
			if bareName ~= nil or spec.Size == nil then
				local bounds = ctx.layoutBounds(cap, ctx.layoutUnit(cap, "CapUnit"))
				runtime.decorate(cap, {
					Size = function(use: ComposeTypes.Use): UDim2
						local side = math.max(ctx.controlSize(spec.controlSize, "iconSize", use), use(bounds).Y) + 8
						return D2.fromOffset(side, side)
					end,
				})
			end
			return cap
		end
		local binding = kit.actionFacts(
			assert(spec.action),
			"Facet.ShortcutHint: action must be a native InputAction, or a cell or function that gives one or nil"
		).binding
		local input = ctx.effectiveInput()
		local function shown(use: ComposeTypes.Use): InputBinding?
			local value = use(binding)
			if not value or input(use) ~= "Gamepad" then
				return value
			end
			local key = value.KeyCode
			local name = if key then key.Name else ""
			local pad = string.find(name, "^Button") ~= nil
				or string.find(name, "^DPad") ~= nil
				or string.find(name, "^Thumbstick") ~= nil
			return if pad then value else nil
		end
		local p = props(hostSpec, semantic, {
			Size = D2.fromOffset(0, 0),
			AutomaticSize = E.AutomaticSize.XY,
			BackgroundTransparency = function(use: ComposeTypes.Use): number
				return if spec.cap == false or shown(use) == nil then 1 else 0
			end,
		})
		p[#p + 1] = Compose.keyed({
			from = function(use: ComposeTypes.Use)
				local value = shown(use)
				local list: { InputBinding } = if value then { value } else {}
				return list
			end,
			render = function(_, _, current: InputBinding)
				return glyph("PreferredBinding", spec.controlSize, {
					key = ctx.observe.KeyCode(current),
					name = ctx.observe.DisplayName(current),
					primary = ctx.observe.PrimaryModifier(current),
					secondary = ctx.observe.SecondaryModifier(current),
					image = ctx.observe.DisplayImage(current),
				})
			end,
		})
		return capped(Host.Frame(p :: Shared.FrameNativeProps))
	end
	UI.ShortcutHint = ctx.construct("ShortcutHint", function(spec: InputTypes.ShortcutHintImplementationProps)
		return buildHint(spec, nil)
	end)
end
