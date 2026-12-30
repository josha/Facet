--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local gamepadWatch = Kit.gamepadWatch
local device = Kit.device
local centre = Kit.centre
local selectedName = Kit.selectedName
local Dialogs = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_dialogs)
local Fields = require(game:GetService("ReplicatedStorage").FacetLive.parts.in47_fields)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local touch = Dialogs.touch
local fieldForm = Fields.fieldForm
local cases: { Case } = {}

local add = Kit.add(cases)

add("native-context-arbitration", {}, function(t: LiveTest)
	local io = device(t)
	local value = { high = 0, low = 0, highReleased = 0 }
	local stage = t.mount(function(_, Host: RobloxHost, Compose: ComposeModule)
		value.highOn = Compose.cell(true)
		return Host.Frame "Root" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.InputContext "High" {
				Priority = 3000,
				Sink = true,
				Enabled = value.highOn,
				Host.InputAction "Hit" {
					Type = Enum.InputActionType.Bool,
					Pressed = function()
						value.high += 1
					end,
					Released = function()
						value.highReleased += 1
					end,
					Host.InputBinding { KeyCode = Enum.KeyCode.X },
				},
			},
			Host.InputContext "Low" {
				Priority = 1000,
				Sink = false,
				Host.InputAction "Hit" {
					Type = Enum.InputActionType.Bool,
					Pressed = function()
						value.low += 1
					end,
					Host.InputBinding { KeyCode = Enum.KeyCode.X },
				},
			},
		}
	end, { frames = 10 })
	local high, low = t.find(stage, "High"), t.find(stage, "Low")
	t.check("both native contexts mount", high ~= nil and low ~= nil)
	if not (high and low) then
		return
	end
	io.key(Enum.KeyCode.X)
	t.check(
		"the higher sink context takes the key and the lower does not",
		value.high == 1 and value.low == 0,
		{ value.high, value.low }
	)
	value.highOn:set(false)
	t.settle(3)
	io.key(Enum.KeyCode.X)
	t.check(
		"disabling the high context releases the key to the lower one",
		value.high == 1 and value.low == 1,
		{ value.high, value.low }
	)
	io.press(Enum.KeyCode.X, true)
	io.press(Enum.KeyCode.X, true)
	io.press(Enum.KeyCode.X, false)
	t.settle(3)
	t.check("a repeated identical key-down presses once", value.low == 2, value.low)
	value.highOn:set(true)
	t.settle(3)
	local lowAction = t.as(low:FindFirstChild("Hit"), "InputAction")
	lowAction:Fire(true)
	lowAction:Fire(false)
	t.settle(3)
	t.check(
		"a scripted Fire reaches the lower action even under the sink",
		value.low == 3 and value.high == 1,
		{ value.high, value.low }
	)
	local highAction = t.as(high:FindFirstChild("Hit"), "InputAction")
	io.press(Enum.KeyCode.X, true)
	t.settle(3)
	t.check("the held key holds the high action's Bool state", highAction:GetState() == true, highAction:GetState())
	value.highOn:set(false)
	t.settle(4)
	t.check("disabling the context resets its held Bool state", highAction:GetState() == false, highAction:GetState())
	t.note("releases after disable", value.highReleased)
	io.press(Enum.KeyCode.X, false)
	t.settle(3)
	low:Destroy()
	t.settle(2)
	local ok = pcall(function()
		io.key(Enum.KeyCode.X)
	end)
	t.check("a key for a destroyed context raises nothing", ok)
	t.check("a destroyed context delivers nothing", value.low == 3, value.low)
	local fired = pcall(function()
		lowAction:Fire(true)
		lowAction:Fire(false)
	end)
	t.note("scripted fire on a destroyed context", { ok = fired, low = value.low })
end)

local function shortcutPair(t: LiveTest)
	local value = { plain = 0, shifted = 0 }
	t.mount(function(UI: FacetControls)
		local shift: boolean? = true
		return UI.VStack "Pair" {
			UI.Button "Plain" {
				label = "Plain K",
				shortcut = { keyCode = "K" },
				onActivate = function()
					value.plain += 1
				end,
			},
			UI.Button "Shifted" {
				label = "Shift K",
				shortcut = { keyCode = "K", modifiers = { shift = shift } },
				onActivate = function()
					value.shifted += 1
				end,
			},
		}
	end, { frames = 12 })
	return value
