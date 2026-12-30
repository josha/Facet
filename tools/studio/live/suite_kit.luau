--!strict
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type LiveRect = typeof(require("@repo/tools/typecheck/live").Rect)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type ThemeDefinition = typeof(require("@repo/tools/typecheck/aliases").ThemeDefinition)
type Typography = typeof(require("@repo/tools/typecheck/aliases").TypographyPatch)
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function selectedName(): string
	local selected = GuiService.SelectedObject
	return if selected then selected.Name else "nil"
end

local function overlap(a: LiveRect, b: LiveRect): boolean
	local w = math.min(a.r, b.r) - math.max(a.x, b.x)
	local h = math.min(a.b, b.b) - math.max(a.y, b.y)
	return w > 0.5 and h > 0.5
end

local function centre(node: GuiObject): Vector2
	return node.AbsolutePosition + node.AbsoluteSize / 2
end

local function partOf(root: Instance?, name: string): GuiObject?
	local node = root and (root:FindFirstChild(name) or root:FindFirstChild(name, true))
	return if node and node:IsA("GuiObject") then node else nil
end

local function layerOf(stage: Frame)
	return stage:FindFirstAncestorWhichIsA("LayerCollector")
end

local function textBox(root: Instance?): TextBox?
	if root == nil then
		return nil
	end
	if root:IsA("TextBox") then
		return root
	end
	return root:FindFirstChildWhichIsA("TextBox", true)
end

local function found(t: LiveTest, label: string, names: { string }, nodes: { read [string]: unknown }): boolean
	local missing: { string } = {}
	for _, key in names do
		if nodes[key] == nil then
			table.insert(missing, key)
		end
	end
	t.check(label, #missing == 0, missing)
	return #missing == 0
end

local function sameColor(a: unknown, b: unknown): boolean
	return typeof(a) == "Color3"
		and typeof(b) == "Color3"
		and math.abs(a.R - b.R) <= 2.5 / 255
		and math.abs(a.G - b.G) <= 2.5 / 255
		and math.abs(a.B - b.B) <= 2.5 / 255
end

local function luminance(color: Color3): number
	local function channel(value: number): number
		return if value <= 0.03928 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end

local function contrast(a: Color3, b: Color3): number
	local x, y = luminance(a), luminance(b)
	return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

local function grown(t: LiveTest, base: LiveTheme, offset: number): LiveTheme
	if offset == 0 then
		return base
	end
	local typography: { [string]: Typography } = {}
	for _, role in t.Facet.themes.TYPE_ROLES do
		local entry = base.metrics.typography[role]
		if entry then
			typography[role] = { size = entry.size + offset, font = entry.font, lineHeight = entry.lineHeight }
		end
	end
	local definition: ThemeDefinition = {
		base = base,
		identity = { id = `{base.identity.id}-plus-{offset}` },
		metrics = { typography = typography },
	}
	local package, report = t.Facet.themes.define(definition)
	return assert(package, report.errors[1] and report.errors[1].message)
end

local function gamepadWatch(): () -> { string }
	local seen: { string } = {}
	local connection = UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Gamepad1 then
			table.insert(seen, input.KeyCode.Name)
		end
	end)
	return function()
		connection:Disconnect()
		return seen
	end
end

local function add(cases: { Case })
	return function(id: string, contracts: { string }, run: (LiveTest) -> ())
		table.insert(cases, { id = id, contracts = contracts, run = run })
	end
end

local function interactive(cases: { Case })
	return function<V>(
		id: string,
		contracts: { string },
		setup: (LiveTest) -> V,
		steps: { read [string]: (LiveTest, V) -> () }
	)
		table.insert(cases, { id = id, contracts = contracts, setup = setup, steps = steps })
	end
end

local function planned(cases: { Case })
	return function<V>(
		id: string,
		contracts: { string },
		plan: string,
		setup: (LiveTest) -> V,
		steps: { read [string]: (LiveTest, V) -> () }
	)
		table.insert(cases, { id = id, contracts = contracts, plan = plan, setup = setup, steps = steps })
	end
end

