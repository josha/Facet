--!strict
local typed = require("./lib/typed")
local FixtureRoblox = require("@verify/src/roblox")
type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
local Vector2 = require("./lib/native_engine").types.Vector2
local FRAME = 1 / 60
local worlds = require("./lib/content_world")
local datatypes = require("./lib/native_engine").types
local UDim2 = datatypes.UDim2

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
}
local function lay(world: worlds.World, panel: Frame, size: Vector2)
	local trigger = world.get("Trigger", "TextButton")
	world.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsolutePosition", Vector2.new(300, 300))
	world.engine.environment.poke(FixtureRoblox.assertInstance(trigger), "AbsoluteSize", Vector2.new(200, 40))
	local modal = assert(panel.Parent)
	while modal and modal.Parent and modal.Parent.ClassName ~= "ScreenGui" do
		modal = modal.Parent
	end
	world.engine.environment.poke(modal, "AbsoluteSize", Vector2.new(800, 600))
	world.engine.environment.poke(panel, "AbsoluteSize", size)
	world.engine.environment.poke(world.get("MenuRows", "Frame", panel), "AbsoluteSize", Vector2.new(size.X, size.Y))
end

return {
	FRAME = FRAME,
	UDim2 = UDim2,
	NESTED = NESTED,
	lay = lay,
}
