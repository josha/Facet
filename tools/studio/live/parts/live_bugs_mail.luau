--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local centre = Kit.centre
type MailRow = typeof(require("@repo/tools/typecheck/live").MailRow)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

local function pointer(t: LiveTest)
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
		shield.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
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
	local mouse = {}
	function mouse.move(at: Vector2)
		virtual:SendMousePosition(at + inset)
		t.settle(1)
	end
	function mouse.drag(from: Vector2, to: Vector2, steps: number?, releaseHold: number?)
		local count = steps or 12
		virtual:SendMousePosition(from + inset)
		t.settle(2)
		virtual:SendMouseButton(from + inset, Enum.UserInputType.MouseButton1, true)
		t.settle(2)
		for index = 1, count do
			local at = from:Lerp(to, index / count)
			virtual:SendMousePosition(at + inset)
			t.settle(1)
		end
		if releaseHold then
			t.settle(releaseHold)
		end
		virtual:SendMouseButton(to + inset, Enum.UserInputType.MouseButton1, false)
		t.settle(4)
	end
	function mouse.click(at: Vector2)
		mouse.drag(at, at, 1)
	end
	function mouse.key(key: Enum.KeyCode)
		virtual:SendKey(true, key, false)
		t.settle(2)
		virtual:SendKey(false, key, false)
		t.settle(4)
	end
	mouse.virtual = virtual
	mouse.inset = inset
	return mouse
end

add("mail-row-grip", {}, function(t: LiveTest)
	local mouse = pointer(t)
	local value = {}
	local demo = t.scenario("collection_demo")
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		local seed: { MailRow } = {}
		for index = 1, 30 do
			seed[index] = {
				id = "m" .. index,
				from = "Sender " .. index,
				subject = "Subject " .. index,
				preview = "Preview " .. index,
				read = false,
				flagged = false,
			}
		end
		value.built = demo(t.context(UI, Host, Compose, env), {
			name = "Mail_list",
			title = "Mail",
			rows = seed,
			count = 30,
			actions = true,
			mail = true,
			list = true,
		})
		return value.built.screen()
	end, { frames = 20, motionLevel = "normal" })
	local function read(): { [string]: boolean }
		return value.built.report().read
	end
	local row = t.maybe(t.find(stage, "Row_m1"), "Frame")
	local grip = row and t.find(row, "SwipeGrip")
	local mail = row and t.find(row, "Item_m1")
	t.check("row m1, its grip and its content Button exist", row ~= nil and grip ~= nil and mail ~= nil)
	if not (row and grip and mail) then
		return
	end
	t.check(
		"the grip is not a selection stop",
		t.as(grip, "TextButton").Selectable == false,
		t.as(grip, "TextButton").Selectable
	)
	t.check(
		"the content Button stays a selection stop",
		t.as(mail, "TextButton").Selectable == true,
		t.as(mail, "TextButton").Selectable
	)
	local at = centre(row)
	local hits = (game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(
		at.X,
		at.Y
	)
	t.check("a press on the row lands on the grip first", hits[1] == grip, hits[1] and hits[1]:GetFullName())
	local x = row.AbsolutePosition.X
	local w = row.AbsoluteSize.X
	mouse.drag(Vector2.new(x + w * 0.8, at.Y), Vector2.new(x + w * 0.8 - 160, at.Y))
	t.settle(20)
	local tray = row:FindFirstChild("trailing") :: GuiObject?
	t.check(
		"a real left drag opens the trailing tray of m1",
		tray ~= nil and tray.Visible and tray.AbsoluteSize.X > 40,
		tray and tray.AbsoluteSize
	)
	t.check("the drag does not mark m1 read", read().m1 ~= true, read())
	mouse.click(at)
	t.settle(20)
	t.check(
		"a tap on the open row closes the tray",
		tray == nil or not tray.Visible or tray.AbsoluteSize.X < 1,
		tray and tray.AbsoluteSize
	)
	t.check("the closing tap does not mark m1 read", read().m1 ~= true, read())
	local second = t.get(stage, "Row_m2", "Frame")
	mouse.click(centre(second))
	t.settle(8)
	t.check("a tap on m2 marks it read through the grip", read().m2 == true, read())
	local third = t.get(stage, "Item_m3", "TextButton")
	GuiService.SelectedObject = third
	t.settle(4)
	mouse.key(Enum.KeyCode.Return)
	t.check("Return on the selected content Button marks m3 read", read().m3 == true, read())
	t.check("the selection stays on the content Button", GuiService.SelectedObject == third, GuiService.SelectedObject)
	GuiService.SelectedObject = nil
end)