local function joined<T>(groups: { { T } }): { T }
	local cases: { T } = {}
	for _, group in groups do
		table.move(group, 1, #group, #cases + 1, cases)
	end
	return cases
end

local PAD: { [string]: Enum.KeyCode } = {
	ButtonA = Enum.KeyCode.Nine,
	ButtonB = Enum.KeyCode.Zero,
	ButtonX = Enum.KeyCode.Eight,
	ButtonY = Enum.KeyCode.Seven,
	DPadDown = Enum.KeyCode.Three,
	DPadLeft = Enum.KeyCode.Two,
	DPadRight = Enum.KeyCode.Four,
	ButtonL1 = Enum.KeyCode.R,
	ButtonR1 = Enum.KeyCode.O,
	ButtonL2 = Enum.KeyCode.E,
	ButtonSelect = Enum.KeyCode.Q,
	StickUp = Enum.KeyCode.W,
	StickDown = Enum.KeyCode.S,
	StickLeft = Enum.KeyCode.A,
	StickRight = Enum.KeyCode.D,
	RightStickUp = Enum.KeyCode.I,
	RightStickDown = Enum.KeyCode.K,
	RightStickLeft = Enum.KeyCode.J,
	RightStickRight = Enum.KeyCode.L,
}

local function playerGui(): PlayerGui
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	assert(gui:IsA("PlayerGui"))
	return gui
end

local function device(t: LiveTest)
	local virtual = UserInputService:CreateVirtualInput()
	assert(virtual:IsA("VirtualInput"))
	t.check("virtual input is available", virtual ~= nil)
	local inset = GuiService:GetGuiInset()
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		local shield = Instance.new("ScreenGui")
		shield.DisplayOrder = 10000
		shield.IgnoreGuiInset = true
		local pad = Instance.new("TextButton")
		pad.Size = UDim2.fromScale(1, 1)
		pad.BackgroundTransparency = 1
		pad.Text = ""
		pad.Parent = shield
		shield.Parent = playerGui()
		t.settle(2)
		local seen: Vector3? = nil
		local watch = UserInputService.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				seen = input.Position
			end
		end)
		local probe = workspace.CurrentCamera.ViewportSize / 2 + inset
		virtual:SendMousePosition(probe)
		virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		virtual:SendMouseButton(probe, Enum.UserInputType.MouseButton1, false)
		t.settle(2)
		watch:Disconnect()
		shield:Destroy()
		if seen then
			inset = probe - Vector2.new(seen.X, seen.Y)
		end
		t.note("touch calibration inset", inset)
	end
	local io = { virtual = virtual, inset = inset }
	function io.move(at: Vector2)
		virtual:SendMousePosition(at + inset)
		t.settle(1)
	end
	function io.down(at: Vector2)
		virtual:SendMousePosition(at + inset)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(1)
	end
	function io.up(at: Vector2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(1)
	end
	function io.drag(from: Vector2, to: Vector2, steps: number?, hold: number?)
		local count = steps or 12
		virtual:SendMousePosition(from + inset)
		t.settle(2)
		virtual:SendMouseButton(from + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(hold or 2)
		for index = 1, count do
			virtual:SendMousePosition(from:Lerp(to, index / count) + inset)
			t.settle(1)
		end
		virtual:SendMouseButton(to + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(4)
	end
	function io.click(at: Vector2)
		virtual:SendMousePosition(at + inset)
		t.settle(2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(4)
	end
	function io.press(key: Enum.KeyCode, down: boolean)
		virtual:SendKey(down, key, false)
		t.settle(1)
	end
	function io.key(key: Enum.KeyCode)
		virtual:SendKey(true, key, false)
		t.settle(2)
		virtual:SendKey(false, key, false)
		t.settle(4)
	end
	function io.pad(button: string)
		local key = PAD[button]
		assert(key, "no emulator key for " .. button)
		virtual:SendKey(true, key, false)
		t.settle(3)
		virtual:SendKey(false, key, false)
		t.settle(5)
	end
	function io.warm()
		virtual:SendKey(true, PAD.ButtonL2, false)
		t.settle(3)
		virtual:SendKey(false, PAD.ButtonL2, false)
		t.settle(8)
		local previous = GuiService.SelectedObject
		local shield = Instance.new("ScreenGui")
		shield.DisplayOrder = 10000
		local pad = Instance.new("TextButton")
		pad.Size = UDim2.fromOffset(40, 40)
		pad.BackgroundTransparency = 1
		pad.Text = ""
		pad.Parent = shield
		shield.Parent = playerGui()
		t.settle(2)
		GuiService.SelectedObject = pad
		t.settle(2)
		virtual:SendKey(true, PAD.ButtonA, false)
		t.settle(3)
		virtual:SendKey(false, PAD.ButtonA, false)
		t.settle(4)
		shield:Destroy()
		GuiService.SelectedObject = previous
		t.settle(2)
	end
	function io.padHold(button: string, down: boolean)
		virtual:SendKey(down, PAD[button], false)
		t.settle(1)
	end
	function io.text(value: string)
		virtual:SendTextInput(value)
		t.settle(2)
	end
	function io.wheel(at: Vector2, delta: number)
		virtual:SendMousePosition(at + inset)
		t.settle(1)
		virtual:SendPointerAction(at + inset, { Wheel = delta })
		t.settle(4)
	end
	function io.pan(at: Vector2, delta: Vector2)
		virtual:SendMousePosition(at + inset)
		t.settle(1)
		virtual:SendPointerAction(at + inset, { Pan = delta })
		t.settle(4)
	end
	function io.pinch(at: Vector2, delta: number)
		virtual:SendMousePosition(at + inset)
		t.settle(1)
		virtual:SendPointerAction(at + inset, { Pinch = delta })
		t.settle(4)
	end
	return io
end

return {
	add = add,
	centre = centre,
	contrast = contrast,
	device = device,
	found = found,
	gamepadWatch = gamepadWatch,
	grown = grown,
	interactive = interactive,
	joined = joined,
	layerOf = layerOf,
	luminance = luminance,
	overlap = overlap,
	partOf = partOf,
	planned = planned,
	sameColor = sameColor,
	selectedName = selectedName,
	textBox = textBox,
	visibleNamed = visibleNamed,
}
