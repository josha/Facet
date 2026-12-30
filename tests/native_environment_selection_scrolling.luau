--!strict
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Compose = require("./native_environment_fixtures").Compose
	local world = require("./native_environment_fixtures").world
	local owned = require("./native_environment_fixtures").owned
	local case =
		Cases.harness(verifyHarness, "native_environment::focus ring: the engine draws the theme's focus look::")
	local ring = require("./native_environment_focus_fixtures").ring

	case("keeps native selection scrolling ahead of a reactive batch", function()
		local w, _, stop = ring(nil, { preferredInput = "Gamepad" })
		w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
			return w.Enum.UserInputType.Gamepad1
		end)
		local V = w.engine.types.Vector2
		local screen = w.engine.new("ScreenGui")
		local list = w.engine.new("ScrollingFrame")
		list.Parent = screen
		w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsolutePosition", V.zero)
		w.engine.environment.poke(FixtureRoblox.assertInstance(list), "AbsoluteWindowSize", V.new(300, 200))
		w.engine.environment.poke(list, "AbsoluteCanvasSize", V.new(300, 2000))
		local row = w.engine.new("TextButton")
		row.Parent = list
		w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V.new(0, 800))
		w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsoluteSize", V.new(300, 44))
		Compose.reactor.batch(w.runtime.reactor, function()
			w.gui.SelectedObject = row
			list.CanvasPosition = V.new(0, 644)
		end)
		Verify.expect(list.CanvasPosition.Y):toBe(644)
		stop()
	end)

	case("shares the one engine selection object among apps and gives back what was there before", function()
		local w = world(nil, { environment = { preferredInput = "Gamepad" } })
		local playerGui = w.engine.new("PlayerGui")
		local own = w.engine.new("Frame")
		playerGui.SelectionImageObject = own
		local stopA = owned(w.runtime, function()
			w.UI.focusRing(playerGui)
		end)
		local first = playerGui.SelectionImageObject
		local stopB = owned(w.runtime, function()
			w.UI.focusRing(playerGui)
		end)
		local second = playerGui.SelectionImageObject
		Verify.expect(first ~= own and second ~= own):toBe(true)
		stopB()
		Verify.expect(playerGui.SelectionImageObject):toBe(first)
		stopA()
		Verify.expect(playerGui.SelectionImageObject):toBe(own)
		w.stop()
	end)

	case("an app with focusRing = false leaves a game's own selection object alone", function()
		for _, wanted in { true, false } do
			local engine = require("./lib/native_engine").new()
			local gui, input = engine.new("GuiService"), engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return nil
			end)
			local playerGui = engine.new("PlayerGui")
			local own = engine.new("Frame")
			playerGui.SelectionImageObject = own
			local app = Facet.app({
				runtime = Facet.Roblox.createRuntime(engine),
				types = engine.types,
				parent = playerGui,
				guiService = gui,
				services = { GuiService = gui, UserInputService = input },
				focusRing = if wanted then nil else false,
			})
			local stop = app.mount(function()
				return app.UI.Button "Play" { label = "Play" }
			end)
			Verify.expect(`{wanted} {playerGui.SelectionImageObject == own}`):toBe(`{wanted} {not wanted}`)
			stop()
			Verify.expect(playerGui.SelectionImageObject):toBe(own)
		end
	end)
end
