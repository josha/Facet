--!strict
type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")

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

add("F12-out-of-beam-alignment", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "S", 100, 500, 100, 44),
			box(Host, "Near", 430, 250, 40, 44),
			box(Host, "Aligned", 1030, 200, 40, 44),
		}
	end, { size = Vector2.new(1200, 800) })
	t.note("Right from S: Near (40 deg) or Aligned (18 deg)", move(t, t.get(world, "S", "Frame"), "DPadRight"))
	GuiService.SelectedObject = nil
end)

add("F12-sweep", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "S", 100, 400, 100, 44),
			box(Host, "A", 0, 0, 10, 10),
			box(Host, "B", 0, 0, 10, 10),
			box(Host, "C", 0, 0, 10, 10),
		}
	end, { size = Vector2.new(1400, 900) })
	local source = t.get(world, "S", "Frame")
	local frames = { t.find(world, "A"), t.find(world, "B"), t.find(world, "C") }
	for _, node in { source, table.unpack(frames) } do
		t.as(node, "Frame").SelectionGained:Connect(function() end)
	end
	local options: {
		view: string?,
		seed: number?,
		count: number?,
		pairs: boolean?,
		grid: { b: { number }, ys: { number }, xs: { number }, size: { number } }?,
	} = shared.FacetFocusSweep
		or {}
	local view = options.view or "right"
	local key = if view == "left" then "DPadLeft" elseif view == "down" then "DPadDown" else "DPadRight"
	local function place(node: GuiObject, x: number, y: number, w: number, h: number)
		if view == "left" then
			x = 1400 - x - w
		elseif view == "down" then
			x, y, w, h = y * 0.65, x * 0.65, h * 0.65, w * 0.65
		end
		node.Position = UDim2.fromOffset(x, y)
		node.Size = UDim2.fromOffset(w, h)
	end
	place(source, 100, 400, 100, 44)
	local random = Random.new(options.seed or 12)
	local trials: { { [string]: { number } | string } } = {}
	local count = options.count or 90
	local used = options.pairs and 2 or 3
	local third = t.as(frames[3], "Frame")
	third.Visible = used == 3
	for trial = 1, count do
		local rects: { [string]: { number } | string } = {}
		for index = 1, used do
			local node = frames[index]
			local w, h = random:NextInteger(30, 220), random:NextInteger(30, 140)
			local x = random:NextInteger(210, 1300 - w)
			local y
			if trial % 3 == 0 and index == 1 then
				y = random:NextInteger(400 - h + 1, 443)
			else
				repeat
					y = random:NextInteger(10, 880 - h)
				until y + h <= 400 or y >= 444
			end
			place(t.as(node, "Frame"), x, y, w, h)
			rects[t.as(node, "Frame").Name] = { x, y, w, h }
		end
		t.settle(2)
		rects.pick = move(t, source, key)
		table.insert(trials, rects)
	end
	local grid = options.grid
	if grid then
		table.clear(trials)
		third.Visible = false
		place(t.as(frames[2], "GuiObject"), table.unpack(grid.b))
		for y = grid.ys[1], grid.ys[2], grid.ys[3] do
			for x = grid.xs[1], grid.xs[2], grid.xs[3] do
				place(t.as(frames[1], "GuiObject"), x, y, grid.size[1], grid.size[2])
				t.settle(2)
				local trial: { [string]: { number } | string } =
					{ A = { x, y, grid.size[1], grid.size[2] }, B = grid.b, pick = move(t, source, key) }
				table.insert(trials, trial)
			end
		end
	end
	t.note(`trials (S = 100,400,100,44; canonical Right; view {view})`, trials)
	GuiService.SelectedObject = nil
end)

