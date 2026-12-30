--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
local Facet = require("../src")
local worlds = require("./lib/content_world")
local Compose: ComposeModule = Facet.Compose
local UDim2 = require("./lib/native_engine").types.UDim2
local function menuWorld<T>(spec: Facet.MenuSpec<T>, options: ControlOptions?): worlds.World
	local world = worlds.new(function(UI, Host)
		return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), UI.Menu "M"(spec) }
	end, options or { motionLevel = "none" })
	return world
end
local function everywhere(world: worlds.World, name: string): GuiObject
	return world.get(name, "GuiObject", world.screen.Parent)
end
local function openMenu(world: worlds.World, select: boolean?)
	local trigger = world.get("Trigger", "TextButton")
	if select then
		world.engine.environment.fakeOn(world.input, "GetLastInputType", function()
			return world.engine.types.Enum.UserInputType.Keyboard
		end)
		world.gui.SelectedObject = trigger
	end
	Nodes.fire(trigger.Activated)
	return world.get("MenuPanel", "Frame", world.screen.Parent)
end
local function items(count: number, prefix: string?, extra: ((number) -> Nodes.Fields)?): { Facet.MenuItem<string> }
	local out: { Facet.MenuItem<string> } = {}
	for index = 1, count do
		local item: Facet.MenuCommand =
			{ id = `{prefix or "row"}{index}`, label = `Row {index}`, onSelect = function() end }
		if extra then
			Nodes.merge(item, extra(index))
		end
		out[index] = item
	end
	return out
end
local function place(world: worlds.World, panel: Frame, triggerAt: Vector2, triggerSize: Vector2, panelSize: Vector2)
	local trigger = world.get("Trigger", "TextButton")
	world.engine.environment.poke(trigger, "AbsolutePosition", triggerAt)
	world.engine.environment.poke(trigger, "AbsoluteSize", triggerSize)
	local modal = assert(panel.Parent)
	while modal and modal.Parent and modal.Parent ~= world.screen and modal.Parent.ClassName ~= "ScreenGui" do
		modal = modal.Parent
	end
	world.engine.environment.poke(modal, "AbsoluteSize", world.V2(800, 600))
	world.engine.environment.poke(panel, "AbsoluteSize", panelSize)
end

return {
	Compose = Compose,
	menuWorld = menuWorld,
	everywhere = everywhere,
	openMenu = openMenu,
	items = items,
	place = place,
}
