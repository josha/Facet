--!strict
local Nodes = require("./lib/nodes")
local VerifyRoblox = require("@verify/src/roblox")
type Record = { id: number, label: string }
local Compose = require("../src/vendor/compose/src/core")
local setup = require("./native_collections_fixtures").setup
local records = require("./native_collections_fixtures").records
local key = require("./native_collections_fixtures").key
local button = require("./native_collections_fixtures").button
type EditableSpec = { read selected: { [number]: boolean }?, read [string]: unknown }
local function editableWorld(input: string, spec: EditableSpec, list: boolean?)
	local engine, runtime, UI, target, gui, ctx = setup({ userInputService = {} })
	local service = assert(ctx.config.userInputService)
	engine.environment.poke(
		VerifyRoblox.assertInstance(service),
		"PreferredInput",
		engine.types.Enum.PreferredInput:FromName(input)
	)
	local reorders: { { keys: { number }, slot: number } } = {}
	local deletes: { { number } } = {}
	local selection = Compose.cell<<{ [number]: boolean }>>(spec.selected or {})
	local base: { [string]: unknown } = {
		from = records(4),
		key = key,
		itemSize = 40,
		selection = selection,
		selectionMode = "multiple",
		onReorder = function(keys: { number }, slot: number)
			table.insert(reorders, { keys = keys, slot = slot })
		end,
		onDelete = function(keys: { number })
			table.insert(deletes, keys)
		end,
	}
	for field, value in spec do
		if field ~= "selected" then
			base[field] = value
		end
	end
	if list then
		base.render = function(current: Compose.ReadOnlyValue<Record>): GuiObject
			return button(UI, current)
		end
	else
		base.columns = { { id = "label", label = "Label", width = 100 } }
	end
	local stop, node = Nodes.mount(runtime, function()
		return Nodes.method(UI, if list then "VirtualList" else "Table")(base)
	end, target, "GuiObject")
	local body = Nodes.as(if list then node else node:FindFirstChild("Body"), "ScrollingFrame")
	engine.environment.poke(VerifyRoblox.assertInstance(body), "AbsoluteWindowSize", engine.types.Vector2.new(300, 200))
	engine.environment.poke(VerifyRoblox.assertInstance(body.Parent), "AbsoluteSize", body.AbsoluteWindowSize)
	local function pressed(name: string)
		Nodes.fire(
			Nodes.as(
				Nodes.as(target:FindFirstChild("Facet" .. name), "InputContext"):FindFirstChild(name),
				"InputAction"
			).Pressed
		)
	end
	local function row(rowKey: number)
		return Nodes.as(body:FindFirstChild(tostring(rowKey), true), "Frame")
	end
	return {
		engine = engine,
		gui = gui,
		service = service,
		node = node,
		body = body,
		row = row,
		pressed = pressed,
		reorders = reorders,
		deletes = deletes,
		selection = selection,
		stop = function()
			stop()
			runtime:dispose()
		end,
	}
end

return {
	editableWorld = editableWorld,
}
