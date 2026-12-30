--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local Facet = require("../src")
	local setup = require("./native_focus_model_fixtures").setup

	describe("traversalWrap (DK-3)", function()
		it("traversalWrap = false stops Tab at the last control and Shift+Tab at the first", {
			id = "native_focus_model::traversalWrap (DK-3)::traversalWrap = false stops Tab at the last control and Shift+Tab at the first",
			run = function()
				local w = setup(function(UI)
					local page = UI.Screen "Page" {
						UI.Button "A" { label = "A" },
						UI.Button "B" { label = "B" },
					}
					UI.responder(page, { passive = false, traversalWrap = false })
					return page
				end)
				w.tab()
				w.tab()
				expect((w.selected())):toBe("B")
				w.tab()
				expect((w.selected())):toBe("B")
				w.tab(true)
				expect((w.selected())):toBe("A")
				w.tab(true)
				expect((w.selected())):toBe("A")
				w.stop()
			end,
		})
	end)

	describe("keyboardNavigation = false", function()
		local case = Cases.bdd(it, "native_focus_model::keyboardNavigation = false::")
		case("binds no Tab and no Space; Return still activates", function()
			local w = setup(function(UI)
				return UI.Screen "Page" { UI.Button "A" { label = "A" } }
			end, { keyboardNavigation = false })
			w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
			expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(false)
			expect((w.activateKeys())):toEqual({ "Return" })
			w.stop()
		end)
		case("true (and the default) binds Tab, and Space next to Return on a selected Button", function()
			local options: { Facet.ControlOptions } = { {}, { keyboardNavigation = true } }
			for _, options in options do
				local w = setup(function(UI)
					return UI.Screen "Page" { UI.Button "A" { label = "A" } }
				end, options)
				expect(Nodes.as(w.find("FacetTraversal", w.parent), "InputContext").Enabled):toBe(true)
				w.gui.SelectedObject = Nodes.as(w.find("A"), "TextButton")
				expect((w.activateKeys())):toEqual({ "Return", "Space" })
				w.stop()
			end
		end)
	end)
end
