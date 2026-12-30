--!strict
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local LiveEnvironment = require(game:GetService("ReplicatedStorage").FacetLive.parts.live_environment)

local virtualInput = LiveEnvironment.virtualInput

local PAD_KEYS: { [string]: Enum.KeyCode } = {
	DPadDown = Enum.KeyCode.Three,
	DPadLeft = Enum.KeyCode.Two,
	DPadRight = Enum.KeyCode.Four,
	ButtonA = Enum.KeyCode.Nine,
	ButtonB = Enum.KeyCode.Zero,
	ButtonX = Enum.KeyCode.Eight,
	ButtonY = Enum.KeyCode.Seven,
	ButtonL1 = Enum.KeyCode.R,
	ButtonR1 = Enum.KeyCode.O,
	ButtonL2 = Enum.KeyCode.E,
	ButtonR2 = Enum.KeyCode.P,
	Stick2Up = Enum.KeyCode.I,
	Stick2Left = Enum.KeyCode.J,
	Stick2Down = Enum.KeyCode.K,
	Stick2Right = Enum.KeyCode.L,
	StickUp = Enum.KeyCode.W,
	StickLeft = Enum.KeyCode.A,
	StickDown = Enum.KeyCode.S,
	StickRight = Enum.KeyCode.D,
}

local function click(node: GuiObject, frames: number?)
	local virtual = virtualInput()
	local inset = game:GetService("GuiService"):GetGuiInset()
	local at = node.AbsolutePosition + node.AbsoluteSize / 2 + inset
	virtual:SendMousePosition(at)
	for _ = 1, 2 do
		RunService.RenderStepped:Wait()
	end
	virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, true)
	for _ = 1, 2 do
		RunService.RenderStepped:Wait()
	end
	virtual:SendMouseButton(at, Enum.UserInputType.MouseButton1, false)
	for _ = 1, frames or 4 do
		RunService.RenderStepped:Wait()
	end
end

type InputNotes = { deliveredInput: { string }?, pressedSelections: { string }? }
type InputSession = { read record: { read notes: InputNotes } }

local function press(names: { string }, frames: number?, session: InputSession?): string
	local UserInputService = game:GetService("UserInputService")
	local virtual = virtualInput()
	local seen: { string } = {}
	local connection = UserInputService.InputBegan:Connect(function(input)
		table.insert(seen, `{input.UserInputType.Name}:{input.KeyCode.Name}`)
	end)
	local moved = UserInputService.InputChanged:Connect(function(input)
		if
			(input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2)
			and input.Position.Magnitude > 0.5
		then
			table.insert(seen, `{input.UserInputType.Name}:{input.KeyCode.Name}:{input.Position.X},{input.Position.Y}`)
		end
	end)
	local selections: { string } = {}
	local undelivered: { string } = {}
	for _, name in names do
		local first = #seen + 1
		local key = PAD_KEYS[name] or (Enum.KeyCode:FromName(name) :: Enum.KeyCode)
		virtual:SendKey(true, key, false)
		for _ = 1, frames or 3 do
			RunService.RenderStepped:Wait()
		end
		virtual:SendKey(false, key, false)
		for _ = 1, frames or 8 do
			RunService.RenderStepped:Wait()
		end
		if PAD_KEYS[name] then
			local delivered = false
			for index = first, #seen do
				delivered = delivered or string.sub(seen[index], 1, 9) == "Gamepad1:"
			end
			if not delivered then
				table.insert(undelivered, name)
			end
		end
		local selected = GuiService.SelectedObject
		table.insert(selections, `{name}>{if selected then selected.Name else "nil"}`)
	end
	connection:Disconnect()
	moved:Disconnect()
	assert(
		#undelivered == 0,
		"native controller input was not delivered; enable Studio Virtual controller: "
			.. table.concat(undelivered, ", ")
	)
	if session then
		local notes = session.record.notes
		local delivered: { string } = notes.deliveredInput or {}
		notes.deliveredInput = delivered
		for _, entry in seen do
			table.insert(delivered, entry)
		end
		local pressed: { string } = notes.pressedSelections or {}
		notes.pressedSelections = pressed
		for _, entry in selections do
			table.insert(pressed, entry)
		end
	end
	return HttpService:JSONEncode({ input = seen, selections = selections })
end

local invokeSerial = 0

local function invoke(target: Instance, command: string, argument: unknown?): unknown
	if target:IsA("BindableFunction") then
		local ok, result = pcall(function()
			return target:Invoke(command, argument)
		end)
		if ok then
			return result
		end
		if string.find(tostring(result), "cannot invoke", 1, true) == nil then
			error(result, 0)
		end
	end
	invokeSerial += 1
	local id = tostring(invokeSerial)
	local replyKey = "FacetReply_" .. id
	target:SetAttribute(replyKey, nil)
	target:SetAttribute("FacetRequest", HttpService:JSONEncode({ id = id, command = command, argument = argument }))
	local deadline = os.clock() + 60
	local raw = target:GetAttribute(replyKey)
	while raw == nil and os.clock() < deadline do
		RunService.Heartbeat:Wait()
		raw = target:GetAttribute(replyKey)
	end
	target:SetAttribute(replyKey, nil)
	assert(type(raw) == "string", `live.invoke timed out waiting for {target.Name}.{command}`)
	local reply = HttpService:JSONDecode(raw)
	if reply.ok ~= true then
		error(tostring(reply.value), 0)
	end
	return reply.value
end

return { click = click, invoke = invoke, press = press }
