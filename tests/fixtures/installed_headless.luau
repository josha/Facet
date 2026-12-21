--!strict
local Facet = require("../../src")
local Headless = require("../../src/headless")

return function(verify: Headless.Verify<unknown>): string
	local world = Headless.world(verify)
	local facet = (Facet :: unknown) :: Headless.Facet
	return Headless.mountEach(facet, world, {
		Hello = function(controls: unknown): unknown
			local UI = (controls :: unknown) :: Facet.Controls
			return UI.Screen "Hello" { UI.Text { text = "Hello" } }
		end,
		Shop = function(controls: unknown, presented: Headless.Cell): unknown
			local UI = (controls :: unknown) :: Facet.Controls
			return UI.Sheet "Shop" {
				isPresented = (presented :: unknown) :: Facet.Value<boolean>,
				title = "Shop",
				content = function(): Instance
					return UI.Button "Buy" { label = "Buy" }
				end,
			}
		end,
	}).text
end
