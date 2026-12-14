--!strict

local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local parser = require("@std/syntax/parser")
local Rule = require("../../src/checks/lint-rules/facet_boundaries")

return function(harness: Verify.Harness)
	local test = Bdd.create(harness)
	local it, expect = test.it, test.expect
	it("reports fresh UI bindings and manual gamepad focus but accepts inherited controls", function()
		local hits = Rule.lint(
			parser.parse([[
			local Library = require("@facet")
			local bound = Library.bind(core, engine)
			local app = Facet.app(options)
			local UI = Facet.controls(runtime, {})
			gui.SelectedObject = button
			button.NextSelectionLeft = previous
		]]).root,
			nil
		)
		expect(#hits):toBe(5)
		expect(hits[1].message):toContain("Facet.bind")
		expect(hits[4].category):toBe("focus")
		expect(#Rule.lint(
			parser.parse([[
			local UI = Facet.controls(runtime)
			return UI.Dialog { app.UI.Button { label = "Close" } }
		]]).root,
			nil
		)):toBe(0)
	end)
end
