--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	verifyHarness:suite("native ButtonGuide", function()
		require("./native_button_guide_input_class")(verifyHarness)
		require("./native_button_guide_entries")(verifyHarness)
	end)
end
