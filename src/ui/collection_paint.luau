--!strict
local Types = require("./types")
local ComposeTypes = require("../vendor/compose/src/core")
local textMeasure = require("./text_measure")

type Gate = {
	root: GuiObject,
	ready: ComposeTypes.Value<boolean>,
	runtime: ComposeTypes.Runtime,
	render: RBXScriptSignal?,
	signalled: boolean,
	waiting: boolean,
	closed: boolean,
	attempts: number,
	poll: Poll?,
	geometry: { RBXScriptConnection }?,
	changed: RBXScriptConnection?,
}
type Poll = { gates: { [Gate]: boolean }, queue: { Gate }, count: number, stop: (() -> ())? }
local polls: { [unknown]: Poll } = setmetatable({}, { __mode = "ks" })

local REVEAL_DEADLINE = 120

local function painted(node: Instance): boolean
	if node:IsA("GuiObject") then
		if not node.Visible then
			return true
		end
		if node:GetAttribute("FacetBuilt") == false then
			return false
		end
		if node:IsA("ViewportFrame") and node:GetAttribute("FacetMediaReady") == false then
			return false
		end
		if
			(node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox"))
			and node.Text ~= ""
			and node.TextTransparency < 1
		then
			if textMeasure.pending(node) then
				return false
			end
			local box, bounds = node.AbsoluteSize, node.TextBounds
			if box.X <= 0 or box.Y <= 0 or bounds.X <= 0 or bounds.Y <= 0 then
				return false
			end
		end
	end
	for _, child in node:GetChildren() do
		if not painted(child) then
			return false
		end
	end
	return true
end

local function sampled(root: GuiObject): boolean
	local box = root.AbsoluteSize
	return box.X > 0 and box.Y > 0 and painted(root)
end

local function listen(node: Instance, root: GuiObject, geometry: { RBXScriptConnection }, changed: () -> ())
	if node:IsA("GuiObject") then
		if node ~= root then
			table.insert(geometry, node:GetPropertyChangedSignal("AbsoluteSize"):Connect(changed))
		end
		table.insert(geometry, node:GetPropertyChangedSignal("Visible"):Connect(changed))
		if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
			table.insert(geometry, node:GetPropertyChangedSignal("TextBounds"):Connect(changed))
		end
	end
end

local function halt(gate: Gate)
	local geometry = gate.geometry
	if geometry then
		gate.geometry = nil
		for _, connection in geometry do
			connection:Disconnect()
		end
	end
	local held = gate.poll
	if not gate.waiting or held == nil then
		return
	end
	gate.waiting = false
	held.gates[gate] = nil
	held.count -= 1
	local stop = held.stop
	if held.count == 0 and stop then
		held.stop = nil
		stop()
	end
end

local step: (Gate) -> ()

local function arm(gate: Gate)
	local render, frames = gate.render, gate.runtime.host.frames
	if gate.closed or gate.waiting or (not render and not frames) then
		return
	end
	local key: unknown = gate.runtime
	local found = polls[key]
	if found == nil then
		local created: Poll = { gates = {}, queue = {}, count = 0 }
		found = created
		polls[key] = created
	end
	local held = found
	gate.poll = held
	gate.waiting = true
	held.gates[gate] = true
	held.count += 1
	if held.stop then
		return
	end
	local function run()
		local queue = held.queue
		for waiting in held.gates do
			table.insert(queue, waiting)
		end
		for _, waiting in queue do
			if held.gates[waiting] then
				step(waiting)
			end
		end
		table.clear(queue)
	end
	if render then
		local connection = render:Connect(run)
		held.stop = function()
			connection:Disconnect()
		end
	else
		held.stop = assert(frames).onFrame(run)
	end
end

local function settle(gate: Gate)
	if gate.signalled then
		halt(gate)
	else
		arm(gate)
	end
end

step = function(gate: Gate)
	if gate.closed then
		return
	end
	local root, ready = gate.root, gate.ready
	local box = root.AbsoluteSize
	if box.X <= 0 or box.Y <= 0 then
		ready:set(false)
		settle(gate)
		return
	end
	if ready:peek() then
		if gate.signalled then
			halt(gate)
		end
		return
	end
	gate.attempts += 1
	if painted(root) or gate.attempts >= REVEAL_DEADLINE then
		ready:set(true)
		settle(gate)
		return
	end
	if gate.signalled and gate.geometry == nil then
		local geometry: { RBXScriptConnection } = {}
		gate.geometry = geometry
		local function changed()
			arm(gate)
		end
		listen(root, root, geometry, changed)
		for _, node in root:GetDescendants() do
			listen(node, root, geometry, changed)
		end
	end
	arm(gate)
end

local function close(gate: Gate)
	if gate.closed then
		return
	end
	gate.closed = true
	if gate.changed then
		gate.changed:Disconnect()
	end
	halt(gate)
end

local function atRest(
	ctx: Types.Context,
	root: GuiObject,
	measure: ((ComposeTypes.Use, Vector2) -> ())?
): ComposeTypes.ReadOnlyValue<boolean>
	local size = ctx.observe.AbsoluteSize(root)
	return ctx.runtime.settled {
		restart = function(use: ComposeTypes.Use): boolean
			local box = use(size)
			if measure then
				measure(use, box)
			end
			return box.X > 0 and box.Y > 0
		end,
		ready = function(): boolean
			return sampled(root)
		end,
		sample = function(): { number }
			local values: { number } = {}
			local function add(vector: Vector2)
				table.insert(values, vector.X)
				table.insert(values, vector.Y)
			end
			add(root.AbsoluteSize)
			local parent = root.Parent
			if parent and parent:IsA("GuiObject") then
				add(parent.AbsoluteSize)
			end
			for _, node in root:GetDescendants() do
				if node:IsA("GuiObject") then
					add(node.AbsoluteSize)
					if node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox") then
						add(node.TextBounds)
					end
				end
			end
			return values
		end,
		equals = function(left: { number }, right: { number }): boolean
			if #left ~= #right then
				return false
			end
			for index, value in left do
				if right[index] ~= value then
					return false
				end
			end
			return true
		end,
	}
end

return function(
	ctx: Types.Context,
	root: GuiObject,
	measure: ((ComposeTypes.Use, Vector2) -> ())?,
	rest: boolean?,
	rowSignals: boolean?
): (ComposeTypes.ReadOnlyValue<boolean>, (() -> ())?)
	local runtime = ctx.runtime
	if rest and runtime.host.frames and not sampled(root) then
		return atRest(ctx, root, measure), nil
	end
	local service = ctx.config.services.RunService
	local render = if service then service.PreRender else nil
	local gate: Gate = {
		root = root,
		ready = ctx.Compose.cell(false),
		runtime = runtime,
		render = render,
		signalled = rowSignals == true or (not render and not runtime.host.frames),
		waiting = false,
		closed = false,
		attempts = 0,
	}
	if gate.signalled then
		gate.changed = root:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			arm(gate)
		end)
	end
	local release = ctx.Compose.cleanup(function()
		close(gate)
	end)
	if measure then
		local size = ctx.observe.AbsoluteSize(root)
		ctx.Compose.watch(function(use: ComposeTypes.Use)
			measure(use, use(size))
			step(gate)
		end)
	else
		step(gate)
	end
	return gate.ready, release
end
