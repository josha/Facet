--!strict
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")

type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
export type PointerHost = { read note: (string, unknown) -> () }
export type Pointer = {
	move: (Vector2) -> (),
	down: (Vector2) -> (),
	up: (Vector2) -> (),
	heldDrag: (Vector2, Vector2) -> (),
	cleanup: () -> (),
	drag: (Vector2, Vector2, number?) -> (),
	click: (Vector2) -> (),
	hold: (Enum.KeyCode, number) -> (),
	text: (string) -> (),
	doubleClick: (Vector2) -> (),
	pointerAction: (Vector2, { [string]: number | Vector2 }) -> (),
	controlWheel: (Vector2, number) -> (),
	shiftReturn: () -> (),
}
export type Drivers = { [string]: (LiveTest, never, Pointer) -> () }
export type Options = {
	complete: boolean?,
	registerOnly: boolean?,
	device: string?,
	only: string?,
	ids: { string }?,
	changeNativeTextSize: (() -> ())?,
	connectGamepad: (() -> ())?,
	disconnectGamepad: (() -> ())?,
}
export type Session = {
	live: LiveModule,
	options: Options,
	keyboardInput: boolean,
	press: (LiveTest, { string }, number?) -> (),
	notes: () -> { read [string]: unknown },
	points: () -> { read [string]: unknown },
}

local function settle(frames: number?)
	for _ = 1, frames or 8 do
		RunService.RenderStepped:Wait()
	end
end

local function gui(value: unknown): GuiObject
	assert(typeof(value) == "Instance" and value:IsA("GuiObject"), "native input target must be a GuiObject")
	return value
end

local function centre(value: unknown): Vector2
	local node = gui(value)
	return node.AbsolutePosition + node.AbsoluteSize / 2
end

local function pointer(t: PointerHost): Pointer
	local virtual = assert(UserInputService:CreateVirtualInput(), "native virtual input is unavailable")
	assert(virtual:IsA("VirtualInput"))
	local inset = GuiService:GetGuiInset()
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		local shield = Instance.new("ScreenGui")
		shield.DisplayOrder, shield.IgnoreGuiInset = 10000, true
		local pad = Instance.new("TextButton")
		pad.Size, pad.BackgroundTransparency, pad.Text = UDim2.fromScale(1, 1), 1, ""
		pad.Parent = shield
		shield.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local seen: Vector3?
		local watch = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				seen = input.Position
			end
		end)
		settle(2)
		local probe = workspace.CurrentCamera.ViewportSize / 2 + inset
		virtual:SendMousePosition(probe)
		virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
		settle(2)
		virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
		settle(2)
		watch:Disconnect()
		shield:Destroy()
		assert(seen, "touch calibration did not receive native Touch input")
		local observed = seen :: Vector3
		inset = probe - Vector2.new(observed.X, observed.Y)
		t.note("touch calibration inset", inset)
	end
	local function screenPoint(at: Vector2): Vector2
		local pixel = at + inset
		return Vector2.new(math.floor(pixel.X + 0.5), math.floor(pixel.Y + 0.5))
	end
	local held = false
	local last: Vector2? = nil
	local function moveTo(at: Vector2)
		virtual:SendMousePosition(screenPoint(at))
		last = at
	end
	local io = {}
	function io.move(at: Vector2)
		moveTo(at)
		settle(2)
	end
	function io.down(at: Vector2)
		io.move(at)
		virtual:SendMouseButton(screenPoint(at), Enum.UserInputType.MouseButton1, true)
		held = true
		settle(3)
	end
	function io.up(at: Vector2)
		virtual:SendMouseButton(screenPoint(at), Enum.UserInputType.MouseButton1, false)
		held = false
		settle(6)
	end
	function io.heldDrag(from: Vector2, to: Vector2)
		io.down(from)
		for index = 1, 16 do
			moveTo(from:Lerp(to, index / 16))
			settle(1)
		end
		settle(3)
	end
	function io.cleanup()
		if held and last then
			io.up(last)
		end
	end
	function io.drag(from: Vector2, to: Vector2, pause: number?)
		io.heldDrag(from, to)
		settle(pause or 1)
		io.up(to)
	end
	function io.click(at: Vector2)
		io.down(at)
		io.up(at)
	end
	function io.hold(key: Enum.KeyCode, frames: number)
		virtual:SendKey(true, key, false)
		settle(frames)
		virtual:SendKey(false, key, false)
		settle(12)
	end
	function io.text(value: string)
		virtual:SendTextInput(value)
		settle(12)
	end
	function io.doubleClick(at: Vector2)
		io.move(at)
		for count = 0, 1 do
			virtual:SendMouseButton(screenPoint(at), Enum.UserInputType.MouseButton1, true, count)
			settle(1)
			virtual:SendMouseButton(screenPoint(at), Enum.UserInputType.MouseButton1, false, count)
			settle(1)
		end
	end
	function io.pointerAction(at: Vector2, action: { [string]: number | Vector2 })
		io.move(at)
		virtual:SendPointerAction(at + inset, action)
		settle(30)
	end
	function io.controlWheel(at: Vector2, wheel: number)
		virtual:SendKey(true, Enum.KeyCode.LeftControl, false)
		io.pointerAction(at, { Wheel = wheel })
		virtual:SendKey(false, Enum.KeyCode.LeftControl, false)
		settle(30)
	end
	function io.shiftReturn()
		virtual:SendKey(true, Enum.KeyCode.LeftShift, false)
		virtual:SendKey(true, Enum.KeyCode.Return, false)
		settle(3)
		virtual:SendKey(false, Enum.KeyCode.Return, false)
		virtual:SendKey(false, Enum.KeyCode.LeftShift, false)
		settle(12)
	end
	return io
end

local function press(live: LiveModule, t: LiveTest, names: { string }, frames: number?)
	local hold = if frames == nil and (table.find(names, "ButtonR2") or table.find(names, "ButtonL2"))
		then 30
		else frames
	local result = HttpService:JSONDecode(live.press(names, hold))
	for _, name in names do
		if string.sub(name, 1, 5) == "Stick" then
			local delivered = false
			for _, entry in result.input do
				local stick = if string.sub(name, 1, 6) == "Stick2" then "Thumbstick2" else "Thumbstick1"
				delivered = delivered or string.find(entry, "Gamepad1:" .. stick .. ":", 1, true) ~= nil
			end
			t.check("native gamepad stick input delivered " .. name, delivered, result.input)
		elseif string.sub(name, 1, 4) == "DPad" or string.sub(name, 1, 6) == "Button" then
			t.check(
				"native gamepad input delivered " .. name,
				table.find(result.input, "Gamepad1:" .. name) ~= nil,
				result.input
			)
		end
	end
end

local function point(values: { read [string]: unknown }, name: string): Vector2
	local at = values[name] :: { number }?
	assert(at, "missing native point " .. name)
	return Vector2.new(at[1], at[2])
end

return { centre = centre, gui = gui, point = point, pointer = pointer, press = press, settle = settle }
