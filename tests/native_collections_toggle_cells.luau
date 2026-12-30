--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	local Compose = require("../src/vendor/compose/src/core")
	local setup = require("./native_collections_fixtures").setup
	local scenario = Cases.bdd(it, "native_collections::container presentation and shared cells::")

	scenario("keeps toggle and menu cells on their native controls", function()
		local _, runtime, UI, target = setup()
		local value = Compose.cell(false)
		local stop, node = Nodes.mount(runtime, function()
			return UI.CellEditor {
				editor = "toggle",
				value = value,
				onChange = function(v: unknown)
					assert(type(v) == "boolean")
					value:set(v)
				end,
			}
		end, target, "Frame")
		local toggle = Nodes.as(node:FindFirstChild("Editor"), "TextButton")
		expect((toggle:IsA("TextButton"))):toBe(true)
		Nodes.fire(toggle.Activated)
		expect((value:peek())):toBe(true)
		stop()
		local selected = Compose.cell("Blue")
		stop, node = Nodes.mount(runtime, function()
			return UI.CellEditor {
				editor = "menu",
				value = selected,
				options = { { value = "Blue", label = "Blue" }, { value = "Red", label = "Red" } },
				onChange = function(v: unknown)
					assert(type(v) == "string")
					selected:set(v)
				end,
			}
		end, target, "Frame")
		expect(node:FindFirstChild("Trigger", true) ~= nil):toBe(true)
		expect((node:FindFirstChildWhichIsA("TextBox", true))):toBe(nil)
		stop()
	end)
end
