--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	verifyHarness:suite("native content navigation deltas", function()
		require("./native_content_navigation_buttons")(verifyHarness)
		require("./native_content_navigation_overflow")(verifyHarness)
	end)

	return nil
end
