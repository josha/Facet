--!strict
type LiveModule = typeof(require("@repo/tools/studio/live"))
type Controls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Compose = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Readable = typeof(require("@repo/tools/typecheck/aliases").BooleanReadOnlyValue)
type Live = {
	mount: (
		(Controls, Host, Compose) -> Instance,
		{ frames: number, motionLevel: string, size: Vector2 }?
	) -> GuiObject,
	check: (string, boolean, unknown?) -> (),
	note: (string, unknown) -> (),
	settle: (number?) -> (),
}
type Gameplay = {
	context: InputContext,
	fired: () -> number,
	samples: { string },
	watch: (code: Enum.KeyCode?, kind: Enum.UserInputType?, owns: Readable) -> (),
	destroy: () -> (),
}

local UserInputService = game:GetService("UserInputService")
local storage = game:GetService("ReplicatedStorage")

local function gameplay(key: Enum.KeyCode): Gameplay
	local folder = Instance.new("Folder")
	folder.Name = "FacetLiveGameplay"
	local context = Instance.new("InputContext")
	context.Name = "Gameplay"
	context.Priority = 1
	context.Parent = folder
	local action = Instance.new("InputAction")
	action.Name = "Act"
	action.Type = Enum.InputActionType.Bool
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = key
	binding.Parent = action
	folder.Parent = storage
	local count = 0
	local connections: { RBXScriptConnection } = {
		action.Pressed:Connect(function()
			count += 1
		end),
		action.Released:Connect(function()
			count += 1
		end),
	}
	local samples: { string } = {}
	return {
		context = context,
		samples = samples,
		fired = function(): number
			return count
		end,
		watch = function(code: Enum.KeyCode?, kind: Enum.UserInputType?, owns: Readable)
			local function matches(input: InputObject): boolean
				return (code ~= nil and input.KeyCode == code) or (kind ~= nil and input.UserInputType == kind)
			end
			table.insert(
				connections,
				UserInputService.InputBegan:Connect(function(input: InputObject)
					if matches(input) then
						table.insert(samples, "began=" .. tostring(owns:peek()))
					end
				end)
			)
			table.insert(
				connections,
				UserInputService.InputEnded:Connect(function(input: InputObject)
					if matches(input) then
						table.insert(samples, "ended=" .. tostring(owns:peek()))
					end
				end)
			)
		end,
		destroy = function()
			for _, connection in connections do
				connection:Disconnect()
			end
			folder:Destroy()
		end,
	}
end

local function allTrue(samples: { string }): boolean
	for _, sample in samples do
		if string.sub(sample, -5) ~= "=true" then
			return false
		end
	end
	return true
end

