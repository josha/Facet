--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(harness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Compose = Facet.Compose
	local expect = Verify.expect

	type Press = {
		KeyCode: Enum.KeyCode,
		UserInputType: Enum.UserInputType,
		UserInputState: Enum.UserInputState,
	}

	type World = {
		engine: engineLib.Engine,
		app: Facet.App,
		context: () -> InputContext,
		frame: () -> (),
		press: (key: string) -> Press,
		lift: (event: Press) -> (),
		dispose: () -> (),
	}

	local function world(t: Verify.Context, timed: boolean?): World
		local engine = engineLib.new()
		local gui = engine.new("GuiService")
		local input = engine.new("UserInputService")
		local beat, draw = engine.environment.newSignal(), engine.environment.newSignal()
		local parent = engine.new("Folder")
		local runtime = Facet.Roblox.createRuntime(engine)
		local app = Facet.app({
			runtime = runtime,
			types = engine.types,
			parent = parent,
			motionLevel = "none",
			services = {
				GuiService = gui,
				UserInputService = input,
				RunService = if timed then Nodes.service({ Heartbeat = beat, PreRender = draw }, "RunService") else nil,
			},
		})
		local disposed = false
		local function dispose()
			if not disposed then
				disposed = true
				app.dispose()
				runtime:dispose()
			end
		end
		t:defer(dispose)
		local E = engine.types.Enum
		return {
			engine = engine,
			app = app,
			context = function(): InputContext
				return engine.new("InputContext")
			end,
			frame = function()
				draw:Fire(1 / 60)
				engine.heartbeat:Fire(1 / 60)
				beat:Fire(1 / 60)
			end,
			press = function(key: string): Press
				local event: Press = {
					KeyCode = assert(E.KeyCode:FromName(key)),
					UserInputType = E.UserInputType.Keyboard,
					UserInputState = E.UserInputState.Begin,
				}
				Nodes.fire(input.InputBegan, event, false)
				return event
			end,
			lift = function(event: Press)
				event.UserInputState = E.UserInputState.End
				Nodes.fire(input.InputEnded, event, false)
			end,
			dispose = dispose,
		}
	end

	local function dialog(UI: FacetControls, open: BooleanCell): Instance
		return UI.Dialog "Confirm" {
			isPresented = open,
			title = "Confirm",
			content = function(): Instance
				return UI.Text "Line" { text = "Line" }
			end,
		}
	end

	harness:suite("UI.gameplayInput", function()
		harness:case("turns an InputContext off while UI owns input and gives back the value it had", {
			id = "gameplay_input::context",
			run = function(t: Verify.Context)
				for _, wanted in { true, false } do
					local w = world(t)
					local open: BooleanCell = Compose.cell(false)
					local gameplay = w.context()
					gameplay.Enabled = wanted
					local binding: Facet.GameplayInput
					w.app.mount(function(): Instance
						local UI = w.app.UI
						binding = UI.gameplayInput(gameplay)
						return UI.Screen "Hud" { dialog(UI, open) }
					end)
					expect(gameplay.Enabled):toBe(wanted)
					expect(binding.enabled:peek()):toBe(true)
					open:set(true)
					expect(gameplay.Enabled):toBe(false)
					expect(binding.enabled:peek()):toBe(false)
					open:set(false)
					expect(gameplay.Enabled):toBe(wanted)
					gameplay.Enabled = not wanted
					open:set(true)
					expect(gameplay.Enabled):toBe(false)
					open:set(false)
					expect(gameplay.Enabled):toBe(not wanted)
				end
			end,
		})

		harness:case("restores the input when its owner ends while a surface is still open", {
			id = "gameplay_input::owner ends while owned",
			run = function(t: Verify.Context)
				for _, ending in { "surface closes", "app is disposed" } do
					local w = world(t)
					local open: BooleanCell = Compose.cell(false)
					local hud: BooleanCell = Compose.cell(true)
					local gameplay = w.context()
					local calls: { boolean } = {}
					w.app.mount(function(): Instance
						local UI = w.app.UI
						return UI.Screen "Root" {
							Compose.show(hud, function(): Instance
								UI.gameplayInput(gameplay)
								UI.gameplayInput(function(enabled: boolean)
									table.insert(calls, enabled)
								end)
								return UI.Text "Hud" { text = "Hud" }
							end),
							dialog(UI, open),
						}
					end)
					open:set(true)
					expect(gameplay.Enabled):toBe(false)
					hud:set(false)
					expect(not gameplay.Enabled):toBeTrueWith(ending .. ": input came back under an open surface")
					expect(#calls):toBe(1)
					if ending == "surface closes" then
						open:set(false)
					else
						w.dispose()
					end
					expect(gameplay.Enabled):toBeTrueWith(ending .. ": input stayed off for good")
					expect(#calls):toBe(2)
					expect(calls[2]):toBe(true)
				end
			end,
		})

		harness:case("leaves the input alone when its owner ends while nothing owns input", {
			id = "gameplay_input::owner ends idle",
			run = function(t: Verify.Context)
				local w = world(t)
				local hud: BooleanCell = Compose.cell(true)
				local gameplay = w.context()
				local calls: { boolean } = {}
				w.app.mount(function(): Instance
					local UI = w.app.UI
					return UI.Screen "Root" {
						Compose.show(hud, function(): Instance
							UI.gameplayInput(gameplay)
							UI.gameplayInput(function(enabled: boolean)
								table.insert(calls, enabled)
							end)
							return UI.Text "Hud" { text = "Hud" }
						end),
					}
				end)
				gameplay.Enabled = false
				hud:set(false)
				expect(gameplay.Enabled):toBe(false)
				expect(#calls):toBe(0)
			end,
		})

		harness:case("combines the game's own condition with ownership through the enabled option", {
			id = "gameplay_input::enabled option",
			run = function(t: Verify.Context)
				local w = world(t)
				local open: BooleanCell = Compose.cell(false)
				local driving: BooleanCell = Compose.cell(false)
				local first, second = w.context(), w.context()
				local calls: { boolean } = {}
				local binding: Facet.GameplayInput
				local hud: BooleanCell = Compose.cell(true)
				w.app.mount(function(): Instance
					local UI = w.app.UI
					return UI.Screen "Root" {
						Compose.show(hud, function(): Instance
							binding = UI.gameplayInput({ first, second }, { enabled = driving })
							UI.gameplayInput(function(enabled: boolean)
								table.insert(calls, enabled)
							end, {
								enabled = function(use: Facet.Use): boolean
									return use(driving)
								end,
							})
							return UI.Text "Hud" { text = "Hud" }
						end),
						dialog(UI, open),
					}
				end)
				expect(first.Enabled):toBe(false)
				expect(calls[#calls]):toBe(false)
				driving:set(true)
				expect(first.Enabled):toBe(true)
				expect(second.Enabled):toBe(true)
				expect(binding.enabled:peek()):toBe(true)
				expect(calls[#calls]):toBe(true)
				open:set(true)
				expect(first.Enabled):toBe(false)
				expect(second.Enabled):toBe(false)
				expect(calls[#calls]):toBe(false)
				driving:set(false)
				open:set(false)
				expect(first.Enabled):toBe(false)
				driving:set(true)
				open:set(true)
				hud:set(false)
				expect(second.Enabled):toBe(false)
				open:set(false)
				expect(first.Enabled):toBe(true)
				expect(second.Enabled):toBe(true)
				expect(calls[#calls]):toBe(true)
			end,
		})

		harness:case("keeps the input off until the closing press ends", {
			id = "gameplay_input::closing press",
			run = function(t: Verify.Context)
				local w = world(t, true)
				local open: BooleanCell = Compose.cell(false)
				local gameplay = w.context()
				w.app.mount(function(): Instance
					local UI = w.app.UI
					UI.gameplayInput(gameplay)
					return UI.Screen "Hud" { dialog(UI, open) }
				end)
				open:set(true)
				w.frame()
				local event = w.press("Escape")
				open:set(false)
				expect(gameplay.Enabled):toBe(false)
				w.frame()
				expect(gameplay.Enabled):toBe(false)
				w.lift(event)
				expect(gameplay.Enabled):toBe(false)
				w.frame()
				expect(gameplay.Enabled):toBe(true)
			end,
		})

		harness:case("dispose releases once and a destroyed context does not stop the other restores", {
			id = "gameplay_input::dispose",
			run = function(t: Verify.Context)
				local w = world(t)
				local open: BooleanCell = Compose.cell(false)
				local gone, kept = w.context(), w.context()
				local first: Facet.GameplayInput, second: Facet.GameplayInput
				w.app.mount(function(): Instance
					local UI = w.app.UI
					first = UI.gameplayInput(gone)
					second = UI.gameplayInput(kept)
					return UI.Screen "Hud" { dialog(UI, open) }
				end)
				open:set(true)
				first.dispose()
				first.dispose()
				second.dispose()
				expect(kept.Enabled):toBe(false)
				gone:Destroy()
				open:set(false)
				expect(kept.Enabled):toBe(true)
				open:set(true)
				expect(kept.Enabled):toBe(true)
			end,
		})

		harness:case("refuses a wrong target, an unknown option and a call with no owner", {
			id = "gameplay_input::refusals",
			run = function(t: Verify.Context)
				local w = world(t)
				local UI = w.app.UI
				local gameplay = w.context()
				local function refusal(call: () -> ()): string
					local ok, failure = pcall(call)
					expect(ok):toBe(false)
					return tostring(failure)
				end
				local function has(text: string, part: string)
					expect(string.find(text, part, 1, true) ~= nil):toBeTrueWith(text)
				end
				has(
					refusal(function()
						UI.gameplayInput(gameplay)
					end),
					"call it in a component or a Compose owner"
				)
				w.app.mount(function(): Instance
					has(
						refusal(function()
							UI.gameplayInput((w.engine.new("Folder") :: unknown) :: InputContext)
						end),
						"must be an InputContext"
					)
					has(
						refusal(function()
							UI.gameplayInput({})
						end),
						"give at least one InputContext"
					)
					has(
						refusal(function()
							UI.gameplayInput((5 :: unknown) :: InputContext)
						end),
						"give an InputContext, a list of them or a function"
					)
					has(
						refusal(function()
							UI.gameplayInput(gameplay, ({ enable = true } :: unknown) :: Facet.GameplayInputOptions)
						end),
						"unknown option 'enable'"
					)
					return UI.Screen "Hud" {}
				end)
				expect(gameplay.Enabled):toBe(true)
			end,
		})
	end)
end
