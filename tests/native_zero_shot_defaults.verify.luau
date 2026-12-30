--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	verifyHarness:suite("zero-shot defaults and ergonomics", function()
		require("./native_zero_shot_defaults_overlays")(verifyHarness)
		require("./native_zero_shot_defaults_reactive_children")(verifyHarness)
	end)
end