add("F14-scroll-strip-vs-its-tabs", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Above", 200, 200, 100, 44),
			box(Host, "Left", 0, 420, 100, 44),
			box(Host, "Side", 0, 303, 100, 44),
			Host.ScrollingFrame {
				Name = "Strip",
				Position = UDim2.fromOffset(150, 300),
				Size = UDim2.fromOffset(500, 50),
				CanvasSize = UDim2.fromOffset(500, 0),
				Selectable = true,
				box(Host, "T1", 10, 3, 80, 44),
				box(Host, "T2", 100, 3, 80, 44),
				box(Host, "T3", 190, 3, 80, 44),
			},
		}
	end, { size = Vector2.new(1000, 700) })
	local strip = t.get(world, "Strip", "ScrollingFrame")
	local seen: { string } = {}
	local watch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local now = GuiService.SelectedObject
		table.insert(seen, if now then now.Name else "nil")
	end)
	local function run(label: string)
		for _, spec in { { "Above", "DPadDown" }, { "Left", "DPadRight" }, { "Side", "DPadRight" } } do
			table.clear(seen)
			local landed = move(t, t.get(world, spec[1], "Frame"), spec[2])
			t.note(`{label}: {spec[2]} from {spec[1]}`, { landed = landed, sequence = table.clone(seen) })
		end
	end
	run("strip unwired, tabs unwired, tabs inset 3")
	for _, name in { "T1", "T2", "T3" } do
		t.get(world, name, "Frame").SelectionGained:Connect(function() end)
	end
	run("strip unwired, tabs wired, tabs inset 3")
	for _, name in { "T1", "T2", "T3" } do
		local tab = t.get(world, name, "Frame")
		tab.Position = UDim2.fromOffset(tab.Position.X.Offset, 0)
		tab.Size = UDim2.fromOffset(80, 50)
	end
	run("strip unwired, tabs wired, tabs fill")
	strip.SelectionGained:Connect(function() end)
	run("strip wired, tabs wired, tabs fill")
	watch:Disconnect()
	GuiService.SelectedObject = nil
end)

add("F15-lane-is-span-or-centre-line", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "S", 100, 400, 100, 44),
			box(Host, "EdgeOverlap", 400, 350, 60, 60),
			box(Host, "CentreLine", 900, 380, 60, 60),
			box(Host, "OutNear", 260, 330, 60, 40),
		}
	end, { size = Vector2.new(1200, 800) })
	for _, name in { "S", "EdgeOverlap", "CentreLine", "OutNear" } do
		t.get(world, name, "Frame").SelectionGained:Connect(function() end)
	end
	local source = t.get(world, "S", "Frame")
	t.note("Right: EdgeOverlap (span only, near) vs CentreLine (far) vs OutNear", move(t, source, "DPadRight"))
	t.get(world, "EdgeOverlap", "Frame").Visible = false
	t.settle(2)
	t.note("Right without EdgeOverlap: CentreLine (far, in lane) vs OutNear", move(t, source, "DPadRight"))
	GuiService.SelectedObject = nil
end)

add("F16-scroll-container-in-lane-vs-control-out-of-lane", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Above", 100, 20, 300, 44),
			box(Host, "Right", 600, 120, 100, 44),
			Host.ScrollingFrame {
				Name = "Scroller",
				Position = UDim2.fromOffset(100, 100),
				Size = UDim2.fromOffset(320, 200),
				CanvasSize = UDim2.fromOffset(0, 800),
				Selectable = true,
				box(Host, "Clipped", 0, 250, 300, 44),
				box(Host, "Shown", 0, 60, 300, 44),
			},
		}
	end, { size = Vector2.new(1000, 800) })
	for _, name in { "Above", "Right", "Clipped", "Shown" } do
		t.get(world, name, "Frame").SelectionGained:Connect(function() end)
	end
	local seen: { string } = {}
	local watch = GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local now = GuiService.SelectedObject
		table.insert(seen, if now then now.Name else "nil")
	end)
	local above = t.get(world, "Above", "Frame")
	local landed = move(t, above, "DPadDown")
	t.note("Down from Above, scroller holds a visible child", { landed = landed, sequence = table.clone(seen) })
	t.get(world, "Shown", "Frame").Visible = false
	t.settle(2)
	table.clear(seen)
	landed = move(t, above, "DPadDown")
	t.note("Down from Above, scroller child only clipped", { landed = landed, sequence = table.clone(seen) })
	watch:Disconnect()
	GuiService.SelectedObject = nil
end)

add("F6b-clipped-scroll-child-from-outside", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			box(Host, "Above", 100, 20, 300, 44),
			Host.ScrollingFrame {
				Name = "Scroller",
				Position = UDim2.fromOffset(100, 100),
				Size = UDim2.fromOffset(320, 200),
				CanvasSize = UDim2.fromOffset(0, 800),
				Selectable = false,
				box(Host, "Clipped", 0, 250, 300, 44),
			},
			box(Host, "Far", 100, 700, 300, 44),
		}
	end, { size = Vector2.new(800, 800) })
	t.note(
		"Down from Above (Clipped below the window, Far visible)",
		move(t, t.get(world, "Above", "Frame"), "DPadDown")
	)
	GuiService.SelectedObject = nil
