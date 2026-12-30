--!strict

local Types = require("./types")
local nodes = require("../../tests/lib/nodes")
local Facet = require("../../src")
type ScreenProps = typeof(require("@repo/tools/typecheck/aliases").ScreenGuiNativeProps)

export type Node = nodes.Double
export type Motion = {
	dialog: { enter: number, exit: number },
	toast: { enter: number, exit: number },
	radial: { enter: number, exit: number },
	travel: number,
	present: string,
	travelEase: string,
}
type Tweener = { Create: (Tweener, Node, unknown, { [string]: unknown }) -> Node }
type Playable = { Play: (Playable) -> () }
export type Path = { SetControlPoints: (Path, { unknown }) -> () }
type Binding = { name: string, keys: { Enum.KeyCode }, pressed: (() -> ())?, aim: ((unknown) -> ())? }

type Styled = { GetStyled: (Styled, string) -> unknown }
local native = require("./native_nodes")
local model = native.model
local create = native.create
local find = native.find
local tag = native.tag
local text = native.text
local button = native.button
local setText = native.setText
local stack = native.stack
local connect = native.connect
local fire = native.fire
local snapshot = native.snapshot

local metrics = Facet.themes.neutralPackage().metrics.motion
local motion: Motion = {
	dialog = assert(metrics.dialog),
	toast = assert(metrics.toast),
	radial = assert(metrics.radial),
	travel = assert(assert(metrics.durations).travel),
	present = assert(assert(metrics.easing).present),
	travelEase = assert(assert(metrics.easing).travel),
}

type Tweens = { service: Node, live: { [Node]: boolean }, stop: () -> () }
local tweening: { [Types.World]: Tweens } = setmetatable({}, { __mode = "k" })

local function tweensFor(world: Types.World): Tweens
	local existing = tweening[world]
	if existing then
		return existing
	end
	local service = nodes.double(world.engine.new("TweenService"))
	local live: { [Node]: boolean } = {}
	local created: Tweens = {
		service = service,
		live = live,
		stop = function()
			for tween in live do
				tween:Destroy()
			end
			table.clear(live)
			service:Destroy()
			tweening[world] = nil
		end,
	}
	tweening[world] = created
	return created
end

local function animate(
	world: Types.World,
	node: Node,
	seconds: number,
	ease: string,
	goal: { [string]: unknown },
	done: (() -> ())?
)
	local tweens = tweensFor(world)
	local Enum = world.types.Enum
	local direction, name = string.match(ease, "^(%l+)(%u%a*)$")
	local style = if direction then (Enum.EasingStyle :: unknown) :: { [string]: Enum.EasingStyle } else nil
	local info = world.types.TweenInfo.new(
		seconds,
		if style and name then style[name] else Enum.EasingStyle.Linear,
		if direction == "inOut"
			then Enum.EasingDirection.InOut
			elseif direction == "in" then Enum.EasingDirection.In
			else Enum.EasingDirection.Out
	)
	local tween = ((tweens.service :: unknown) :: Tweener):Create(node, info, goal)
	tweens.live[tween] = true
	tween.Completed:Connect(function()
		tweens.live[tween] = nil
		tween:Destroy()
		if done then
			done()
		end
	end)
	local playable = (tween :: unknown) :: Playable
	playable:Play()
end

local function inputs(world: Types.World, parent: Node, name: string, priority: number, bindings: { Binding }): Node
	local context = create(world, "InputContext", name)
	context.Priority = priority
	context.Sink = true
	for _, binding in bindings do
		local action = create(world, "InputAction", binding.name, context)
		if binding.aim then
			action.Type = world.types.Enum.InputActionType.Direction2D
			action.StateChanged:Connect(binding.aim)
		end
		for _, key in binding.keys do
			local bound = create(world, "InputBinding", "InputBinding", action)
			bound.KeyCode = key
		end
		local pressed = binding.pressed
		if pressed then
			action.Pressed:Connect(function(...: unknown)
				pressed()
			end)
		end
	end
	context.Parent = parent
	return context
end

local function trap(world: Types.World, panel: Node)
	local Stop = world.types.Enum.SelectionBehavior.Stop
	panel.SelectionGroup = true
	panel.SelectionBehaviorUp = Stop
	panel.SelectionBehaviorDown = Stop
	panel.SelectionBehaviorLeft = Stop
	panel.SelectionBehaviorRight = Stop
end

local function focus(world: Types.World, target: Node): () -> ()
	local gui = if world.guiService then nodes.double(world.guiService) else nil
	if gui == nil then
		return function() end
	end
	local service = gui
	local previous = service.SelectedObject
	service.SelectedObject = target
	return function()
		if service.SelectedObject == target then
			service.SelectedObject = previous
		end
	end
end

