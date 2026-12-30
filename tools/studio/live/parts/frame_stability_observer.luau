--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")
local stability = (require :: (Instance) -> typeof(require("../frame_stability")))(storage.FacetLive.frame_stability)
local clipping = (require :: (Instance) -> typeof(require("../text_clipping")))(storage.FacetLive.text_clipping)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))

local function traceback(message: string): string
	return debug.traceback(message, 2)
end
type Sample = { path: string, rect: { number }, text: { number }?, painted: boolean }
export type Context = {
	dispatch: (string, unknown) -> unknown,
	active: ReadOnlyValue<string?>,
	errorMessage: ReadOnlyValue<string?>,
}
type Config = {
	frames: number?,
	size: Vector2?,
	demo: string?,
	preferredTextSize: string?,
	environment: { preferredTextSize: string }?,
}
export type T = {
	check: (string, boolean, unknown?) -> (),
	note: (string, unknown) -> (),
	attach: (string, unknown) -> (),
	cleanup: () -> (),
	mount: ((FacetControls, RobloxHost, ComposeModule) -> Instance, Config?) -> GuiObject,
	gallery: (Config) -> (GuiObject, Context),
}
type Virtual = {
	SendMousePosition: (Virtual, Vector2) -> (),
	SendMouseButton: (Virtual, Vector2, Enum.UserInputType, boolean) -> (),
	SendKey: (Virtual, boolean, Enum.KeyCode, boolean) -> (),
}
local QUIET_FRAMES = 12
local MINIMUM_FRAMES = 30
local virtual = ((game:GetService("UserInputService") :: unknown) :: { CreateVirtualInput: (unknown) -> Virtual }):CreateVirtualInput()

local function masked(node: Instance): boolean
	local gradient = node:FindFirstChildWhichIsA("UIGradient")
	if gradient and gradient:GetStyled("Enabled") then
		for _, point in (gradient:GetStyled("Transparency") :: NumberSequence).Keypoints do
			if point.Value < 1 then
				return false
			end
		end
		return true
	end
	return false
end

local function visiblePoint(node: GuiObject, root: Instance): Vector2?
	if node.AbsoluteSize.X <= 0 or node.AbsoluteSize.Y <= 0 then
		return nil
	end
	local at: Instance? = node
	local low, high = node.AbsolutePosition, node.AbsolutePosition + node.AbsoluteSize
	while at do
		if at:IsA("GuiObject") then
			if
				not at:GetStyled("Visible")
				or (at:IsA("CanvasGroup") and (at:GetStyled("GroupTransparency") :: number) >= 1)
			then
				return nil
			end
			if at:GetStyled("ClipsDescendants") then
				local position, ending = at.AbsolutePosition, at.AbsolutePosition + at.AbsoluteSize
				low = Vector2.new(math.max(low.X, position.X), math.max(low.Y, position.Y))
				high = Vector2.new(math.min(high.X, ending.X), math.min(high.Y, ending.Y))
				if low.X >= high.X or low.Y >= high.Y then
					return nil
				end
			end
		end
		if at == root then
			return (low + high) / 2
		end
		at = at.Parent
	end
	return nil
end

local function visible(node: GuiObject, root: Instance): boolean
	return visiblePoint(node, root) ~= nil
end

local function activityPaint(node: GuiObject): boolean
	local at: Instance? = node
	local fill = false
	while at do
		fill = fill or string.match(at.Name, "^Fill%d+$") ~= nil
		if at:HasTag("facet-progress-indeterminate") then
			return fill
		end
		at = at.Parent
	end
	return false
end

local function snapshot(root: GuiObject, identities: { [Instance]: number }, serial: { number }): { Sample }
	local samples: { Sample } = {}
	local nodes = root:GetDescendants()
	table.insert(nodes, root)
	for _, node in nodes do
		if node:IsA("GuiObject") and visible(node, root) then
			local paints = (node:GetStyled("BackgroundTransparency") :: number) < 1
			if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
				paints = paints or ((node:GetStyled("TextTransparency") :: number) < 1 and node.Text ~= "")
			elseif node:IsA("ImageLabel") or node:IsA("ImageButton") then
				paints = paints or ((node:GetStyled("ImageTransparency") :: number) < 1 and node.Image ~= "")
			elseif node:IsA("ScrollingFrame") then
				paints = paints or node.ScrollBarThickness > 0
			end
			paints = paints and not masked(node)
			for _, decoration in node:GetChildren() do
				if
					decoration:IsA("UIStroke")
					and decoration:GetStyled("Enabled")
					and (decoration:GetStyled("Transparency") :: number) < 1
					and not masked(decoration)
				then
					paints = true
				end
			end
			paints = paints and not activityPaint(node)
			if identities[node] == nil then
				serial[1] += 1
				identities[node] = serial[1]
			end
			local position, size = node.AbsolutePosition, node.AbsoluteSize
			local text = if node:IsA("TextLabel")
					or node:IsA("TextButton")
					or node:IsA("TextBox")
				then { node.TextBounds.X, node.TextBounds.Y }
				else nil
			table.insert(samples, {
				path = `{node:GetFullName()}#{identities[node]}`,
				rect = { position.X, position.Y, size.X, size.Y },
				text = text,
				painted = paints,
			})
		end
	end
	return samples