end)

add("F11-selection-image-part", function(t)
	local world = t.mount(function(_, Host: RobloxHost)
		return Host.Frame {
			Name = "Row",
			Position = UDim2.fromOffset(100, 100),
			Size = UDim2.fromOffset(600, 60),
			Selectable = true,
			Host.Frame { Name = "Part", Position = UDim2.fromOffset(300, 8), Size = UDim2.fromOffset(44, 44) },
		}
	end, { size = Vector2.new(800, 600) })
	GuiService.SelectedObject = t.get(world, "Row", "Frame")
	t.settle(5)
	local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	t.note("ring (PlayerGui.SelectionImageObject) abs rect", {
		playerGui.SelectionImageObject and playerGui.SelectionImageObject.AbsolutePosition,
	})
	GuiService.SelectedObject = nil
end)

local ALL = { "DPadDown", "DPadLeft", "DPadRight", "StickUp", "StickDown", "StickLeft", "StickRight" }

local function rowScene(t: LiveTest, inner: { { string | number } }, sibling: boolean): Instance
	return t.mount(function(_, Host: RobloxHost)
		local children: { Frame } = {}
		local nested: { Frame } = {}
		for _, item in inner do
			local node = box(
				Host,
				item[1] :: string,
				(item[2] :: number) - (if sibling then 0 else 100),
				(item[3] :: number) - (if sibling then 0 else 300),
				item[4] :: number,
				item[5] :: number
			)
			table.insert(if sibling then children else nested, node)
		end
		local row = Host.Frame {
			Name = "Row",
			Position = UDim2.fromOffset(100, 300),
			Size = UDim2.fromOffset(800, 60),
			Selectable = true,
			BackgroundTransparency = 0.5,
			table.unpack(nested),
		}
		return Host.Frame {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			row,
			box(Host, "Above", 100, 200, 800, 44),
			box(Host, "Below", 100, 400, 800, 44),
			box(Host, "LeftOut", 20, 308, 60, 44),
			box(Host, "RightOut", 920, 308, 60, 44),
			table.unpack(children),
		}
	end, { size = Vector2.new(1000, 700) })
end

local ROW_SCENES: { { name: string, inner: { { string | number } } } } = {
	{ name = "right", inner = { { "InRight", 760, 308, 108, 44 } } },
	{ name = "left", inner = { { "InLeft", 120, 308, 108, 44 } } },
	{ name = "centre", inner = { { "InCentre", 446, 308, 108, 44 } } },
	{ name = "both", inner = { { "InLeft", 120, 308, 108, 44 }, { "InRight", 760, 308, 108, 44 } } },
	{
		name = "three",
		inner = { { "InLeft", 120, 308, 108, 44 }, { "InCentre", 446, 308, 108, 44 }, { "InRight", 760, 308, 108, 44 } },
	},
	{ name = "tall", inner = { { "InTall", 760, 290, 108, 80 } } },
	{ name = "edge", inner = { { "InEdge", 860, 308, 108, 44 } } },
}

for _, sibling in { true, false } do
	for _, scene in ROW_SCENES do
		local kind = if sibling then "sibling" else "child"
		add(`F19-row-{scene.name}-{kind}`, function(t)
			local world = rowScene(t, scene.inner, sibling)
			local rects = {}
			for _, node in world:GetDescendants() do
				if node:IsA("GuiObject") and node.Selectable then
					rects[node.Name] = {
						node.AbsolutePosition.X,
						node.AbsolutePosition.Y,
						node.AbsoluteSize.X,
						node.AbsoluteSize.Y,
					}
				end
			end
			t.note("rects", rects)
			each(t, t.get(world, "Row", "Frame"), ALL, "from Row")
			for _, item in scene.inner do
				each(t, t.get(world, item[1] :: string, "Frame"), ALL, `from {item[1]}`)
			end
			each(t, t.get(world, "Above", "Frame"), { "DPadDown", "StickDown" }, "from Above")
			each(t, t.get(world, "Below", "Frame"), { "StickUp" }, "from Below")
			each(t, t.get(world, "LeftOut", "Frame"), { "DPadRight", "StickRight" }, "from LeftOut")
			each(t, t.get(world, "RightOut", "Frame"), { "DPadLeft", "StickLeft" }, "from RightOut")
			GuiService.SelectedObject = nil
		end)
	end
end

return cases
