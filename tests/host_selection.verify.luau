--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local hostSelection = require("../src/ui/host_selection")
local Shared = require("../src/ui/types")
local engineLib = require("./lib/native_engine")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect

	describe("host selection", function()
		it("skips a target the engine would reject and selects it once it is on screen", {
			id = "host_selection::host selection::skips a target the engine would reject and selects it once it is on screen",
			run = function()
				local engine = engineLib.new()
				local function make<T>(className: string): T
					return (engine.new(className) :: unknown) :: T
				end
				local gui: GuiService = make<<GuiService>>("GuiService")
				local screen: ScreenGui = make<<ScreenGui>>("ScreenGui")
				screen.Enabled = true
				local panel: Frame = make<<Frame>>("Frame")
				panel.Parent = screen
				local field: TextButton = make<<TextButton>>("TextButton")
				field.Parent = panel
				local ctx = ({ config = { guiService = gui } } :: unknown) :: Shared.Context
				local seam = hostSelection(ctx, function()
					return error("observe is not used here")
				end)
				panel.Visible = false
				seam.set(field)
				expect(gui.SelectedObject):toBeNil()
				panel.Visible = true
				field.Parent = nil
				seam.set(field)
				expect(gui.SelectedObject):toBeNil()
				field.Parent = panel
				seam.set(field)
				expect(gui.SelectedObject == field):toBe(true)
				seam.set(nil)
				expect(gui.SelectedObject):toBeNil()
			end,
		})
	end)
end