add("mail-row-touch-pan", {}, function(t: LiveTest)
	t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch, restore = "xbox" })
	local mouse = pointer(t)
	local value = {}
	local demo = t.scenario("collection_demo")
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		local seed: { MailRow } = {}
		for index = 1, 30 do
			seed[index] = {
				id = "m" .. index,
				from = "Sender " .. index,
				subject = "Subject " .. index,
				preview = "Preview " .. index,
				read = false,
				flagged = false,
			}
		end
		value.built = demo(t.context(UI, Host, Compose, env), {
			name = "Mail_list",
			title = "Mail",
			rows = seed,
			count = 30,
			actions = true,
			mail = true,
			list = true,
		})
		return value.built.screen()
	end, { frames = 20, motionLevel = "normal" })
	local function read(): { [string]: boolean }
		return value.built.report().read
	end
	local kinds: { string } = {}
	local watch = UserInputService.InputBegan:Connect(function(input)
		table.insert(kinds, input.UserInputType.Name)
	end)
	local row = t.get(stage, "Row_m2", "GuiObject")
	local body: ScrollingFrame?
	for _, node: Instance in stage:GetDescendants() do
		if node:IsA("ScrollingFrame") and row:IsDescendantOf(node) then
			body = node
		end
	end
	t.check("the mail list is a native ScrollingFrame", body ~= nil)
	if not body then
		watch:Disconnect()
		return
	end
	local at = centre(row)
	local before = body.CanvasPosition.Y
	mouse.drag(at, at - Vector2.new(0, 200), 16)
	t.settle(30)
	t.note("input types seen", kinds)
	t.note("canvas before and after the pan", { before, body.CanvasPosition.Y })
	t.check("the pan arrives as touch", table.find(kinds, "Touch") ~= nil, kinds)
	t.check("a vertical touch pan over the rows scrolls the list", body.CanvasPosition.Y > before + 40, {
		before = before,
		after = body.CanvasPosition.Y,
	})
	t.check("the pan marks no row read", read().m2 ~= true, read())
	local tray = row:FindFirstChild("trailing") :: GuiObject?
	t.check("the pan opens no tray", tray == nil or tray.AbsoluteSize.X < 1, tray and tray.AbsoluteSize)
	t.stable(row, 12, 600)
	body.CanvasPosition = Vector2.zero
	t.stable(row, 12, 600)
	t.near("the list rests at its start before the horizontal drag", body.CanvasPosition.Y, 0, 0.5)
	local other = t.get(stage, "Row_m3", "GuiObject")
	local x, w = other.AbsolutePosition.X, other.AbsoluteSize.X
	local y = centre(other).Y
	mouse.drag(Vector2.new(x + w * 0.8, y), Vector2.new(x + w * 0.4, y), 16, 20)
	t.settle(20)
	t.check("the tray-opening drag retains row m3", t.find(stage, "Row_m3") == other)
	local opened = other:FindFirstChild("trailing") :: GuiObject?
	t.check(
		"a horizontal touch drag opens the trailing tray",
		opened ~= nil and opened.AbsoluteSize.X > 40,
		opened and opened.AbsoluteSize
	)
	t.check("the horizontal touch drag does not mark m3 read", read().m3 ~= true, read())
	mouse.click(centre(other))
	t.settle(20)
	t.check(
		"a touch tap on the open row closes the tray",
		opened == nil or opened.AbsoluteSize.X < 1,
		opened and opened.AbsoluteSize
	)
	t.check("the closing touch tap does not mark m3 read", read().m3 ~= true, read())
	local fourth = t.get(stage, "Row_m4", "GuiBase2d")
	local below = fourth.AbsolutePosition.Y
		+ fourth.AbsoluteSize.Y
		- (body.AbsolutePosition.Y + body.AbsoluteWindowSize.Y)
	if below > 0 then
		body.CanvasPosition = Vector2.new(0, body.CanvasPosition.Y + below)
		t.stable(fourth, 12, 600)
	end
	t.inside("row m4 is whole inside the list window before the tap", fourth, body)
	local spot = centre(t.as(fourth, "GuiObject"))
	local top = (game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):GetGuiObjectsAtPosition(
		spot.X,
		spot.Y
	)[1]
	t.check("the tap point on m4 is its grip", top == t.find(fourth, "SwipeGrip"), top and top:GetFullName())
	mouse.click(spot)
	t.settle(10)
	t.check("a touch tap on m4 marks it read through the grip", read().m4 == true, read())
	watch:Disconnect()
end)

return { cases = cases, pointer = pointer }
