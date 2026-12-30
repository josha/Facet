--!strict
local Types = require("./types")
local InputTypes = require("./input_types")
local outsidePress = require("./outside_press")
local activation = {}

export type EditAction = {
	id: string?,
	label: Types.ValueString,
	icon: Types.ValueString?,
	role: InputTypes.ButtonRole?,
	enabled: (Types.Use?) -> boolean,
	onActivate: () -> (),
}

local editors: { [Instance]: EditAction } = setmetatable({}, { __mode = "ks" })

function activation.provideEdit(node: Instance, action: EditAction): () -> ()
	editors[node] = action
	return function()
		editors[node] = nil
	end
end

function activation.edits(root: Instance): { EditAction }
	local result = {}
	if editors[root] then
		table.insert(result, editors[root])
	end
	for _, node in root:GetDescendants() do
		if editors[node] then
			table.insert(result, editors[node])
		end
	end
	return result
end

type Listener = (InputObject?, number?) -> ()

local owned: { [Instance]: { Listener } } = setmetatable({}, { __mode = "ks" })
local activators: { [Instance]: Listener } = setmetatable({}, { __mode = "ks" })

function activation.mark(node: Instance): () -> ()
	if owned[node] == nil then
		owned[node] = {}
	end
	return function()
		owned[node] = nil
	end
end

function activation.marked(node: Instance): boolean
	return owned[node] ~= nil
end

function activation.listen(node: Instance, listener: Listener): () -> ()
	local list = owned[node]
	if list == nil then
		list = {}
		owned[node] = list
	end
	table.insert(list, listener)
	return function()
		local current = owned[node]
		if current then
			local index = table.find(current, listener)
			if index then
				table.remove(current, index)
			end
		end
	end
end

function activation.own(node: Instance, activate: Listener): () -> ()
	if owned[node] == nil then
		owned[node] = {}
	end
	activators[node] = activate
	return function()
		owned[node] = nil
		activation.withdraw(node, activate)
	end
end

local interceptors: { [Instance]: { (unknown) -> boolean } } = setmetatable({}, { __mode = "ks" })

function activation.intercept(node: Instance, listener: (unknown) -> boolean): () -> ()
	local listeners = interceptors[node] or {}
	interceptors[node] = listeners
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

function activation.intercepted(node: Instance, input: unknown): boolean
	local listeners = interceptors[node]
	if listeners then
		for index = #listeners, 1, -1 do
			if listeners[index](input) then
				return true
			end
		end
	end
	return false
end

function activation.offer(node: Instance, activate: Listener)
	activators[node] = activate
end

function activation.withdraw(node: Instance, activate: Listener)
	if activators[node] == activate then
		activators[node] = nil
	end
end

function activation.provide(node: Instance, activate: Listener): () -> ()
	activators[node] = activate
	return function()
		activation.withdraw(node, activate)
	end
end

function activation.has(node: Instance): boolean
	return activators[node] ~= nil
end

function activation.trigger(node: Instance, input: InputObject?, clicks: number?): boolean
	local activate = activators[node]
	if activate == nil then
		return false
	end
	activate(input, clicks)
	return true
end

function activation.notify(node: Instance, input: InputObject?, clicks: number?)
	local list = owned[node]
	if list == nil then
		return
	end
	for _, listener in table.clone(list) do
		listener(input, clicks)
	end
end

type Mark = "waiting" | "armed"
local consumed: { [unknown]: Mark } = setmetatable({}, { __mode = "ks" })
local watched: { [InputObject]: RBXScriptConnection } = setmetatable({}, { __mode = "ks" })

local function stateful(input: unknown): InputObject?
	if typeof(input) == "Instance" and input:IsA("InputObject") and input.UserInputState ~= nil then
		return input
	end
	return nil
end

local function unwatch(input: unknown)
	local object = stateful(input)
	local connection = if object then watched[object] else nil
	if object and connection then
		watched[object] = nil
		connection:Disconnect()
	end
end

local function settle(input: InputObject)
	local mark = consumed[input]
	if mark == nil then
		unwatch(input)
	elseif input.UserInputState.Name ~= "Begin" then
		consumed[input] = "armed"
	elseif mark == "armed" then
		consumed[input] = nil
		unwatch(input)
	end
end

local function watch(input: InputObject)
	if watched[input] then
		return
	end
	local reference: { InputObject } = setmetatable({ input }, { __mode = "vs" })
	watched[input] = input:GetPropertyChangedSignal("UserInputState"):Connect(function()
		local current = reference[1]
		if current then
			settle(current)
		end
	end)
end

function activation.consume(input: unknown)
	if input == nil then
		return
	end
	local object = stateful(input)
	if object then
		consumed[object] = if object.UserInputState.Name == "Begin" then "waiting" else "armed"
		watch(object)
	else
		consumed[input] = "armed"
	end
end

function activation.release(input: unknown)
	if input ~= nil then
		consumed[input] = nil
		unwatch(input)
	end
end

function activation.renew(input: unknown)
	if input ~= nil and consumed[input] == "armed" then
		activation.release(input)
	end
end

function activation.consumed(input: unknown): boolean
	return input ~= nil and consumed[input] ~= nil
end

function activation.install(ctx: Types.Context): ()
	ctx.Compose.cleanup(outsidePress.began(ctx, activation.release))
end

local pressers: { [Instance]: (InputObject) -> () } = setmetatable({}, { __mode = "ks" })

function activation.providePress(node: Instance, press: (InputObject) -> ()): () -> ()
	pressers[node] = press
	return function()
		if pressers[node] == press then
			pressers[node] = nil
		end
	end
end

function activation.pressable(node: Instance): boolean
	return pressers[node] ~= nil
end

function activation.press(node: Instance, input: InputObject)
	local press = pressers[node]
	if press then
		press(input)
	end
end

local drags: { [Instance]: (string, Vector2?) -> boolean } = setmetatable({}, { __mode = "ks" })

function activation.provideDrag(node: Instance, listener: (string, Vector2?) -> boolean): () -> ()
	drags[node] = listener
	return function()
		drags[node] = nil
	end
end

function activation.drag(node: Instance?, phase: string, position: Vector2?): boolean
	while node do
		local listener = drags[node]
		if listener then
			return listener(phase, position)
		end
		node = node.Parent
	end
	return false
end

return activation
