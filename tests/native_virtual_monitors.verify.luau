--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	verifyHarness:suite("native virtual monitors", function()
		require("./native_virtual_monitors_app_layout")(verifyHarness)
		require("./native_virtual_monitors_compact_height")(verifyHarness)
		require("./native_virtual_monitors_card_taps")(verifyHarness)
		require("./native_virtual_monitors_paging")(verifyHarness)
		require("./native_virtual_monitors_input")(verifyHarness)
	end)
end
