--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")
local hostSelection = require("../src/ui/host_selection")
local Shared = require("../src/ui/types")
local VerifyRoblox = require("@verify/src/roblox")
local engineLib = require("./lib/native_engine")
local Vector2 = engineLib.types.Vector2

type Engine = typeof(engineLib.new())

local function make<T>(engine: Engine, className: string): T
	return (engine.new(className) :: unknown) :: T
end

local function selection(gui: GuiService, frames: unknown?): Shared.HostSelection
	local runtime = if frames ~= nil then { host = { frames = frames } } else nil
	local ctx = ({ config = { guiService = gui }, runtime = runtime } :: unknown) :: Shared.Context
	return hostSelection(ctx, function()
		return error("observe is not used here")
	end)
end

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect

	describe("host selection", function()
		it("skips a target the engine would reject and selects it once it is on screen", {
			id = "host_selection::host selection::skips a target the engine would reject and selects it once it is on screen",
			run = function()
				local engine = engineLib.new()
				local gui: GuiService = make<<GuiService>>(engine, "GuiService")
				local screen: ScreenGui = make<<ScreenGui>>(engine, "ScreenGui")
				screen.Enabled = true
				local panel: Frame = make<<Frame>>(engine, "Frame")
				panel.Parent = screen
				local field: TextButton = make<<TextButton>>(engine, "TextButton")
				field.Parent = panel
				local seam = selection(gui)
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
		it("holds a target until its arriving sheet is interactive and on screen, and never past the deadline", {
			id = "host_selection::host selection::holds a target until its arriving sheet is interactive and on screen, and never past the deadline",
			run = function()
				local engine = engineLib.new()
				local poke = engine.environment.poke
				local function place(object: GuiObject, x: number, y: number, width: number, height: number)
					poke(VerifyRoblox.assertInstance(object), "AbsolutePosition", Vector2.new(x, y))
					poke(VerifyRoblox.assertInstance(object), "AbsoluteSize", Vector2.new(width, height))
				end
				local listeners: { (number) -> () } = {}
				local function step(seconds: number)
					for _, listener in table.clone(listeners) do
						listener(seconds)
					end
				end
				local frames = {
					onFrame = function(listener: (number) -> ()): () -> ()
						table.insert(listeners, listener)
						return function()
							local at = table.find(listeners, listener)
							if at then
								table.remove(listeners, at)
							end
						end
					end,
				}
				local gui: GuiService = make<<GuiService>>(engine, "GuiService")
				local screen: ScreenGui = make<<ScreenGui>>(engine, "ScreenGui")
				screen.Enabled = true
				poke(VerifyRoblox.assertInstance(screen), "AbsoluteSize", Vector2.new(800, 600))
				local arrival: Frame = make<<Frame>>(engine, "Frame")
				arrival.Parent = screen
				local field: TextButton = make<<TextButton>>(engine, "TextButton")
				field.Parent = arrival
				local below: TextButton = make<<TextButton>>(engine, "TextButton")
				below.Parent = screen
				local seam = selection(gui, frames)
				arrival.Interactable = false
				place(field, 20, 720, 200, 40)
				seam.set(field)
				step(1 / 60)
				expect(gui.SelectedObject):toBeNil()
				arrival.Interactable = true
				step(1 / 60)
				expect(gui.SelectedObject):toBeNil()
				place(field, 20, 520, 200, 40)
				step(1 / 60)
				expect(gui.SelectedObject == field):toBe(true)
				expect(#listeners):toBe(0)
				seam.set(nil)
				arrival.Interactable = false
				place(field, 20, 720, 200, 40)
				seam.set(field)
				arrival.Interactable = true
				for _ = 1, 50 do
					step(1 / 60)
				end
				expect(gui.SelectedObject == field):toBe(true)
				arrival.Interactable = false
				seam.set(field)
				place(below, 20, 700, 200, 40)
				seam.set(below)
				expect(gui.SelectedObject == below):toBe(true)
				expect(#listeners):toBe(0)
			end,
		})
	end)
end
