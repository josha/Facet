--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local loadDemo: (Instance) -> typeof(require("@repo/examples/facet-lab/src/drag_drop_demo")) = require
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Touch = require(game:GetService("ReplicatedStorage").FacetLive.parts.mobile_regressions_touch)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type RowActionsSpec = typeof(require("@repo/tools/typecheck/aliases").RowActionsSpec)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local pointer = Touch.pointer
local cases: { Case } = Kit.joined({ Touch.cases })

local function register(case: Case)
	table.insert(cases, case)
end

register({
	id = "hud-collapse-content",
	run = function(t: LiveTest)
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				Position = UDim2.fromOffset(0, 200),
				Size = UDim2.fromOffset(200, 100),
				gap = 8,
				padding = 0,
				topbar = false,
				UI.Region "Tasks" {
					zone = "left",
					rank = 1,
					Host.Frame "TasksFull" { Size = UDim2.fromOffset(240, 130) },
					Host.Frame "TasksChip" { Size = UDim2.fromOffset(90, 30) },
				},
			}
		end, { size = Vector2.new(390, 740), motionLevel = "normal", environment = { preferredInput = "Touch" } })
		local full = t.get(stage, "TasksFull", "Frame")
		local home = full.Parent
		local virtual, inset = pointer(t)
		local function click(at: Vector2)
			virtual:SendMousePosition(at + inset)
			t.settle(2)
			virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, false)
		end
		local expand = t.get(stage, "Expand", "TextButton")
		click(expand.AbsolutePosition + expand.AbsoluteSize / 2)
		t.settle(40)
		local modal = t.find(stage, "ExpandModal")
		t.check("expanded HUD owns the full content", modal ~= nil and full:IsDescendantOf(modal))
		click(Vector2.new(350, 650))
		t.settle(1)
		t.check("closing HUD retains content during its fade", modal ~= nil and full:IsDescendantOf(modal))
		t.settle(50)
		t.check("closed HUD returns content home", full.Parent == home)
		t.check("closed HUD removes its modal and scrim", t.find(stage, "ExpandModal") == nil)
	end,
})

register({
	id = "swipe-action-stretch",
	run = function(t: LiveTest)
		t.device({ device = "iphone_14", input = Enum.PreferredInput.Touch })
		local stage = t.mount(function(UI: FacetControls)
			local spec: RowActionsSpec = {
				Position = UDim2.fromOffset(12, 240),
				Size = UDim2.fromOffset(360, 56),
				content = UI.Text { text = "Message", Size = UDim2.fromScale(1, 1) },
				trailing = { { id = "delete", label = "Delete", role = "destructive", onActivate = function() end } },
			}
			return UI.RowActions "Row"(spec)
		end, { size = Vector2.new(390, 740), environment = { preferredInput = "Touch" } })
		local virtual, inset = pointer(t)
		local row = t.get(stage, "Row", "GuiBase2d")
		local at = row.AbsolutePosition + Vector2.new(300, 28)
		virtual:SendMousePosition(at + inset)
		t.settle(2)
		virtual:SendMouseButton(at + inset, Enum.UserInputType.MouseButton1, true)
		for index = 1, 12 do
			virtual:SendMousePosition(at + inset - Vector2.new(index * 10, 0))
			t.settle(1)
		end
		t.settle(3)
		local tray = t.get(row, "trailing", "GuiBase2d")
		local button = t.get(tray, "delete", "GuiBase2d")
		t.check("swipe reveals more than the action's base width", tray.AbsoluteSize.X >= 110, tray.AbsoluteSize.X)
		t.check(
			"action fills the revealed width",
			math.abs(button.AbsoluteSize.X - tray.AbsoluteSize.X) <= 1,
			{ button.AbsoluteSize.X, tray.AbsoluteSize.X }
		)
		virtual:SendMouseButton(at + inset - Vector2.new(120, 0), Enum.UserInputType.MouseButton1, false)
	end,
})

register({
	id = "topbar-regions-side-by-side",
	run = function(t: LiveTest)
		t.mount(function(UI: FacetControls, Host: RobloxHost)
			return UI.Composition "Hud" {
				gap = 8,
				padding = 0,
				UI.Region "Objective" {
					zone = "topbar",
					rank = 2,
					Host.Frame "ObjectiveFull" { Size = UDim2.fromOffset(120, 32) },
				},
				UI.Region "Timer" {
					zone = "topbar",
					rank = 1,
					Host.Frame "TimerFull" { Size = UDim2.fromOffset(90, 32) },
				},
			}
		end)
		t.settle(6)
		local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
		local strip = playerGui:FindFirstChild("CompositionTopbar")
		t.check(
			"the strip rides the Roblox top bar",
			strip ~= nil and strip:IsA("ScreenGui") and strip.ScreenInsets == Enum.ScreenInsets.TopbarSafeInsets,
			GuiService.TopbarInset
		)
		if not strip then
			return
		end
		local first, second =
			t.rect(t.get(strip, "ObjectiveFull", "GuiBase2d")), t.rect(t.get(strip, "TimerFull", "GuiBase2d"))
		t.note("topbar regions", { first, second })
		t.check("both topbar regions keep their full form", first.w == 120 and second.w == 90, { first, second })
		t.check(
			"topbar regions sit on one row",
			math.abs((first.y + first.h / 2) - (second.y + second.h / 2)) <= 1,
			{ first, second }
		)
		t.check(
			"the second region starts after the first with the gap",
			math.abs(second.x - (first.r + 8)) <= 1,
			{ first, second }
		)
	end,
})