end

add("modifier-shortcuts-and-key-up", {}, function(t: LiveTest)
	local io = device(t)
	local value = shortcutPair(t)
	GuiService.SelectedObject = nil
	io.key(Enum.KeyCode.K)
	t.check(
		"plain K fires the plain shortcut only",
		value.plain == 1 and value.shifted == 0,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.LeftShift, true)
	io.key(Enum.KeyCode.K)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(3)
	t.check(
		"Shift+K fires the shifted shortcut and preempts the plain one",
		value.shifted == 1 and value.plain == 1,
		{ value.plain, value.shifted }
	)
	io.key(Enum.KeyCode.K)
	t.check(
		"plain K works normally after a shifted press",
		value.plain == 2 and value.shifted == 1,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.RightShift, true)
	io.key(Enum.KeyCode.K)
	io.press(Enum.KeyCode.RightShift, false)
	t.settle(3)
	t.check(
		"the right Shift sibling fires the same shortcut",
		value.shifted == 2 and value.plain == 2,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.K, true)
	io.press(Enum.KeyCode.LeftShift, true)
	io.press(Enum.KeyCode.K, false)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(3)
	io.key(Enum.KeyCode.K)
	t.check(
		"tapping Shift while plain K is held does not steal its key-up",
		value.plain == 4 and value.shifted == 2,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.LeftShift, true)
	io.press(Enum.KeyCode.K, true)
	io.press(Enum.KeyCode.LeftShift, false)
	io.press(Enum.KeyCode.K, false)
	t.settle(3)
	io.press(Enum.KeyCode.LeftShift, true)
	io.key(Enum.KeyCode.K)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(3)
	t.check(
		"a chord whose Shift released first leaves no stuck state: the next chord fires",
		value.shifted == 4,
		{ value.plain, value.shifted }
	)
	io.press(Enum.KeyCode.LeftShift, true)
	t.settle(2)
	io.press(Enum.KeyCode.LeftShift, false)
	t.settle(2)
	io.key(Enum.KeyCode.K)
	t.check(
		"after an interrupted Shift the engine holds no modifier: plain K fires",
		value.plain == 5,
		{ value.plain, value.shifted }
	)
end)

add("editing-sinks-lower-navigation", {}, function(t: LiveTest)
	local io = device(t)
	local moved = 0
	local _, value = fieldForm(t)
	local extra = t.mount(function(_, Host: RobloxHost)
		return Host.InputContext "CharacterControls" {
			Priority = 1000,
			Sink = false,
			Host.InputAction "Move" {
				Type = Enum.InputActionType.Bool,
				Pressed = function()
					moved += 1
				end,
				Host.InputBinding { KeyCode = Enum.KeyCode.Down },
			},
		}
	end, { frames = 6 })
	t.check("the character context mounts", extra ~= nil)
	local field = value.field
	if not field then
		return
	end
	GuiService.SelectedObject = nil
	t.settle(2)
	io.key(Enum.KeyCode.Down)
	t.check("with nothing editing, Down reaches the lower gameplay context", moved == 1, moved)
	GuiService.SelectedObject = field
	t.settle(3)
	io.key(Enum.KeyCode.Return)
	t.check("Return enters editing", field:IsFocused())
	io.key(Enum.KeyCode.Down)
	io.key(Enum.KeyCode.Down)
	t.check("while editing, Down never reaches the lower context", moved == 1, moved)
	t.check("the selection stays on the field", GuiService.SelectedObject == field, selectedName())
	io.key(Enum.KeyCode.Return)
	t.check("Return ends the edit", not field:IsFocused())
	GuiService.SelectedObject = nil
	t.settle(3)
	io.key(Enum.KeyCode.Down)
	t.check("after the edit, Down reaches the lower context again", moved == 2, moved)
end)

