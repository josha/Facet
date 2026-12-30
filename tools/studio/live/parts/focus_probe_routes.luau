--!strict
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")
type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local function add(id: string, run: (LiveTest) -> ())
	local case: Case = { id = id, contracts = {}, run = run, probe = true }
	table.insert(cases, case)
end

local function live(): LiveModule
	return (require :: (Instance) -> LiveModule)(storage:WaitForChild("FacetLive"))
end

local function box(
	Host: RobloxHost,
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	selectable: boolean?
): Frame
	return Host.Frame {
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		Selectable = selectable ~= false,
		BackgroundTransparency = 0.5,
	}
end

local function move(t: LiveTest, from: GuiObject, key: string): string
	GuiService.SelectedObject = from
	t.settle(3)
	live().press({ key })
	local now = GuiService.SelectedObject
	return if now then now.Name else "nil"
end

local function each(t: LiveTest, from: GuiObject, keys: { string }, label: string)
	for _, key in keys do
		t.note(`{label} {key}`, move(t, from, key))
	end
end

add("F1-overlap-vs-near", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Source", 300, 600, 600, 44),
			box(Host, "NearOutOfSpan", 100, 520, 44, 44),
			box(Host, "FarInSpan", 500, 200, 300, 44),
		}
	end, { size = Vector2.new(1200, 800) })
	local source = t.get(world, "Source", "Frame")
	each(t, source, { "StickUp" }, "stick from Source")
	GuiService.SelectedObject = nil
end)

add("F2-m2-with-control-frames", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Lap", 71, 272, 633, 44),
			box(Host, "Tilt", 164, 402, 392, 44),
			box(Host, "Rear", 17, 480, 44, 190),
			box(Host, "Boost", 17, 700, 687, 44),
		}
	end, { size = Vector2.new(1542, 900) })
	each(t, t.get(world, "Boost", "Frame"), { "StickUp", "Up" }, "from Boost")
	each(t, t.get(world, "Rear", "Frame"), { "StickUp", "StickDown", "StickRight", "DPadRight", "Down" }, "from Rear")
	GuiService.SelectedObject = nil
end)

add("F3-stick-honours-links", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "A", 100, 100, 100, 44),
			box(Host, "B", 300, 100, 100, 44),
			box(Host, "C", 100, 300, 100, 44),
		}
	end, { size = Vector2.new(800, 600) })
	local a, c = t.get(world, "A", "Frame"), t.get(world, "C", "Frame")
	a.NextSelectionRight = a
	each(t, a, { "StickRight", "DPadRight", "Right" }, "A self-linked right")
	a.NextSelectionRight = c
	each(t, a, { "StickRight", "DPadRight", "Right" }, "A linked right to C")
	a.NextSelectionRight = nil :: never
	GuiService.SelectedObject = nil
end)

add("F4-drag-detector-phantom", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Top", 100, 100, 300, 44),
			Host.Frame {
				Name = "Track",
				Position = UDim2.fromOffset(100, 250),
				Size = UDim2.fromOffset(300, 44),
				Selectable = false,
				Host.UIDragDetector { Name = "Drag" },
			},
			box(Host, "Bottom", 100, 400, 300, 44),
		}
	end, { size = Vector2.new(800, 600) })
	local top = t.get(world, "Top", "Frame")
	t.note("detector enabled: Down from Top", move(t, top, "DPadDown"))
	t.get(world, "Drag", "UIDragDetector").Enabled = false
	t.settle(3)
	t.note("detector disabled: Down from Top", move(t, top, "DPadDown"))
	GuiService.SelectedObject = nil
end)

add("F5-selection-group-column", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Tilt", 164, 402, 392, 44),
			Host.Frame {
				Name = "Column",
				Position = UDim2.fromOffset(17, 480),
				Size = UDim2.fromOffset(687, 264),
				BackgroundTransparency = 1,
				SelectionGroup = true,
				box(Host, "Rear", 0, 0, 44, 190),
				box(Host, "Boost", 0, 220, 687, 44),
			},
		}
	end, { size = Vector2.new(1542, 900) })
	local boost = t.get(world, "Boost", "Frame")
	t.note("group Escape: Up from Boost", move(t, boost, "StickUp"))
	t.note("group Escape: DPad Up from Boost (send pad_key 18 now)", "manual")
	t.get(world, "Column", "Frame").SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	t.note("group Stop: Up from Rear", move(t, t.get(world, "Rear", "Frame"), "StickUp"))
	t.get(world, "Column", "Frame").NextSelectionUp = t.get(world, "Tilt", "Frame")
	t.note("NextSelectionUp on the group frame: Up from Rear", move(t, t.get(world, "Rear", "Frame"), "StickUp"))
	GuiService.SelectedObject = nil
end)

add("F6-offscreen-scroll-child", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		local rows: { Frame } = {}
		for index = 1, 12 do
			table.insert(rows, box(Host, `Row{index}`, 0, (index - 1) * 60, 300, 44))
		end
		return Host.ScrollingFrame {
			Name = "Scroller",
			Size = UDim2.fromOffset(320, 200),
			CanvasSize = UDim2.fromOffset(0, 720),
			table.unpack(rows),
		}
	end, { size = Vector2.new(800, 600) })
	local scroller = t.get(world, "Scroller", "ScrollingFrame")
	t.note("Down from Row3 (Row4 partly clipped)", move(t, t.get(world, "Row3", "Frame"), "DPadDown"))
	t.note("CanvasPosition after", scroller.CanvasPosition.Y)
	GuiService.SelectedObject = t.get(world, "Row12", "Frame")
	t.settle(5)
	t.note(
		"select off-screen Row12 -> SelectedObject",
		if GuiService.SelectedObject then GuiService.SelectedObject.Name else "nil"
	)
	t.note("CanvasPosition after selecting Row12", scroller.CanvasPosition.Y)
	GuiService.SelectedObject = nil
