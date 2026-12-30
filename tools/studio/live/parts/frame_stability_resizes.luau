--!strict
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local Observer = require(game:GetService("ReplicatedStorage").FacetLive.parts.frame_stability_observer)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type T = Observer.T

local virtual = Observer.virtual
local visiblePoint = Observer.visiblePoint
local observe = Observer.observe
local cases: { Case } = {}

local function add(case: Case)
	table.insert(cases, case)
end

local function activate(node: GuiButton, point: Vector2)
	local keyboard = node.Selectable
	if keyboard then
		virtual:SendKey(true, Enum.KeyCode.Return, false)
	else
		virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
	end
	for _ = 1, 2 do
		RunService.PreRender:Wait()
	end
	if keyboard then
		virtual:SendKey(false, Enum.KeyCode.Return, false)
	else
		virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
	end
end

export type Case = { id: string, contracts: { string }, keepGallery: boolean, run: (T) -> () }

add({
	id = "native-pointer-only-clipped-target",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local activated = false
		local stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Clip" {
				Size = UDim2.fromOffset(60, 44),
				ClipsDescendants = true,
				Host.TextButton "PointerOnly" {
					Position = UDim2.fromOffset(40, 0),
					Size = UDim2.fromOffset(100, 44),
					Selectable = false,
					Text = "",
					Activated = function()
						activated = true
					end,
				},
			}
		end)
		local button = assert(stage:FindFirstChild("PointerOnly", true)) :: TextButton
		local point = assert(visiblePoint(button, stage)) + GuiService:GetGuiInset()
		observe(t, "clipped pointer activation", function()
			return stage
		end, function()
			virtual:SendMousePosition(point)
			activate(button, point)
		end)
		t.check("native pointer activation reaches the clipped nonselectable button", activated)
		t.cleanup()
	end,
})
for _, lateResize in { false, true } do
	add({
		id = if lateResize
			then "negative-indeterminate-progress-layout-resize"
			else "native-indeterminate-progress-layout",
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local progress: GuiObject? = nil
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
				progress = UI.ProgressView "Activity" { Size = UDim2.fromOffset(240, 6) }
				return Host.Frame {
					Size = UDim2.fromOffset(320, 60),
					progress :: GuiObject,
					Host.TextButton "Neighbour" {
						Position = UDim2.fromOffset(250, 0),
						Size = UDim2.fromOffset(60, 44),
						Text = "Next",
					},
				}
			end, { frames = 30 })
			local root = assert(progress)
			local fill = assert(root:FindFirstChild("Fill1", true)) :: Frame
			local before, moving = fill.AbsolutePosition, false
			local watch = RunService.PreRender:Connect(function()
				moving = moving or fill.AbsolutePosition ~= before
			end)
			local tracker = observe(t, "activity layout", function()
				return stage
			end, function()
				if lateResize then
					RunService.PreRender:Wait()
					RunService.Heartbeat:Wait()
					root.Size = UDim2.fromOffset(241, 6)
				end
			end, lateResize)
			watch:Disconnect()
			t.check("indeterminate paint keeps moving", moving)
			if lateResize then
				t.check(
					"activity does not hide its layout resize",
					tracker.faults[1] ~= nil and string.find(tracker.faults[1].path, "Activity", 1, true) ~= nil
				)
			end
			t.cleanup()
		end,
	})
end

