--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Roblox = require("@verify/src/roblox")
	local Lute = require("@verify/src/lute")
	local engines = require("./lib/native_engine")

	type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	verifyHarness:suite("native modifier activation: Return reads modifiers from the simulated keyboard", function()
		verifyHarness:case("Return and Shift-Return both activate a selected button", function(check)
			local roots: { Roblox.Instance } = {}
			local engine, bridge = engines.new({
				layout = {
					roots = function()
						return roots
					end,
					viewport = function()
						return { X = 800, Y = 600 }
					end,
				},
			})
			check:defer(function()
				bridge.close()
			end)
			local data: DataModel = engine.new("DataModel")
			local player: PlayerGui = engine.new("PlayerGui")
			local input: UserInputService = engine.new("UserInputService")
			local gui: GuiService = engine.new("GuiService")
			player.Parent, input.Parent, gui.Parent = data, data, data
			table.insert(roots, Roblox.assertInstance(player))
			local env, T = engine.environment, engine.types
			env.fakeOn(gui, "GetInsetArea", function()
				return T.Rect.new(0, 0, 800, 600)
			end)
			local runtime: Runtime = Facet.Roblox.createRuntime(engine)
			check:defer(function()
				runtime:dispose()
			end)
			local Host = Facet.host(runtime)
			local UI = Facet.controls(runtime, {
				types = T,
				motionLevel = "none",
				services = { UserInputService = input, GuiService = gui },
			})
			local activations = 0
			local button: Instance? = nil
			local stop = runtime.mount(function()
				button = UI.Button "Go" {
					label = "Go",
					onActivate = function()
						activations += 1
					end,
				}
				return Host.ScreenGui {
					ScreenInsets = T.Enum.ScreenInsets.None,
					assert(button),
				}
			end, player)
			check:defer(stop)
			local backend = Roblox.inputHost.simulated(bridge.environment, {
				playerGui = Roblox.assertInstance(player),
				inputService = Roblox.assertInstance(input),
				layout = assert(bridge.layout),
				inset = function()
					return { X = 0, Y = 0 }
				end,
				library = Roblox.reflectionSnapshot.library(Lute.fixture.load()),
				activationWindowSeconds = 0.5,
			})
			check:defer(backend.close)
			local function settle()
				for _ = 1, 30 do
					assert(bridge.layout).step()
					env.step(1 / 60)
				end
			end
			local function key(code: string, down: boolean)
				backend.key({ code = code, down = down })
				settle()
			end
			settle()
			local target = assert(button)
			assert(target:IsA("GuiObject"))
			gui.SelectedObject = target
			settle()
			key("Return", true)
			key("Return", false)
			check:expect(activations):toBe(1)
			key("LeftShift", true)
			key("Return", true)
			key("Return", false)
			key("LeftShift", false)
			check:expect(activations):toBe(2)
			check:expect(env.errors):toEqual({})
		end)
	end)
end
