--!strict
local typed = require("./lib/typed")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
local Facet = require("../src")
local worlds = require("./lib/content_world")
local Compose: ComposeModule = Facet.Compose
local datatypes = require("./lib/native_engine").types
local UDim2, UDim, Vector2 = datatypes.UDim2, datatypes.UDim, datatypes.Vector2
local FRAME = 1 / 60
local function items(count: number, log: { string }?): { Facet.MenuItem }
	local out: { Facet.MenuItem } = {}
	for index = 1, count do
		local row: Facet.MenuCommand = {
			id = `row{index}`,
			label = `Row {index}`,
			onSelect = function()
				if log then
					table.insert(log, `row{index}`)
				end
			end,
		}
		out[index] = row
	end
	return out
end

local menuItem: (MenuItem) -> MenuItem = typed
local NESTED = {
	menuItem({ id = "plain", label = "Plain", onSelect = function() end }),
	menuItem({
		id = "adjust",
		label = "Adjust",
		children = typed<<{ MenuItem }>>({
			{ id = "head", label = "Head", onSelect = function() end },
			{ id = "body", label = "Body", onSelect = function() end },
		}),
	}),
	menuItem({ id = "skin", label = "Skin", onSelect = function() end }),
}
local function labelled(spec: Facet.MenuSpec, options: ControlOptions?): worlds.World
	local fields = table.clone(spec)
	if fields.trigger == nil and fields.label == nil then
		fields.label = "Options"
	end
	return worlds.new(function(UI, Host)
		return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), UI.Menu "M"(fields) }
	end, options or { motionLevel = "none" })
end
local function panelOf(world: worlds.World)
	return world.get("MenuPanel", "Frame", world.screen.Parent)
end
local function modalOf(world: worlds.World, panel: Frame)
	local modal = panel.Parent
	while modal and modal.Parent and modal.Parent ~= world.screen and modal.Parent.ClassName ~= "ScreenGui" do
		modal = modal.Parent
	end
	return modal
end
local function lay(world: worlds.World, panel: Frame, at: Vector2, size: Vector2, panelSize: Vector2)
	local trigger = world.get("Trigger", "TextButton")
	world.engine.environment.poke(trigger, "AbsolutePosition", at)
	world.engine.environment.poke(trigger, "AbsoluteSize", size)
	world.engine.environment.poke(Nodes.as(modalOf(world, panel), "Frame"), "AbsoluteSize", Vector2.new(800, 600))
	world.engine.environment.poke(panel, "AbsoluteSize", panelSize)
end
local function open(world: worlds.World)
	Nodes.fire(world.get("Trigger", "TextButton").Activated)
	return panelOf(world)
end

return {
	Compose = Compose,
	UDim2 = UDim2,
	UDim = UDim,
	Vector2 = Vector2,
	FRAME = FRAME,
	items = items,
	NESTED = NESTED,
	labelled = labelled,
	panelOf = panelOf,
	modalOf = modalOf,
	lay = lay,
	open = open,
}
