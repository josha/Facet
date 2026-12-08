--!strict
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

	local VerifyRoblox = require("@verify/src/roblox")
	local Facet = require("../src")
	local Shared = require("../src/ui/types")
	local context = require("../src/ui/context")
	local selectionKeys = require("../src/ui/selection_keys")
	local engineLib = require("./lib/native_engine")
	local Compose = Facet.Compose

	type World = {
		engine: engineLib.Engine,
		runtime: ComposeRuntime,
		ctx: Shared.Context,
		model: Instance,
		player: Player,
		storage: ReplicatedStorage,
		input: UserInputService,
		E: typeof(Enum),
		dispose: () -> (),
	}
	type ClientOptions = { players: boolean?, input: boolean? }

	local function client(options: ClientOptions?): World
		local o: ClientOptions = options or {}
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local model: Instance = engine.new("DataModel")
		local players = engine.new("Players")
		players.Parent = model
		local player: Player = engine.new("Player")
		player.Parent = players
		engine.environment.poke(players, "LocalPlayer", player)
		local storage: ReplicatedStorage = engine.new("ReplicatedStorage")
		storage.Parent = model
		local input: UserInputService = engine.new("UserInputService")
		local services: Shared.Services = {
			UserInputService = if o.input == false then nil else input,
			Players = if o.players == false then nil else players,
			ReplicatedStorage = if o.players == false then nil else storage,
		}
		engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
			return nil
		end)
		local ctx = context(Compose, runtime, { types = engine.types, services = services })
		return {
			engine = engine,
			runtime = runtime,
			ctx = ctx,
			model = model,
			player = player,
			storage = storage,
			input = input,
			E = engine.types.Enum,
			dispose = function()
				runtime:dispose()
			end,
		}
	end

	local function key(w: World, code: Enum.KeyCode, pad: Enum.UserInputType?, position: Vector3?): InputObject
		local event: InputObject = w.engine.new("InputObject")
		event.KeyCode = code
		event.UserInputType = pad or w.E.UserInputType.Keyboard
		if position then
			event.Position = position
		end
		return event
	end

	local function modified(w: World, code: Enum.KeyCode, held: string?): InputObject
		local event = key(w, code)
		w.engine.environment.fakeOn(
			VerifyRoblox.assertInstance(event),
			"IsModifierKeyDown",
			function(_: unknown, modifier: Enum.ModifierKey): boolean
				return modifier.Name == held
			end
		)
		return event
	end

	local function signal(w: World, name: string, event: InputObject): ()
		w.engine.environment.fire(VerifyRoblox.assertInstance(w.input), name, event, false)
	end
	local function began(w: World, event: InputObject): ()
		signal(w, "InputBegan", event)
	end
	local function ended(w: World, event: InputObject): ()
		signal(w, "InputEnded", event)
	end
	local function changed(w: World, event: InputObject): ()
		signal(w, "InputChanged", event)
	end

	local function failedOnce(body: () -> ()): string
		local ok, problem = pcall(body)
		local text = if ok then "" else tostring(problem)
		local _, count = string.gsub(text, "listener%-boom", "")
		return `{ok} {count}`
	end

	describe("ctx.modifiers", function()
		it("makes no input context of its own", {
			id = "input_foundation_keys::ctx.modifiers::makes no input context of its own",
			run = function()
				local w = client()
				local observers = 0
				for _, node in w.model:GetDescendants() do
					if node:IsA("InputContext") and node.Name == "FacetModifiers" then
						observers += 1
					end
				end
				expect(observers):toBe(0)
				w.dispose()
			end,
		})

		it("of reads the InputObject when there is one", {
			id = "input_foundation_keys::ctx.modifiers::of reads the InputObject when there is one",
			run = function()
				local w = client()
				local modifiers = w.ctx.modifiers
				w.engine.environment.fakeOn(w.input, "IsKeyDown", function(): boolean
					return true
				end)
				local cases: { { key: string, modifier: Shared.Modifier } } = {
					{ key = "Shift", modifier = "Shift" },
					{ key = "Ctrl", modifier = "Control" },
					{ key = "Alt", modifier = "Alt" },
					{ key = "Meta", modifier = "Meta" },
				}
				for _, pair in cases do
					local event = modified(w, w.E.KeyCode.Return, pair.key)
					for _, other in cases do
						expect(`{pair.key} {other.modifier} {modifiers.of(event, other.modifier)}`):toBe(
							`{pair.key} {other.modifier} {other == pair}`
						)
					end
				end
				w.dispose()
			end,
		})

		it("of reads the keyboard live, left or right, when there is no InputObject", {
			id = "input_foundation_keys::ctx.modifiers::of reads the keyboard live, left or right, when there is no InputObject",
			run = function()
				local w = client()
				local modifiers = w.ctx.modifiers
				local down: string? = nil
				w.engine.environment.fakeOn(w.input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
					return code.Name == down
				end)
				local all: { Shared.Modifier } = { "Shift", "Control", "Meta", "Alt" }
				for _, modifier in all do
					for _, side in { "Left", "Right" } do
						down = side .. modifier
						for _, other in all do
							expect(`{down} {other} {modifiers.of(nil, other)}`):toBe(
								`{down} {other} {other == modifier}`
							)
						end
					end
				end
				down = nil
				expect(modifiers.of(nil, "Shift")):toBe(false)
				local none = client({ input = false })
				expect(none.ctx.modifiers.of(nil, "Shift")):toBe(false)
				expect(none.ctx.modifiers.of(modified(w, w.E.KeyCode.Return, "Shift"), "Shift")):toBe(true)
				none.dispose()
				w.dispose()
			end,
		})
	end)

	describe("selection keys", function()
		it("reads held keys live from UserInputService, the keyboard and the navigation pads", {
			id = "input_foundation_keys::selection keys::reads held keys live from UserInputService, the keyboard and the navigation pads",
			run = function()
				local w = client()
				local E = w.E
				local keys: { [string]: boolean } = {}
				local pads: { [string]: { [string]: boolean } } = { Gamepad1 = {}, Gamepad2 = {} }
				w.engine.environment.fakeOn(w.input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
					return keys[code.Name] == true
				end)
				w.engine.environment.fakeOn(
					w.input,
					"IsGamepadButtonDown",
					function(_: unknown, pad: Enum.UserInputType, code: Enum.KeyCode): boolean
						local buttons = pads[pad.Name]
						return buttons ~= nil and buttons[code.Name] == true
					end
				)
				w.engine.environment.fakeOn(w.input, "GetNavigationGamepads", function(): { Enum.UserInputType }
					return { E.UserInputType.Gamepad1 }
				end)
				expect(selectionKeys.held(w.ctx, E.KeyCode.W)):toBe(false)
				keys.W = true
				expect(selectionKeys.held(w.ctx, E.KeyCode.W)):toBe(true)
				expect(selectionKeys.held(w.ctx, E.KeyCode.W, E.UserInputType.Gamepad1)):toBe(false)
				pads.Gamepad2.DPadUp = true
				expect(selectionKeys.held(w.ctx, E.KeyCode.DPadUp)):toBe(false)
				expect(selectionKeys.held(w.ctx, E.KeyCode.DPadUp, E.UserInputType.Gamepad2)):toBe(true)
				expect(selectionKeys.anyHeld(w.ctx, { E.KeyCode.Up, E.KeyCode.DPadUp })):toBe(false)
				pads.Gamepad1.DPadUp = true
				expect(selectionKeys.held(w.ctx, E.KeyCode.DPadUp)):toBe(true)
				expect(selectionKeys.anyHeld(w.ctx, { E.KeyCode.Up, E.KeyCode.DPadUp })):toBe(true)
				expect(selectionKeys.anyHeld(w.ctx, { E.KeyCode.Up, E.KeyCode.Down })):toBe(false)
				keys.W, pads.Gamepad1.DPadUp = false, false
				expect(selectionKeys.held(w.ctx, E.KeyCode.W)):toBe(false)
				expect(selectionKeys.anyHeld(w.ctx, { E.KeyCode.Up, E.KeyCode.DPadUp })):toBe(false)
				w.dispose()
			end,
		})

		it("reads Thumbstick1 live from GetGamepadState per pad", {
			id = "input_foundation_keys::selection keys::reads Thumbstick1 live from GetGamepadState per pad",
			run = function()
				local w = client()
				local E, V2, V3 = w.E, w.engine.types.Vector2, w.engine.types.Vector3
				local states: { [string]: { { KeyCode: Enum.KeyCode, Position: Vector3 } } } = {}
				w.engine.environment.fakeOn(
					w.input,
					"GetGamepadState",
					function(_: unknown, pad: Enum.UserInputType): { { KeyCode: Enum.KeyCode, Position: Vector3 } }
						return states[pad.Name] or {}
					end
				)
				local function at(pad: Enum.UserInputType, x: number, y: number): boolean
					return selectionKeys.stick(w.ctx, pad) == V2.new(x, y)
				end
				expect(at(E.UserInputType.Gamepad1, 0, 0)):toBe(true)
				states.Gamepad1 = {
					{ KeyCode = E.KeyCode.Thumbstick2, Position = V3.new(1, 1, 0) },
					{ KeyCode = E.KeyCode.Thumbstick1, Position = V3.new(0.5, -0.25, 0) },
				}
				expect(at(E.UserInputType.Gamepad1, 0.5, -0.25)):toBe(true)
				expect(at(E.UserInputType.Gamepad2, 0, 0)):toBe(true)
				states.Gamepad1 = {}
				expect(at(E.UserInputType.Gamepad1, 0, 0)):toBe(true)
				w.dispose()
			end,
		})

		it("delivers to subscribers in subscription order", {
			id = "input_foundation_keys::selection keys::delivers to subscribers in subscription order",
			run = function()
				local w = client()
				local E = w.E
				local log: { string } = {}
				local owner = Compose.createOwner(w.runtime.reactor)
				local stopSecond: () -> () = function() end
				Compose.withOwner(owner, function()
					Compose.cleanup(selectionKeys.subscribe(w.ctx, {
						codes = { W = true, Thumbstick1 = true },
						began = function(code: Enum.KeyCode)
							table.insert(log, `first began {code.Name}`)
						end,
						ended = function(code: Enum.KeyCode)
							table.insert(log, `first ended {code.Name}`)
							stopSecond()
						end,
						changed = function(code: Enum.KeyCode, event: InputObject)
							table.insert(log, `first changed {code.Name} {event.Position.X}`)
						end,
					}))
				end)
				stopSecond = selectionKeys.subscribe(w.ctx, {
					codes = { W = true, S = true },
					began = function(code: Enum.KeyCode)
						table.insert(log, `second began {code.Name}`)
					end,
					ended = function(code: Enum.KeyCode)
						table.insert(log, `second ended {code.Name}`)
					end,
				})
				began(w, key(w, E.KeyCode.W))
				began(w, key(w, E.KeyCode.S))
				began(w, key(w, E.KeyCode.Up))
				changed(
					w,
					key(w, E.KeyCode.Thumbstick1, E.UserInputType.Gamepad1, w.engine.types.Vector3.new(0.75, 0, 0))
				)
				ended(w, key(w, E.KeyCode.W))
				ended(w, key(w, E.KeyCode.S))
				expect(table.concat(log, "; ")):toBe(
					"first began W; second began W; second began S; first changed Thumbstick1 0.75; first ended W"
				)
				table.clear(log)
				Compose.owner.dispose(owner)
				began(w, key(w, E.KeyCode.W))
				expect(#log):toBe(0)
				w.dispose()
			end,
		})

		it("skips events for codes nobody subscribed and does not call a subscriber added during the dispatch", {
			id = "input_foundation_keys::selection keys::skips events for codes nobody subscribed and does not call a subscriber added during the dispatch",
			run = function()
				local w = client()
				local E = w.E
				local log: { string } = {}
				local stops: { () -> () } = {}
				local added = false
				table.insert(
					stops,
					selectionKeys.subscribe(w.ctx, {
						codes = { W = true },
						began = function(code: Enum.KeyCode)
							table.insert(log, `first {code.Name}`)
							if not added then
								added = true
								table.insert(
									stops,
									selectionKeys.subscribe(w.ctx, {
										codes = { W = true, Up = true },
										began = function(late: Enum.KeyCode)
											table.insert(log, `late {late.Name}`)
										end,
									})
								)
							end
						end,
						changed = function(code: Enum.KeyCode)
							table.insert(log, `first changed {code.Name}`)
						end,
					})
				)
				began(w, key(w, E.KeyCode.S))
				changed(w, key(w, E.KeyCode.Thumbstick2, E.UserInputType.Gamepad1))
				began(w, key(w, E.KeyCode.Up))
				expect(table.concat(log, "; ")):toBe("")
				began(w, key(w, E.KeyCode.W))
				expect(table.concat(log, "; ")):toBe("first W")
				began(w, key(w, E.KeyCode.W))
				began(w, key(w, E.KeyCode.Up))
				expect(table.concat(log, "; ")):toBe("first W; first W; late W; late Up")
				assert(table.remove(stops, 2))()
				table.clear(log)
				began(w, key(w, E.KeyCode.Up))
				began(w, key(w, E.KeyCode.W))
				expect(table.concat(log, "; ")):toBe("first W")
				stops[1]()
				began(w, key(w, E.KeyCode.W))
				expect(table.concat(log, "; ")):toBe("first W")
				w.dispose()
			end,
		})

		it(
			"keeps one InputBegan, InputEnded and InputChanged connection per UserInputService while anyone subscribes",
			{
				id = "input_foundation_keys::selection keys::keeps one InputBegan, InputEnded and InputChanged connection per UserInputService while anyone subscribes",
				run = function()
					local first = client()
					local signals = { first.input.InputBegan, first.input.InputEnded, first.input.InputChanged }
					local function counts(): { number }
						local out = {}
						for _, signal in signals do
							table.insert(out, engineLib.connections(signal))
						end
						return out
					end
					local function above(base: { number }): string
						local out = {}
						for index, count in counts() do
							table.insert(out, tostring(count - base[index]))
						end
						return table.concat(out, ",")
					end
					local base = counts()
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(first.engine)
					local second = context(Compose, runtime, {
						types = first.engine.types,
						services = { UserInputService = first.input },
					})
					expect(above(base)):toBe("0,0,0")
					local stopFirst =
						selectionKeys.subscribe(first.ctx, { codes = { A = true }, began = function() end })
					expect(above(base)):toBe("1,1,1")
					local stopSecond = selectionKeys.subscribe(second, { codes = { A = true }, began = function() end })
					expect(above(base)):toBe("1,1,1")
					stopFirst()
					expect(above(base)):toBe("1,1,1")
					stopSecond()
					expect(above(base)):toBe("0,0,0")
					runtime:dispose()
					first.dispose()
				end,
			}
		)

		it("a subscriber that fails does not stop the next one, and the failure is reported once", {
			id = "input_foundation_keys::selection keys::a subscriber that fails does not stop the next one, and the failure is reported once",
			run = function()
				local w = client()
				local E = w.E
				local log: { string } = {}
				local stopFirst = selectionKeys.subscribe(w.ctx, {
					codes = { W = true },
					began = function()
						error("listener-boom")
					end,
				})
				local stopSecond = selectionKeys.subscribe(w.ctx, {
					codes = { W = true },
					began = function(code: Enum.KeyCode)
						table.insert(log, `second {code.Name}`)
					end,
				})
				expect(failedOnce(function()
					began(w, key(w, E.KeyCode.W))
				end)):toBe("false 1")
				expect(table.concat(log, "; ")):toBe("second W")
				stopFirst()
				stopSecond()
				w.dispose()
			end,
		})

		it("answers false and subscribes to nothing without a UserInputService", {
			id = "input_foundation_keys::selection keys::answers false and subscribes to nothing without a UserInputService",
			run = function()
				local w = client()
				local ctx = client({ input = false }).ctx
				expect(ctx.config.userInputService):toBe(nil)
				local stop = selectionKeys.subscribe(ctx, { codes = { W = true }, began = function() end })
				began(w, key(w, w.E.KeyCode.W))
				expect(selectionKeys.held(ctx, w.E.KeyCode.W)):toBe(false)
				expect(selectionKeys.stick(ctx, w.E.UserInputType.Gamepad1) == w.engine.types.Vector2.zero):toBe(true)
				stop()
				w.dispose()
			end,
		})
	end)

	describe("reserved keys", function()
		local function reserve(w: World, log: { string }): () -> ()
			local owner = Compose.createOwner(w.runtime.reactor)
			Compose.withOwner(owner, function()
				w.ctx.reserveKeys({
					keys = { Tab = true, Escape = true },
					priority = 2000,
					sink = true,
					enabled = function(): boolean
						return true
					end,
					press = function(event: InputObject?)
						local found = assert(event)
						table.insert(log, `press {found.KeyCode.Name}`)
					end,
					release = function()
						table.insert(log, "release")
					end,
				})
			end)
			return function()
				Compose.owner.dispose(owner)
			end
		end

		it("hands the press its InputObject", {
			id = "input_foundation_keys::reserved keys::hands the press its InputObject",
			run = function()
				local w = client()
				local seen: InputObject? = nil
				local owner = Compose.createOwner(w.runtime.reactor)
				Compose.withOwner(owner, function()
					w.ctx.reserveKeys({
						keys = { Tab = true },
						priority = 2000,
						sink = true,
						enabled = function(): boolean
							return true
						end,
						press = function(event: InputObject?)
							seen = event
						end,
						release = function() end,
					})
				end)
				local event = modified(w, w.E.KeyCode.Tab, "Shift")
				began(w, event)
				expect(seen == event):toBe(true)
				ended(w, event)
				Compose.owner.dispose(owner)
				w.dispose()
			end,
		})

		it("a handler that fails does not stop the next press or release, and the failure is reported once", {
			id = "input_foundation_keys::reserved keys::a handler that fails does not stop the next press or release, and the failure is reported once",
			run = function()
				local w = client()
				local log: { string } = {}
				local owner = Compose.createOwner(w.runtime.reactor)
				Compose.withOwner(owner, function()
					for index = 1, 2 do
						w.ctx.reserveKeys({
							keys = { Tab = true },
							priority = 2000,
							sink = false,
							enabled = function(): boolean
								return true
							end,
							press = function()
								if index == 2 then
									error("listener-boom")
								end
								table.insert(log, `press {index}`)
							end,
							release = function()
								if index == 1 then
									error("listener-boom")
								end
								table.insert(log, `release {index}`)
							end,
						})
					end
				end)
				local event = key(w, w.E.KeyCode.Tab)
				expect(failedOnce(function()
					began(w, event)
				end)):toBe("false 1")
				expect(failedOnce(function()
					ended(w, event)
				end)):toBe("false 1")
				expect(table.concat(log, "; ")):toBe("press 1; release 2")
				Compose.owner.dispose(owner)
				w.dispose()
			end,
		})

		it("ignores Tab and Escape with Ctrl, Alt or Meta down on the event, and not with Shift", {
			id = "input_foundation_keys::reserved keys::ignores Tab and Escape with Ctrl, Alt or Meta down on the event, and not with Shift",
			run = function()
				local w = client()
				local log: { string } = {}
				local stop = reserve(w, log)
				for _, name in { "Tab", "Escape" } do
					local code = assert(w.E.KeyCode:FromName(name))
					for _, modifier in { "Ctrl", "Alt", "Meta" } do
						local event = modified(w, code, modifier)
						began(w, event)
						ended(w, event)
					end
					local event = modified(w, code, "Shift")
					began(w, event)
					ended(w, event)
					local plain = modified(w, code, nil)
					began(w, plain)
					ended(w, plain)
				end
				expect(table.concat(log, ",")):toBe(
					"release,release,release,press Tab,release,press Tab,release,"
						.. "release,release,release,press Escape,release,press Escape,release"
				)
				stop()
				w.dispose()
			end,
		})
	end)
end
