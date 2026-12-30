--!strict
local Nodes = require("./lib/nodes")
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local FixtureComposeTypes = require("../src/vendor/compose/src/core")
local worlds = require("./lib/content_world")
local Compose = require("./native_card_fixtures").Compose
local cardSpec = require("./native_card_fixtures").cardSpec
local function stacked(
	reduced: FixtureComposeTypes.Value<boolean>,
	container: string?,
	keepActivate: boolean?
): worlds.World
	local spec = cardSpec({})
	spec.image = nil
	if not keepActivate then
		spec.onActivate = nil
	end
	local world = assert(worlds.new(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame {
			Name = "Stack",
			Host.UIListLayout {},
			UI.Card "C"(spec),
		}
	end, {
		motionLevel = Compose.formula(function(use: FixtureComposeTypes.Use): "none" | "normal"
			return if use(reduced) then "none" else "normal"
		end),
	}))
	if container then
		Nodes.as(world.find("Stack"), "Frame"):AddTag(container)
	end
	world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(230, 137))
	return world
end

return {
	stacked = stacked,
}
