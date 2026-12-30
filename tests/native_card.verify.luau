--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe = test.describe

	describe("native Card", function()
		require("./native_card_shadow")(verifyHarness)
		require("./native_card_badges")(verifyHarness)
		require("./native_card_actions")(verifyHarness)
		require("./native_card_collection_rows")(verifyHarness)
	end)

	return nil
end