local function closingPress(t: Live, key: string)
	local live = (require :: (Instance) -> LiveModule)(storage:WaitForChild("FacetLive"))
	local play = gameplay(Enum.KeyCode.ButtonB)
	local open: BooleanCell
	local owns: Readable
	local suspended: Readable
	t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		C.cleanup(play.destroy)
		open = C.cell(false)
		local env = UI.environment()
		owns, suspended = env.ownsInput, env.gameplaySuspended
		UI.gameplayInput(play.context)
		return UI.VStack "Hud" {
			UI.Text { text = "Gameplay continues behind this HUD" },
			UI.Dialog "Confirm" {
				isPresented = open,
				title = "Confirm",
				content = function(): Instance
					return UI.Text { text = "Close this with Back" }
				end,
			},
		}
	end, { frames = 8, motionLevel = "none", size = Vector2.new(900, 600) })
	t.check("the gameplay context starts on", play.context.Enabled == true)
	t.check("nothing owns input at rest", owns:peek() == false)
	open:set(true)
	t.settle(40)
	t.check("an open Dialog owns input", owns:peek() == true)
	t.check("an open Dialog suspends gameplay", suspended:peek() == true)
	t.check("the gameplay context is off under the Dialog", play.context.Enabled == false)
	play.watch(Enum.KeyCode.ButtonB, nil, owns)
	live.press({ key })
	t.settle(12)
	t.note("ownsInput inside the closing press", play.samples)
	t.check("the press closed the Dialog", open:peek() == false)
	t.check("the engine reported the closing press", #play.samples >= 1, play.samples)
	t.check("ownsInput stayed true from the press to its release", allTrue(play.samples), play.samples)
	t.check("the closing press fired no gameplay action", play.fired() == 0, play.fired())
	t.check("ownsInput is false after the release", owns:peek() == false)
	t.check("the gameplay context is back on", play.context.Enabled == true)
	live.press({ key })
	t.settle(6)
	t.check("the next press reaches the gameplay action", play.fired() == 2, play.fired())
end

local function textField(t: Live)
	local live = (require :: (Instance) -> LiveModule)(storage:WaitForChild("FacetLive"))
	local play = gameplay(Enum.KeyCode.G)
	local owns: Readable
	local suspended: Readable
	local other: GuiObject
	local root = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		C.cleanup(play.destroy)
		local env = UI.environment()
		owns, suspended = env.ownsInput, env.gameplaySuspended
		UI.gameplayInput(play.context)
		other = UI.Button "Other" { label = "Somewhere else" }
		return UI.VStack "Form" {
			gap = "l",
			padding = "l",
			UI.TextInput "Name" { value = C.cell(""), placeholder = "Name" },
			other,
		}
	end, { frames = 8, motionLevel = "none", size = Vector2.new(900, 600) })
	local box = root:FindFirstChildWhichIsA("TextBox", true)
	t.check("the field has a native TextBox", box ~= nil)
	if box == nil then
		return
	end
	box:CaptureFocus()
	t.settle(4)
	t.check("a focused text field owns input", owns:peek() == true)
	t.check("a focused text field does not suspend gameplay", suspended:peek() == false)
	t.check("the gameplay context is off while typing", play.context.Enabled == false)
	live.press({ "G" })
	t.settle(4)
	t.check("a key typed in the field fires no gameplay action", play.fired() == 0, play.fired())
	play.watch(nil, Enum.UserInputType.MouseButton1, owns)
	live.click(other)
	t.settle(8)
	t.note("ownsInput inside the click that ends editing", play.samples)
	t.check("the click ended editing", box:IsFocused() == false)
	t.check("ownsInput stayed true through the click that ended editing", allTrue(play.samples), play.samples)
	t.check("ownsInput is false after the click", owns:peek() == false)
	t.check("the gameplay context is back on", play.context.Enabled == true)
	live.press({ "G" })
	t.settle(4)
	t.check("the key reaches the gameplay action after editing", play.fired() == 2, play.fired())
	box:CaptureFocus()
	t.settle(4)
	t.check("focus owns input again", owns:peek() == true)
	box:ReleaseFocus(false)
	t.settle(8)
	t.check("releasing focus gives input back", owns:peek() == false and play.context.Enabled == true)
end

local function ownerEnds(t: Live)
	local play = gameplay(Enum.KeyCode.G)
	local open: BooleanCell
	local hud: BooleanCell
	local owns: Readable
	t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		C.cleanup(play.destroy)
		open, hud = C.cell(false), C.cell(true)
		owns = UI.environment().ownsInput
		return UI.VStack "Root" {
			C.show(hud, function(): Instance
				UI.gameplayInput(play.context)
				return UI.Text "Hud" { text = "HUD" }
			end),
			UI.Dialog "Confirm" {
				isPresented = open,
				title = "Confirm",
				content = function(): Instance
					return UI.Text { text = "The HUD unmounts under this" }
				end,
			},
		}
	end, { frames = 8, motionLevel = "none", size = Vector2.new(900, 600) })
	open:set(true)
	t.settle(40)
	t.check("the gameplay context is off under the Dialog", play.context.Enabled == false)
	hud:set(false)
	t.settle(8)
	t.check("the context stays off when its HUD unmounts under the Dialog", play.context.Enabled == false)
	open:set(false)
	t.settle(12)
	t.check("ownsInput is false after the Dialog closes", owns:peek() == false)
	t.check("the context comes back although its HUD is gone", play.context.Enabled == true)
end

return {
	{
		id = "pad-closing-press",
		contracts = { "UI.gameplayInput", "environment.ownsInput", "UI.Dialog" },
		input = "gamepad",
		run = function(t: Live)
			closingPress(t, "ButtonB")
		end,
	},
	{
		id = "text-field-focus",
		contracts = { "UI.gameplayInput", "environment.ownsInput", "UI.TextInput" },
		run = textField,
	},
	{
		id = "owner-ends-under-dialog",
		contracts = { "UI.gameplayInput", "environment.ownsInput" },
		run = ownerEnds,
	},
}