local function layer(world: Types.World, name: string, dismiss: () -> (), scrimTag: string?): Node
	local root = create(world, "CanvasGroup", name, nil, {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = world.types.UDim2.fromScale(1, 1),
	})
	root.GroupTransparency = 1
	root.Active = true
	root.ZIndex = 100
	local scrim = create(world, "Frame", "Scrim", root, {
		BorderSizePixel = 0,
		Size = world.types.UDim2.fromScale(1, 1),
	})
	if scrimTag then
		tag(scrim, scrimTag)
	else
		scrim.BackgroundColor3 = world.types.Color3.new(0, 0, 0)
		scrim.BackgroundTransparency = 0.55
	end
	local outside = create(world, "TextButton", "DismissTarget", root, {
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = world.types.UDim2.fromScale(1, 1),
	})
	outside.Activated:Connect(function(...: unknown)
		dismiss()
	end)
	return root
end

local function tagged(world: Types.World, name: string): number
	local count = 0
	for _, node in world.target:GetDescendants() do
		if node:HasTag(name) and (not node:IsA("GuiObject") or node.Visible == true) then
			count += 1
		end
	end
	return count
end

local function sinks(world: Types.World): number
	local count = 0
	for _, node in world.target:GetDescendants() do
		if node:IsA("InputContext") and node.Sink == true and node.Enabled == true then
			count += 1
		end
	end
	return count
end

local function tagsOf(world: Types.World, name: string): string
	local node = world.target:FindFirstChild(name, true)
	if node == nil then
		return "absent"
	end
	local names = node:GetTags()
	table.sort(names)
	return table.concat(names, ",")
end

local function themed(world: Types.World, screen: Node): () -> ()
	local stop = world.runtime.mount(function()
		return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), { types = world.types })
	end, screen)
	local sheet = screen:FindFirstChildWhichIsA("StyleSheet")
	local link = nodes.double(world.engine.new("StyleLink"))
	link.StyleSheet = sheet
	link.Parent = screen
	local warm = nodes.double(world.engine.new("Folder"))
	warm.Name = "StateTags"
	for _, name in { "facet-selected", "facet-disabled", "facet-busy" } do
		warm:AddTag(name)
	end
	warm.Parent = screen
	return stop
end

local function mount(
	world: Types.World,
	lane: Types.Lane,
	facet: () -> Instance,
	plain: (Node) -> (),
	unthemed: boolean?
): () -> ()
	if lane == "facet" then
		local Host = world.Host
		local screen: Instance? = nil
		local stop = world.runtime.mount(function()
			return world.UI.provide(function()
				local props: ScreenProps = { Name = "Comparison", facet() }
				local made = Host.ScreenGui(props)
				screen = made
				return made
			end)
		end, world.target)
		local unstyle = if unthemed then nil else themed(world, nodes.double(assert(screen)))
		return function()
			if unstyle then
				unstyle()
			end
			stop()
		end
	end
	local screen = create(world, "ScreenGui", "Comparison", nodes.double(world.target), {
		ZIndexBehavior = world.types.Enum.ZIndexBehavior.Sibling,
	})
	plain(screen)
	local unstyle = if unthemed then nil else themed(world, screen)
	for _, node in screen:GetDescendants() do
		if node:IsA("GuiObject") then
			((node :: unknown) :: Styled):GetStyled("Visible")
		end
	end
	return function()
		if unstyle then
			unstyle()
		end
		local tweens = tweening[world]
		if tweens then
			tweens.stop()
		end
		screen:Destroy()
	end
end

local function grid(world: Types.World, parent: Node, name: string, columns: number): Node
	local node = create(world, "Frame", name, parent, {
		BackgroundTransparency = 1,
		Size = world.types.UDim2.fromOffset(640, 480),
	})
	create(world, "UIGridLayout", "Layout", node, {
		CellSize = world.types.UDim2.fromOffset(640 / columns - 8, 44),
		CellPadding = world.types.UDim2.fromOffset(8, 8),
		FillDirectionMaxCells = columns,
		SortOrder = world.types.Enum.SortOrder.LayoutOrder,
	})
	return node
end

local function progress(world: Types.World, parent: Node, name: string, value: number): Node
	local root = stack(world, parent, name, true)
	local track = create(world, "Frame", "Track", root, { Size = world.types.UDim2.fromOffset(240, 6) })
	local clip = create(world, "Frame", "FillClip", track, {
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Size = world.types.UDim2.fromScale(1, 1),
	})
	return create(world, "Frame", "Fill1", clip, { Size = world.types.UDim2.fromScale(value, 1) })
end

local function fraction(world: Types.World, name: string): string
	local clip = find(world, name):FindFirstChild("Fill1", true)
	assert(clip)
	local size: unknown = clip.Size
	assert(typeof(size) == "UDim2")
	return string.format("%.4f", size.X.Scale)
end

local function setProgress(world: Types.World, name: string, value: number)
	local fill = assert(find(world, name):FindFirstChild("Fill1", true))
	fill.Size = world.types.UDim2.fromScale(value, 1)
end

return {
	model = model,
	create = create,
	find = find,
	text = text,
	button = button,
	tag = tag,
	setText = setText,
	stack = stack,
	connect = connect,
	fire = fire,
	snapshot = snapshot,
	mount = mount,
	grid = grid,
	progress = progress,
	fraction = fraction,
	setProgress = setProgress,
	motion = motion,
	animate = animate,
	inputs = inputs,
	trap = trap,
	focus = focus,
	layer = layer,
	tagged = tagged,
	sinks = sinks,
	tagsOf = tagsOf,
}
