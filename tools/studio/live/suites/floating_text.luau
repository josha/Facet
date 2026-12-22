--!strict
type Facet = typeof(require("@repo/src"))
type Controls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Compose = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
type FloatingText = typeof(require("@repo/examples/blocks/floating_text"))
type Shown = { show: ((text: string, x: number, y: number) -> ())? }
type Live = {
	Facet: Facet,
	mount: (
		(Controls, Host, Compose, { runtime: Runtime }) -> Instance,
		{ frames: number, motionLevel: string }?
	) -> GuiObject,
	check: (string, boolean, unknown?) -> (),
	near: (string, number, number, number?) -> (),
	note: (string, unknown) -> (),
	settle: (number?) -> (),
}

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")

local function reference(insets: Enum.ScreenInsets): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = "FacetLiveViewportReference"
	gui.ScreenInsets = insets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60
	local pin = Instance.new("Frame")
	pin.Name = "Pin"
	pin.Size = UDim2.fromOffset(2, 2)
	pin.BorderSizePixel = 0
	pin.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui, pin
end

local POINTS = { Vector2.new(400, 300), Vector2.new(96, 64), Vector2.new(720, 520) }

local function block(t: Live, scaled: boolean)
	local floatingText = (require :: (Instance) -> FloatingText)(
		storage
			:WaitForChild("FacetBlocks")
			:WaitForChild("examples")
			:WaitForChild("blocks")
			:WaitForChild("floating_text")
	)
	local gui, pin = reference(Enum.ScreenInsets.None)
	local controls: Shown = {}
	local root = t.mount(function(UI: Controls, Host: Host, C: Compose, env: { runtime: Runtime }): Instance
		C.cleanup(function()
			gui:Destroy()
		end)
		local layer = floatingText(t.Facet, UI, {
			runtime = env.runtime,
			controls = controls,
			position = UDim2.fromOffset,
			capacity = #POINTS,
			life = 600,
		})
		local offset = Host.Frame "Offset" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.UIPadding { PaddingLeft = UDim.new(0, 24), PaddingTop = UDim.new(0, 16) },
			layer,
		}
		if scaled then
			local scale = Instance.new("UIScale")
			scale.Scale = 1.5
			scale.Parent = offset
		end
		return offset
	end, { frames = 8, motionLevel = "none" })
	local inset = GuiService:GetGuiInset()
	t.note("gui inset of this host", { x = inset.X, y = inset.Y })
	local show = controls.show
	t.check("the block set its show function", show ~= nil)
	if show == nil then
		return
	end
	for index, at in POINTS do
		pin.Position = UDim2.fromOffset(at.X, at.Y)
		show(`-{index}`, at.X, at.Y)
		t.settle(4)
		local label = root:FindFirstChild(`Float{index}`, true)
		t.check(`label {index} shows`, label ~= nil and label:IsA("GuiObject") and label.Visible)
		if label and label:IsA("GuiObject") then
			t.near(`label {index} lands on viewport x {at.X}`, label.AbsolutePosition.X, pin.AbsolutePosition.X, 1)
			t.near(`label {index} lands on viewport y {at.Y}`, label.AbsolutePosition.Y, pin.AbsolutePosition.Y, 1)
		end
	end
end

local function insets(t: Live)
	local guiNone, pinNone = reference(Enum.ScreenInsets.None)
	local guiCore, pinCore = reference(Enum.ScreenInsets.CoreUISafeInsets)
	local toLocal: (x: number, y: number) -> (number, number)
	local dot: Frame
	t.mount(function(UI: Controls, Host: Host, C: Compose): Instance
		C.cleanup(function()
			guiNone:Destroy()
			guiCore:Destroy()
		end)
		dot = Host.Frame "Dot" { Size = UDim2.fromOffset(2, 2), BorderSizePixel = 0 }
		local layer = UI.ZStack "Layer" { UI.fill(), dot }
		toLocal = UI.viewportPoint(layer)
		return layer
	end, { frames = 8, motionLevel = "none" })
	local inset = GuiService:GetGuiInset()
	t.note("gui inset of this host", { x = inset.X, y = inset.Y })
	for _, at in POINTS do
		pinNone.Position = UDim2.fromOffset(at.X, at.Y)
		pinCore.Position = UDim2.fromOffset(at.X, at.Y)
		local x, y = toLocal(at.X, at.Y)
		dot.Position = UDim2.fromOffset(x, y)
		t.settle(4)
		t.near(`viewport x {at.X} matches a full-screen pin`, dot.AbsolutePosition.X, pinNone.AbsolutePosition.X, 1)
		t.near(`viewport y {at.Y} matches a full-screen pin`, dot.AbsolutePosition.Y, pinNone.AbsolutePosition.Y, 1)
		t.near(
			`an inset ScreenGui shifts its content by the inset, x {at.X}`,
			pinCore.AbsolutePosition.X - pinNone.AbsolutePosition.X,
			inset.X,
			1
		)
		t.near(
			`an inset ScreenGui shifts its content by the inset, y {at.Y}`,
			pinCore.AbsolutePosition.Y - pinNone.AbsolutePosition.Y,
			inset.Y,
			1
		)
	end
end

return {
	{
		id = "block-lands-on-the-viewport-pixel",
		contracts = { "UI.viewportPoint", "UI.Text", "UI.ZStack" },
		run = function(t: Live)
			block(t, false)
		end,
	},
	{
		id = "block-lands-under-a-scale",
		contracts = { "UI.viewportPoint", "UI.Text", "UI.ZStack" },
		run = function(t: Live)
			block(t, true)
		end,
	},
	{
		id = "viewport-point-under-safe-area-insets",
		contracts = { "UI.viewportPoint" },
		run = insets,
	},
}