add("actions-released-with-their-owner", {}, function(t: LiveTest)
	local io = device(t)
	local baseline = #t.inputContexts()
	local fired = 0
	t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		return UI.VStack "Owned" {
			UI.Button "Save" {
				label = "Save",
				shortcut = { keyCode = "K" },
				onActivate = function()
					fired += 1
				end,
			},
			UI.Button "Close" { label = "Close", dialogAction = "cancel" :: "cancel" },
			UI.TextInput "Name" { value = Compose.cell("seed"), onChange = function() end },
		}
	end, { frames = 12 })
	local mounted = #t.inputContexts()
	t.note("contexts", { baseline = baseline, mounted = mounted })
	t.check("the mounted controls own native input contexts", mounted > baseline, { baseline, mounted })
	io.key(Enum.KeyCode.K)
	t.check("the shortcut fires while mounted", fired == 1, fired)
	t.cleanup()
	t.settle(4)
	t.check(
		"unmounting destroys every context the controls created",
		#t.inputContexts() == baseline,
		{ baseline, #t.inputContexts() }
	)
	local ok = pcall(function()
		io.key(Enum.KeyCode.K)
	end)
	t.check("a key after teardown raises nothing", ok)
	t.check("a disposed control delivers nothing", fired == 1, fired)
end)

add("one-action-many-devices", {}, function(t: LiveTest)
	local io = device(t)
	local fired = 0
	local before: { InputContext } = t.inputContexts()
	local stage = t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			label = "Close",
			shortcut = { keyCode = "K" },
			dialogAction = "cancel" :: "cancel",
			onActivate = function()
				fired += 1
			end,
		}
	end, { frames = 12 })
	local action: Instance?
	local after: { InputContext } = t.inputContexts()
	for _, context in after do
		if not table.find(before, context) then
			local found = context:FindFirstChild("Shortcut")
			if found then
				action = found
			end
		end
	end
	t.check("the button owns one Shortcut InputAction", action ~= nil)
	if not action then
		return
	end
	local keys = {}
	for _, binding in action:GetChildren() do
		if binding:IsA("InputBinding") then
			table.insert(keys, binding.KeyCode.Name)
		end
	end
	t.note("bindings", keys)
	t.check(
		"one action carries a keyboard and a gamepad binding",
		table.find(keys, "K") ~= nil and table.find(keys, "ButtonB") ~= nil,
		keys
	)
	io.key(Enum.KeyCode.K)
	t.check("the keyboard binding fires the action", fired == 1, fired)
	local button = t.get(stage, "Close", "TextButton")
	io.click(centre(button))
	t.check("a pointer press on the same control fires it", fired == 2, fired)
end)

add("pad-one-action-many-devices", {}, function(t: LiveTest)
	local io = device(t)
	local fired = 0
	t.mount(function(UI: FacetControls)
		return UI.Button "Close" {
			label = "Close",
			shortcut = { keyCode = "K" },
			dialogAction = "cancel" :: "cancel",
			onActivate = function()
				fired += 1
			end,
		}
	end, { frames = 12 })
	io.warm()
	GuiService.SelectedObject = nil
	t.settle(2)
	local stop = gamepadWatch()
	io.pad("ButtonB")
	t.note("gamepad events", stop())
	t.check("Gamepad1 ButtonB fires the same action", fired == 1, fired)
end)

add("touch-one-action-many-devices", {}, function(t: LiveTest)
	touch(t)
	local io = device(t)
	local fired = 0
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Holder" {
			Position = UDim2.fromOffset(40, 240),
			Size = UDim2.fromOffset(200, 100),
			BackgroundTransparency = 1,
			UI.Button "Close" {
				label = "Close",
				shortcut = { keyCode = "K" },
				dialogAction = "cancel" :: "cancel",
				onActivate = function()
					fired += 1
				end,
			},
		}
	end, { frames = 12 })
	io.click(centre(t.get(stage, "Close", "TextButton")))
	t.check("a touch tap fires the same control once", fired == 1, fired)
end)

return { cases = cases }
