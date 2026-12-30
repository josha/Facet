--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local GuiService = game:GetService("GuiService")
local device = Kit.device
local centre = Kit.centre
local visibleNamed = Kit.visibleNamed
local Stacks = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_stacks)
local Feedback = require(game:GetService("ReplicatedStorage").FacetLive.parts.in24_feedback)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").RadialItem)
type StringRadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type Use = Stacks.Use

local geometryWatch = Feedback.geometryWatch
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run, keepGallery = false })
end

add("radial-lift-is-paint-only", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		local open: BooleanCell = Compose.cell(true)
		value.open = open
		local items: { RadialItem } = {}
		for _, id in { "N", "E", "S", "W" } do
			local item: StringRadialAction = {
				id = id,
				label = id,
				completion = "stay" :: "stay",
				slot = id :: "N" | "E" | "S" | "W",
				onSelect = function() end,
			}
			table.insert(items, item)
		end
		return UI.RadialMenu "Quick" { isPresented = open, items = items }
	end, { size = Vector2.new(800, 600), frames = 60, motionLevel = "normal" })
	local gui = stage:FindFirstAncestorWhichIsA("LayerCollector")
	local panel = visibleNamed(t, assert(gui), "RadialPanel")
	t.check("the ring presents", panel ~= nil)
	if not panel then
		return
	end
	t.stable(panel, 6)
	local buttons = {}
	for _, id in { "N", "E", "S", "W" } do
		buttons[id] = panel:FindFirstChild(id, true)
	end
	local stopOthers = geometryWatch({ buttons.E, buttons.S, buttons.W, panel })
	local moves = 0
	local lift = {}
	for _, node in buttons.N:GetDescendants() do
		if node:IsA("GuiObject") then
			table.insert(lift, node)
		end
	end
	table.insert(lift, buttons.N)
	local sector = buttons.N.Parent
	if sector and sector:IsA("GuiObject") then
		table.insert(lift, sector)
	end
	local stopGeometry = geometryWatch(lift)
	GuiService.SelectedObject = buttons.N
	t.settle(30)
	local own = stopGeometry()
	moves = stopOthers()
	t.note("selection feedback geometry", { own = own, others = moves })
	t.check("selecting North moves nothing: its own box keeps its place and size", own == 0, own)
	t.check("and no other ring stop moves", moves == 0, moves)
	GuiService.SelectedObject = nil
end)

add("fade-group-uses-group-transparency", {}, function(t)
	local io = device(t)
	local stage, built = t.openScenario("with_animation")
	t.settle(10)
	local animate = t.maybe(t.find(stage, "Animate"), "TextButton")
	if not animate then
		t.check("the Animate button mounts", false)
		return
	end
	local samples: { number } = {}
	local childFades: { number } = {}
	local group: CanvasGroup?
	local watcher = game:GetService("RunService").RenderStepped:Connect(function()
		group = group or t.maybe(stage:FindFirstChild("DetailArrival", true), "CanvasGroup")
		if group then
			table.insert(samples, group.GroupTransparency)
			local label = group:FindFirstChild("DetailPanel", true)
			if label and label:IsA("TextLabel") then
				table.insert(childFades, label.TextTransparency)
			end
		end
	end)
	io.click(centre(animate))
	t.settle(40)
	watcher:Disconnect()
	t.check("the details arrive as a CanvasGroup", group ~= nil and group:IsA("CanvasGroup"), group and group.ClassName)
	t.note("group transparency on enter", samples)
	t.check("the group enters from transparent", #samples > 2 and samples[1] > 0.3, samples[1])
	t.check("and rests at GroupTransparency 0", samples[#samples] == 0, samples[#samples])
	local steady = true
	for _, fade in childFades do
		if fade ~= 0 then
			steady = false
		end
	end
	t.check(
		"its label's own TextTransparency never changes: the group fades it",
		steady and #childFades > 0,
		childFades
	)
	local exits: { number } = {}
	local exitWatch = game:GetService("RunService").RenderStepped:Connect(function()
		if group and group.Parent then
			table.insert(exits, group.GroupTransparency)
		end
	end)
	io.click(centre(animate))
	t.settle(40)
	exitWatch:Disconnect()
	t.note("group transparency on exit", exits)
	local rising = #exits > 1 and exits[#exits] > exits[1]
	t.check("the exit fades the group out before removing it", rising, exits)
	t.check("the group leaves once it has faded", group == nil or group.Parent == nil or not t.visible(group))
	t.note("runs", built.report().runs)
end)

add("ring-geometry-only-on-real-change", {}, function(t)
	local value = {}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		value.progress = Compose.cell(0.25)
		value.width = Compose.cell(300)
		return Host.Frame "Holder" {
			Size = function(use: Use)
				return UDim2.fromOffset(use(value.width), 200)
			end,
			BackgroundTransparency = 1,
			UI.ProgressView "Ring" { value = value.progress, presentation = "circular" :: "circular", diameter = 96 },
		}
	end, { frames = 20 })
	local fillPath = t.maybe(t.find(stage, "RingFill"), "Path2D")
	t.check("the ring fill is a Path2D", fillPath ~= nil and fillPath:IsA("Path2D"))
	if not fillPath then
		return
	end
	local function points(): string
		local out = {}
		for _, point in fillPath:GetControlPoints() do
			table.insert(out, tostring(point.Position) .. tostring(point.LeftTangent) .. tostring(point.RightTangent))
		end
		return table.concat(out, ";")
	end
	local before = points()
	local host = t.maybe(fillPath.Parent, "Frame")
	local rects = {}
	for _, width in { 320, 480, 260, 600, 300 } do
		value.width:set(width)
		t.settle(4)
		table.insert(rects, host and host.AbsolutePosition)
		t.check(`a {width} px host re-uploads no geometry`, points() == before)
	end
	t.note("host positions while resizing", rects)
	value.progress:set(0.75)
	t.settle(6)
	t.check("a real progress change uploads new geometry", points() ~= before)
	local ring = fillPath:FindFirstAncestorWhichIsA("GuiObject")
	t.check("the ring keeps its diameter", ring and ring.AbsoluteSize.X > 0, ring and ring.AbsoluteSize)
end)

add("press-feedback-reaches-the-device", {}, function(t)
	local io = device(t)
	local effect: HapticEffect
	local built: {
		read screen: () -> Instance,
		read effects: { read press: HapticEffect },
		read steps: { read readHistory: () -> { string } },
	}
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env)
		effect = Host.HapticEffect "PressClick" { Type = Enum.HapticEffectType.UIClick }
		local Haptic =
			t.Facet.controls(env.runtime, { viewport = env.viewport, theme = env.theme, pressHaptic = effect })
		built = t.scenario("sensory_feedback").build(t.context(UI, Host, Compose, env))
		return Host.Frame "Holder" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			effect,
			Haptic.VStack "Plain" {
				Position = UDim2.fromOffset(600, 40),
				Haptic.Button "Saves" { label = "Save", haptic = true },
				Haptic.Button "Quiet" { label = "Quiet" },
			},
			Host.Frame "Demo" { Size = UDim2.new(0, 560, 1, 0), BackgroundTransparency = 1, built.screen() },
		}
	end, { frames = 20 })
	local saves, quiet = t.maybe(t.find(stage, "Saves"), "TextButton"), t.maybe(t.find(stage, "Quiet"), "TextButton")
	t.check(
		"a haptic Button carries the application press effect",
		saves and saves.PressHapticEffect == effect,
		saves and saves.PressHapticEffect
	)
	t.check(
		"a Button without haptic carries none",
		quiet and quiet.PressHapticEffect == nil,
		quiet and quiet.PressHapticEffect
	)
	local press = t.maybe(t.find(stage, "Press"), "TextButton")
	t.check(
		"the demo's press button carries its native PressHapticEffect",
		press and press.PressHapticEffect == built.effects.press
	)
	if press then
		io.click(centre(press))
		t.settle(6)
	end
	local history = built.steps.readHistory()
	t.note("history after a real press", history)
	t.check(
		"a real mouse press requests press feedback",
		#history > 0 and string.find(history[1], "press", 1, true) ~= nil,
		history
	)
	t.note("vibration support", {
		gamepad = pcall(function()
			return game:GetService("HapticService"):IsVibrationSupported(Enum.UserInputType.Gamepad1)
		end),
	})