end

type Trace = {
	observations: number,
	previous: { [string]: Sample },
	paths: { string },
	indices: { [string]: number },
	identities: { [Instance]: number },
	serial: { number },
}
local traces = (setmetatable({}, { __mode = "k" }) :: unknown) :: { [T]: Trace }

local function observe(t: T, name: string, root: () -> GuiObject?, change: () -> (), negative: boolean?)
	local tracker = stability.new()
	local frames: { { { number } } } = {}
	local trace = traces[t]
	if trace == nil then
		trace = { observations = 0, previous = {}, paths = {}, indices = {}, identities = {}, serial = { 0 } }
		traces[t] = trace
	end
	local paths, indices, identities, serial = trace.paths, trace.indices, trace.identities, trace.serial
	trace.observations += 1
	local observation = trace.observations
	local previousEnvironment: string? = nil
	local previousState: { [Instance]: string } = {}
	local previousModel: { [Instance]: string } = {}
	local stateEvents: { { frame: number, path: string, before: string, after: string } } = {}
	local active = true
	local buttons: { [GuiButton]: boolean } = {}
	local activations: { RBXScriptConnection } = {}
	table.insert(
		activations,
		game:GetService("UserInputService").InputBegan:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Keyboard then
				stability.stateChange(tracker)
				table.insert(stateEvents, {
					frame = tracker.frame + 1,
					path = "keyboard",
					before = "idle",
					after = input.KeyCode.Name,
				})
			end
		end)
	)
	local function sampleFrame()
		if not active then
			return
		end
		local stage = root()
		if stage then
			local inset, safeInset = GuiService:GetGuiInset()
			local camera = workspace.CurrentCamera
			local environment = {
				tostring(inset),
				tostring(safeInset),
				tostring(GuiService.TopbarInset),
				tostring(if camera then camera.ViewportSize else nil),
			}
			for _, layer in Players.LocalPlayer:WaitForChild("PlayerGui"):GetChildren() do
				if layer:IsA("ScreenGui") and layer.Name == "CompositionTopbar" then
					table.insert(environment, tostring(layer.AbsoluteSize))
				end
			end
			local currentEnvironment = table.concat(environment, "|")
			if previousEnvironment ~= nil and previousEnvironment ~= currentEnvironment then
				table.insert(stateEvents, {
					frame = tracker.frame + 1,
					path = "native environment",
					before = previousEnvironment,
					after = currentEnvironment,
				})
			end
			previousEnvironment = currentEnvironment
			local currentState: { [Instance]: string } = {}
			local currentModel: { [Instance]: string } = {}
			local modelChanged = false
			for _, node in stage:GetDescendants() do
				if node:IsA("GuiButton") and not buttons[node] then
					buttons[node] = true
					table.insert(
						activations,
						node.Activated:Connect(function()
							stability.stateChange(tracker)
							table.insert(stateEvents, {
								frame = tracker.frame + 1,
								path = node:GetFullName(),
								before = "idle",
								after = "Activated",
							})
						end)
					)
				end
				local model = { `Visible={node:IsA("GuiObject") and node.Visible}` }
				for _, attribute in { "value", "selected", "busy", "label", "ToastVisible", "FacetPreparing" } do
					local value = node:GetAttribute(attribute)
					if value ~= nil then
						table.insert(model, `{attribute}={value}`)
					end
				end
				if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
					table.insert(model, `Text={node.Text}`)
				end
				if node:IsA("ScrollingFrame") then
					table.insert(model, `CanvasPosition={node.CanvasPosition}`)
				end
				if #model > 0 then
					local state = table.concat(model, "|")
					currentModel[node] = state
					local before = previousModel[node]
					if before ~= nil and before ~= state then
						modelChanged = true
						table.insert(
							stateEvents,
							{ frame = tracker.frame + 1, path = node:GetFullName(), before = before, after = state }
						)
					end
				end
				local value, presented = node:GetAttribute("value"), node:GetAttribute("ToastVisible")
				local text = if (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox"))
						and visible(node, stage)
						and (node:GetStyled("TextTransparency") :: number) < 1
						and not masked(node)
					then node.Text
					else nil
				if value ~= nil or presented ~= nil or text ~= nil then
					local state = `{value}|{presented}|{text}`
					currentState[node] = state
					local before = previousState[node]
					if before ~= nil and before ~= state then
						table.insert(
							stateEvents,
							{ frame = tracker.frame + 1, path = node:GetFullName(), before = before, after = state }
						)
					end
				end
			end
			previousState = currentState
			previousModel = currentModel
			if modelChanged then
				stability.stateChange(tracker)
			end
			local sample = snapshot(stage, identities, serial)
			local changes: { { number } } = {}
			local painted: { Sample } = {}
			local present: { [string]: boolean } = {}
			local encoded: { [string]: Sample } = {}
			for _, item in sample do
				if item.painted then
					table.insert(painted, item)
				end
				present[item.path] = true
				encoded[item.path] = item
				local id = indices[item.path]
				if id == nil then
					table.insert(paths, item.path)
					id = #paths
					indices[item.path] = id
				end
				local previous = trace.previous[item.path]
				local values = { id, item.rect[1], item.rect[2], item.rect[3], item.rect[4] }
				local changed = previous == nil or previous.painted ~= item.painted
				for index, value in item.rect do
					changed = changed or previous == nil or previous.rect[index] ~= value
				end
				if item.text then
					table.insert(values, item.text[1])
					table.insert(values, item.text[2])
					local before = if previous then previous.text else nil
					changed = changed or before == nil or before[1] ~= item.text[1] or before[2] ~= item.text[2]
				end
				if changed then
					table.insert(values, if item.painted then 1 else 0)
					table.insert(changes, values)
				end
			end
			for path in trace.previous do
				if not present[path] then
					table.insert(changes, { indices[path] })
				end
			end
			trace.previous = encoded
			table.insert(frames, changes)
			stability.push(tracker, painted)
		end
	end
	local sampleError: string? = nil
	local connection = RunService.PreRender:Connect(function()
		task.defer(function()
			local ok, problem = xpcall(function(): boolean
				sampleFrame()
				return true
			end, traceback)
			if not ok then
				sampleError = tostring(problem)
				active = false
			end
		end)
	end)
	local ok, problem = pcall(function()
		change()
		repeat
			RunService.PreRender:Wait()
		until sampleError ~= nil
			or (tracker.quiet >= QUIET_FRAMES and tracker.frame >= MINIMUM_FRAMES)
			or tracker.frame >= 300
	end)
	connection:Disconnect()
	for _, activation in activations do
		activation:Disconnect()
	end
	active = false
	assert(ok, tostring(problem))
	assert(sampleError == nil, sampleError)
	local final = root()
	if final and not negative then
		local faults = clipping.inspect(final:FindFirstAncestorWhichIsA("LayerCollector") or final)
		t.check(name .. " settled text is not clipped", #faults == 0, faults)
	end
	t.check(name .. " records visible objects", tracker.seen > 0, tracker.seen)
	t.check(name .. ` reaches {QUIET_FRAMES} unchanged frames`, tracker.quiet >= QUIET_FRAMES, tracker.frame)
	t.check(
		name .. " stable from first visible frame",
		if negative then #tracker.faults > 0 else #tracker.faults == 0,
		{ count = #tracker.faults, first = tracker.faults[1] }
	)
	local failed = (if negative then #tracker.faults == 0 else #tracker.faults > 0) or tracker.quiet < QUIET_FRAMES
	if not failed then
		return tracker
	end
	t.note("geometry paths", paths)
	t.note(
		"frame trace encoding",
		"Deltas continue across observations. Rows contain path index, x, y, width, height, optional text width and height, and a paint flag. A one-value row removes a path. Empty frames repeat the previous frame. Transparent layout objects are recorded; geometry assertions use painted objects."
	)
	local frameParts: { string } = {}
	for first = 1, #frames, 30 do
		local part = `frames-{observation}-{first}.json`
		local changes = {}
		for index = first, math.min(#frames, first + 29) do
			table.insert(changes, frames[index])
		end
		t.attach(part, { firstFrame = first, changes = changes })
		table.insert(frameParts, part)
	end
	local faultParts: { string } = {}
	for first = 1, #tracker.faults, 1000 do
		local part = `faults-{observation}-{first}.json`
		local faults = {}
		for index = first, math.min(#tracker.faults, first + 999) do
			table.insert(faults, tracker.faults[index])
		end
		t.attach(part, faults)
		table.insert(faultParts, part)
	end
	t.note(name .. " frames", { count = #frames, attachments = frameParts })
	t.note(name .. " faults", { count = #tracker.faults, first = tracker.faults[1], attachments = faultParts })
	t.note(name .. " sample phase", "after render callbacks")
	t.note(name .. " state events", stateEvents)
	return tracker
end

return { observe = observe, virtual = virtual, visible = visible, visiblePoint = visiblePoint }