local negative: Case = {
	id = "negative-one-frame-late-resize",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local stage: GuiObject? = nil
		local late: Frame? = nil
		observe(t, "negative", function()
			return stage
		end, function()
			stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
				late = Host.Frame "Late" { Size = UDim2.fromOffset(100, 20) }
				return late :: Frame
			end, { frames = 0 })
			RunService.PreRender:Wait()
			RunService.Heartbeat:Wait()
			local frame = assert(late)
			frame.Size = UDim2.fromOffset(101, 20)
		end, true)
		t.cleanup()
	end,
}
add(negative)
add({
	id = "negative-late-resize-after-native-activation",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local button: TextButton? = nil
		local activated = false
		local stage = t.mount(function(UI: FacetControls)
			button = UI.Button "Late" {
				label = "Continue",
				Size = UDim2.fromOffset(100, 44),
				AutomaticSize = Enum.AutomaticSize.None,
				onActivate = function()
					activated = true
					local node = assert(button)
					node.Size = UDim2.fromOffset(120, 44)
					task.defer(function()
						RunService.PreRender:Wait()
						RunService.Heartbeat:Wait()
						node.Size = UDim2.fromOffset(121, 44)
					end)
				end,
			}
			return assert(button)
		end, { frames = 20 })
		GuiService.SelectedObject = assert(button)
		local tracker = observe(t, "activation negative", function()
			return stage
		end, function()
			virtual:SendKey(true, Enum.KeyCode.Return, false)
			for _ = 1, 2 do
				RunService.PreRender:Wait()
			end
			virtual:SendKey(false, Enum.KeyCode.Return, false)
		end, true)
		t.check("native activation reaches the button", activated)
		t.check("activation negative retains only the late resize", #tracker.faults == 1, tracker.faults)
		t.check(
			"activation negative catches one pixel",
			tracker.faults[1] ~= nil and tracker.faults[1].delta[3] == 1,
			tracker.faults
		)
		t.cleanup()
	end,
})
add({
	id = "negative-late-resize-after-explicit-state-change",
	contracts = {},
	keepGallery = false,
	run = function(t: T)
		local stage: GuiObject? = nil
		local late: Frame? = nil
		local tracker = observe(t, "state negative", function()
			return stage
		end, function()
			stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
				local frame = Host.Frame "Late" { Size = UDim2.fromOffset(100, 20) }
				frame:SetAttribute("value", 0)
				late = frame
				return late :: Frame
			end, { frames = 0 })
			RunService.PreRender:Wait()
			RunService.Heartbeat:Wait()
			local frame = assert(late)
			frame:SetAttribute("value", 1)
			frame.Size = UDim2.fromOffset(120, 20)
			RunService.PreRender:Wait()
			RunService.Heartbeat:Wait()
			frame.Size = UDim2.fromOffset(121, 20)
		end, true)
		t.check("state negative retains only the late resize", #tracker.faults == 1, tracker.faults)
		t.check(
			"state negative catches one pixel",
			tracker.faults[1] ~= nil and tracker.faults[1].delta[3] == 1,
			tracker.faults
		)
		t.cleanup()
	end,
})
for _, lateResize in { false, true } do
	add({
		id = if lateResize then "negative-late-resize-after-text-change" else "native-text-change-starts-a-new-state",
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local stage: GuiObject? = nil
			local label: TextLabel? = nil
			local tracker = observe(t, "text state", function()
				return stage
			end, function()
				stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
					label = Host.TextLabel "Copy" {
						Size = UDim2.fromOffset(100, 24),
						Text = "A",
					}
					return label :: TextLabel
				end, { frames = 0 })
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				local node = assert(label)
				node.Text = "Different text"
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				if lateResize then
					node.Size = UDim2.fromOffset(101, 24)
				end
			end, lateResize)
			if lateResize then
				t.check("a text change does not hide the next frame resize", #tracker.faults == 1, tracker.faults)
				t.check(
					"the text state catches one pixel",
					tracker.faults[1] ~= nil and tracker.faults[1].delta[3] == 1
				)
			end
			t.cleanup()
		end,
	})
end
for _, lateResize in { false, true } do
	add({
		id = if lateResize
			then "negative-late-resize-after-scroll-change"
			else "native-scroll-change-starts-a-new-state",
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local stage: GuiObject? = nil
			local scroller: ScrollingFrame? = nil
			local child: Frame? = nil
			local tracker = observe(t, "scroll state", function()
				return stage
			end, function()
				stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
					child = Host.Frame "Paint" {
						Size = UDim2.fromOffset(80, 20),
						Position = UDim2.fromOffset(30, 0),
					}
					scroller = Host.ScrollingFrame {
						Size = UDim2.fromOffset(100, 60),
						CanvasSize = UDim2.fromOffset(300, 60),
						ScrollingDirection = Enum.ScrollingDirection.X,
						ScrollBarThickness = 0,
						child :: Frame,
					}
					return scroller :: ScrollingFrame
				end, { frames = 0 })
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				assert(scroller).CanvasPosition = Vector2.new(20, 0)
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				if lateResize then
					assert(child).Size = UDim2.fromOffset(81, 20)
				end
			end, lateResize)
			if lateResize then
				t.check("a scroll change does not hide the next frame resize", #tracker.faults == 1, tracker.faults)
				t.check(
					"the scroll state catches one pixel",
					tracker.faults[1] ~= nil and tracker.faults[1].delta[3] == 1
				)
			end
			t.cleanup()
		end,
	})
end
for _, lateResize in { false, true } do
	add({
		id = if lateResize
			then "negative-late-resize-after-visibility-change"
			else "native-visibility-change-starts-a-new-state",
		contracts = {},
		keepGallery = false,
		run = function(t: T)
			local stage: GuiObject? = nil
			local child: Frame? = nil
			local tracker = observe(t, "visibility state", function()
				return stage
			end, function()
				stage = t.mount(function(_UI: FacetControls, Host: RobloxHost)
					child = Host.Frame "Paint" {
						Size = UDim2.fromOffset(80, 20),
						Visible = false,
					}
					return Host.Frame { BackgroundTransparency = 1, child :: Frame }
				end, { frames = 0 })
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				assert(child).Visible = true
				RunService.PreRender:Wait()
				RunService.Heartbeat:Wait()
				if lateResize then
					assert(child).Size = UDim2.fromOffset(81, 20)
				end
			end, lateResize)
			if lateResize then
				t.check("a visibility change does not hide the next frame resize", #tracker.faults == 1, tracker.faults)
				t.check(
					"the visibility state catches one pixel",
					tracker.faults[1] ~= nil and tracker.faults[1].delta[3] == 1
				)
			end
			t.cleanup()
		end,
	})
end

return { cases = cases }
