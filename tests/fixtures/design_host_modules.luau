--!strict
local Facet = require("../../src")
local loadEditor: (string) -> Facet.DesignEditorModule = require

return {
	Facet = Facet,
	Editor = loadEditor("@compose/design-editor"),
}
