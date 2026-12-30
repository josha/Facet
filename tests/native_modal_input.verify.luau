--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	verifyHarness:suite("native modal: the scrim sinks input", function()
		require("./native_modal_input_scrolling")(verifyHarness)
		require("./native_modal_input_pointer")(verifyHarness)
	end)
end