end)

add("F7-rotated-and-canvasgroup", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Top", 200, 100, 300, 44),
			Host.Frame {
				Name = "Rotated",
				Position = UDim2.fromOffset(200, 250),
				Size = UDim2.fromOffset(300, 44),
				Rotation = 20,
				Selectable = true,
			},
			Host.CanvasGroup {
				Name = "Group",
				Position = UDim2.fromOffset(200, 400),
				Size = UDim2.fromOffset(300, 60),
				box(Host, "InGroup", 0, 8, 300, 44),
			},
		}
	end, { size = Vector2.new(800, 600) })
	local top = t.get(world, "Top", "Frame")
	t.note("Down from Top", move(t, top, "DPadDown"))
	t.note("Down from Rotated", move(t, t.get(world, "Rotated", "Frame"), "DPadDown"))
	GuiService.SelectedObject = nil
end)

add("F8-sink-context-on-dpad-and-stick", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "A", 100, 100, 100, 44),
			box(Host, "B", 300, 100, 100, 44),
		}
	end, { size = Vector2.new(800, 600) })
	local heard = 0
	local context = Instance.new("InputContext")
	context.Priority = 250
	context.Sink = false
	local action = Instance.new("InputAction")
	action.Type = Enum.InputActionType.Direction2D
	action.Parent = context
	local binding = Instance.new("InputBinding")
	binding.KeyCode = Enum.KeyCode.Thumbstick1
	binding.Parent = action
	action.StateChanged:Connect(function()
		heard += 1
	end)
	context.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	t.note("Sink=false stick right from A", move(t, t.get(world, "A", "Frame"), "StickRight"))
	t.note("Sink=false Direction2D events", heard)
	context.Sink = true
	heard = 0
	t.note("Sink=true stick right from A", move(t, t.get(world, "A", "Frame"), "StickRight"))
	t.note("Sink=true Direction2D events", heard)
	context:Destroy()
	GuiService.SelectedObject = nil
end)

add("F9-arrow-keys-drive-engine", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "A", 100, 100, 100, 44),
			box(Host, "B", 300, 100, 100, 44),
		}
	end, { size = Vector2.new(800, 600) })
	t.note("Right arrow from A", move(t, t.get(world, "A", "Frame"), "Right"))
	GuiService.SelectedObject = nil
end)

add("F10-l1-r1-with-selection", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Host.Frame {
				Name = "G1",
				Size = UDim2.fromOffset(300, 60),
				SelectionGroup = true,
				box(Host, "A", 0, 0, 100, 44),
			},
			Host.Frame {
				Name = "G2",
				Position = UDim2.fromOffset(400, 0),
				Size = UDim2.fromOffset(300, 60),
				SelectionGroup = true,
				box(Host, "B", 0, 0, 100, 44),
			},
		}
	end, { size = Vector2.new(800, 600) })
	t.note("ButtonL1 from A", move(t, t.get(world, "A", "Frame"), "ButtonL1"))
	GuiService.SelectedObject = nil
end)

add("E1-input-actions-while-selected", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "A", 300, 100, 100, 44),
		}
	end, { size = Vector2.new(800, 600) })
	local a = t.get(world, "A", "Frame")
	a.NextSelectionLeft = a
	local heard: { [string]: number } = {}
	local context = Instance.new("InputContext")
	context.Priority = 10000
	context.Sink = true
	for _, key in { Enum.KeyCode.Thumbstick1, Enum.KeyCode.DPadLeft, Enum.KeyCode.ButtonL1 } do
		local action = Instance.new("InputAction")
		action.Type = if key == Enum.KeyCode.Thumbstick1
			then Enum.InputActionType.Direction2D
			else Enum.InputActionType.Bool
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
		action.StateChanged:Connect(function()
			heard[key.Name] = (heard[key.Name] or 0) + 1
		end)
		action.Parent = context
	end
	context.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	for _, key in { "StickLeft", "DPadLeft", "ButtonL1" } do
		move(t, a, key)
	end
	t.note("selected: action events by key", heard)
	table.clear(heard)
	GuiService.SelectedObject = nil
	t.settle(3)
	live().press({ "StickLeft", "DPadLeft" })
	t.note("nothing selected: action events by key", heard)
	context:Destroy()
	GuiService.SelectedObject = nil
end)

add("E2-wired-candidates-first", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "A", 16, 100, 741, 44),
			box(Host, "B", 16, 154, 741, 44),
			box(Host, "X", 1100, 242, 62, 50),
		}
	end, { size = Vector2.new(1200, 800) })
	local a, x = t.get(world, "A", "Frame"), t.get(world, "X", "Frame")
	t.note("plain: Down from A", move(t, a, "DPadDown"))
	local signals: { [string]: RBXScriptSignal } = {
		SelectionGained = x.SelectionGained,
		SelectionLost = x.SelectionLost,
		SelectionChanged = x.SelectionChanged,
		InputBegan = x.InputBegan,
	}
	for _, signal in { "SelectionGained", "SelectionLost", "SelectionChanged", "InputBegan" } do
		local connection = signals[signal]:Connect(function() end)
		t.note(`X has {signal}: Down from A`, move(t, a, "DPadDown"))
		t.note(`X has {signal}: stick Down from A`, move(t, a, "StickDown"))
		connection:Disconnect()
	end
	GuiService.SelectedObject = nil
end)

return { box = box, cases = cases, each = each, move = move }