register({
	id = "word-game-pixel-captions",
	run = function(t: LiveTest)
		for _, width in { 350, 390, 844 } do
			local theme = assert((require(game.ReplicatedStorage.FacetThemes.pixel_quest).build(t.Facet.themes)))
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
				local ctx = t.context(UI, Host, C, env)
				ctx.theme = env.theme
				local built = assert(ctx.load)("example", "05_word_game").build(ctx)
				assert(type(built) == "table")
				return built.screen()
			end, { theme = theme, size = Vector2.new(width, 620), frames = 60 })
			local keys = t.get(stage, "kb", "Frame")
			for _, key in keys:GetDescendants() do
				if key:IsA("TextButton") and string.match(key.Name, "^key_%u$") then
					local label = t.maybe(t.find(key, "Label"), "TextLabel")
					t.check(
						width .. " " .. key.Name .. " shows its letter",
						label and label.TextFits and label.TextBounds.X > 0,
						label and { label.AbsoluteSize, label.TextBounds }
					)
				end
			end
			local page = t.get(stage, "page", "ScrollingFrame")
			page.CanvasPosition = Vector2.new(0, 10000)
			t.settle(30)
			local restart = t.find(stage, "Restart")
			t.inside(width .. " restart can scroll fully into view", t.as(restart, "TextButton"), page)
			t.cleanup()
		end
	end,
})

register({
	id = "colour-format-layout",
	run = function(t: LiveTest)
		for _, width in { 350, 390, 844 } do
			local open: BooleanCell
			local stage = t.mount(function(UI: FacetControls, _, C: ComposeModule)
				open = C.cell(false)
				return UI.ColorPicker "Colour" {
					value = C.cell(Color3.fromRGB(171, 205, 109)),
					isPresented = open,
					modes = { "spectrum", "sliders" },
				}
			end, { size = Vector2.new(width, 740), frames = 90, environment = { preferredInput = "Touch" } })
			local virtual, inset = pointer(t)
			open:set(true)
			t.settle(90)
			local panel, body = t.maybe(t.find(stage, "Panel"), "GuiObject"), t.get(stage, "Body", "GuiObject")
			local at, size, bodyAt = assert(panel).AbsolutePosition, assert(panel).AbsoluteSize, body.AbsolutePosition
			for _, format in { "hsv", "hex", "rgb", "hex", "hsv", "rgb" } do
				local button = t.get(assert(t.find(stage, "Format")), format, "TextButton")
				local point = button.AbsolutePosition + button.AbsoluteSize / 2 + inset
				virtual:SendMousePosition(point)
				virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
				t.settle(1)
				virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
				local shift = 0
				for _ = 1, 25 do
					RunService.RenderStepped:Wait()
					shift = math.max(
						shift,
						(assert(panel).AbsolutePosition - at).Magnitude,
						(assert(panel).AbsoluteSize - size).Magnitude,
						(body.AbsolutePosition - bodyAt).Magnitude
					)
				end
				t.check(
					width .. " " .. format .. " selected by pointer",
					t.get(stage, "Colour", "Frame"):GetAttribute("format") == format
				)
				t.check(width .. " " .. format .. " keeps panel and spectrum still", shift <= 1, shift)
			end
			t.cleanup()
		end
	end,
})

register({
	id = "drag-demo-status-layout",
	run = function(t: LiveTest)
		for _, size in { Vector2.new(390, 740), Vector2.new(844, 390) } do
			local touch = size.X < 600
			t.device({
				device = "iphone_14",
				orientation = if touch then Enum.ScreenOrientation.Portrait else Enum.ScreenOrientation.LandscapeLeft,
			})
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
				return loadDemo(game.ReplicatedStorage.Lab.drag_drop_demo)(t.context(UI, Host, C, env))
			end, { size = size, frames = 90 })
			local virtual, inset = pointer(t)
			local area = t.get(stage, "WorldDropArea", "Frame")
			local at, extent = area.AbsolutePosition, area.AbsoluteSize
			local source = t.get(stage, "AssetRed", "Frame")
			local point = source.AbsolutePosition + source.AbsoluteSize / 2 + inset
			local shift = 0
			local connection = RunService.RenderStepped:Connect(function()
				shift = math.max(shift, (area.AbsolutePosition - at).Magnitude, (area.AbsoluteSize - extent).Magnitude)
			end)
			virtual:SendMousePosition(point)
			virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
			t.settle(2)
			for index = 1, 12 do
				virtual:SendMousePosition(point + Vector2.new(0, index * 5))
				t.settle(1)
			end
			t.settle(10)
			t.check(
				tostring(size) .. " drag started",
				string.find(t.get(stage, "DropStatus", "TextLabel").Text, "Holding") ~= nil,
				t.get(stage, "DropStatus", "TextLabel").Text
			)
			virtual:SendMouseButton(point + Vector2.new(0, 60), Enum.UserInputType.MouseButton1, false)
			t.settle(45)
			connection:Disconnect()
			t.check(tostring(size) .. " status changes keep world framing still", shift <= 1, shift)
			t.cleanup()
		end
	end,
})

return cases