end)

add("presence-retires-until-exit", {}, function(t)
	local io = device(t)
	local Compose: ComposeModule = t.Facet.Compose
	local value = { built = 0, cleaned = 0 }
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		value.shown = Compose.cell(true)
		value.done = Compose.cell(false)
		return Host.Frame "Holder" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.Button "Toggle" {
				label = "Toggle",
				onActivate = function()
					value.shown:set(not value.shown:peek())
				end,
			},
			Host.Frame "Region" {
				Position = UDim2.fromOffset(0, 80),
				Size = UDim2.fromOffset(200, 100),
				BackgroundTransparency = 1,
				Compose.presence(value.shown, function(phase)
					value.built += 1
					value.phase = phase
					Compose.cleanup(function()
						value.cleaned += 1
					end)
					return Host.Frame "Panel" { Size = UDim2.fromOffset(120, 40) }
				end, {
					exit = function()
						value.done:set(false)
						return { completed = value.done }
					end,
				}),
			},
		}
	end, { frames = 12 })
	local toggle = t.get(stage, "Toggle", "TextButton")
	local first = t.find(stage, "Panel")
	t.check("the region shows its panel once", first ~= nil and value.built == 1, value.built)
	io.click(centre(toggle))
	t.settle(6)
	t.check(
		"hiding retires the panel instead of disposing it",
		t.find(stage, "Panel") == first and value.cleaned == 0,
		value.cleaned
	)
	t.check("the retired panel knows it is exiting", value.phase.exiting:peek() == true)
	io.click(centre(toggle))
	t.settle(6)
	t.check("re-entry mid-exit reuses the same panel instance", t.find(stage, "Panel") == first, t.find(stage, "Panel"))
	t.check("and does not build it again", value.built == 1, value.built)
	t.check("the panel is no longer exiting", value.phase.exiting:peek() == false)
	io.click(centre(toggle))
	t.settle(4)
	value.done:set(true)
	t.settle(4)
	t.check(
		"the exit completing disposes it exactly once",
		value.cleaned == 1 and t.find(stage, "Panel") == nil,
		value.cleaned
	)
	value.done:set(false)
	value.done:set(true)
	t.settle(2)
	t.check("a late completion disposes nothing twice", value.cleaned == 1, value.cleaned)
	local baseline = #stage:GetDescendants()
	for _ = 1, 20 do
		io.click(centre(toggle))
		t.settle(2)
		io.click(centre(toggle))
		t.settle(2)
		value.done:set(true)
		t.settle(1)
	end
	t.settle(4)
	t.note(
		"churn",
		{ built = value.built, cleaned = value.cleaned, descendants = #stage:GetDescendants(), baseline = baseline }
	)
	t.check(
		"churn returns the region to its baseline",
		#stage:GetDescendants() == baseline + (if value.shown:peek() then 1 else 0),
		{ #stage:GetDescendants(), baseline }
	)
	t.check(
		"every built panel but the showing one was disposed once",
		value.cleaned == value.built - (if value.shown:peek() then 1 else 0),
		{ value.built, value.cleaned }
	)
end)

return { cases = cases }
