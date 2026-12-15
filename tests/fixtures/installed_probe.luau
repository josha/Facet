--!strict
local Facet = require("../../src")
local core = require("../../src/vendor/compose/src/core")
local design = require("../../src/vendor/compose/src/design")

return table.concat({
	`version={Facet.VERSION}`,
	`compose={if Facet.Compose == core then "mounted" else "other"}`,
	`design={if Facet.design().Design == design then "mounted" else "other"}`,
}, " ")
