--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	verifyHarness:suite("native menu parity with main", function()
		require("./native_menu_font_preparation")(verifyHarness)
		require("./native_menu_dimming")(verifyHarness)
		require("./native_menu_submenus")(verifyHarness)
	end)
end
