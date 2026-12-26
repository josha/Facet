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
	local engineLib = require("./lib/native_engine")
	local Compose = Facet.Compose
	local ComposeTypes = require("../src/vendor/compose/src/core")

	type Settings = {
		capture: boolean?,
		group: string?,
		priority: number?,
		escapeNavigation: boolean?,
		keepEscape: boolean?,
	}
	type World = {
		engine: engineLib.Engine,
		ctx: Shared.Context,
		input: UserInputService,
		gui: GuiService,
		E: typeof(Enum),
		target: Frame,
		action: InputAction,
		context: InputContext,
		enabled: ComposeTypes.Value<boolean>,
		log: { presses: number, releases: number },
		shifted: (InputObject) -> boolean,
		dispose: () -> (),
	}

	local keys: { [string]: boolean } = {}

	local function world(bindings: { string }, settings: Settings?): World
		table.clear(keys)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local model: Instance = engine.new("DataModel")
		local input: UserInputService = engine.new("UserInputService")
		local gui: GuiService = engine.new("GuiService")
		engine.environment.fakeOn(input, "GetFocusedTextBox", function(): TextBox?
			return nil
		end)
		engine.environment.fakeOn(input, "IsKeyDown", function(_: unknown, code: Enum.KeyCode): boolean
			return keys[code.Name] == true
		end)
		engine.environment.fakeOn(
			input,
			"IsGamepadButtonDown",
			function(_: unknown, _pad: Enum.UserInputType, code: Enum.KeyCode): boolean
				return keys[code.Name] == true
			end
		)
		local ctx = context(Compose, runtime, {
			types = engine.types,
			guiService = gui,
			escapeNavigation = if settings then settings.escapeNavigation else nil,
			services = { UserInputService = input, GuiService = gui },
		})
		local screen: ScreenGui = engine.new("ScreenGui")
		screen.Parent = model
		local log = { presses = 0, releases = 0 }
		local enabled = Compose.cell(true)
		local made: { target: Frame?, action: InputAction?, context: InputContext? } = {}
		local stop = runtime.mount(function()
			local frame: Frame = ctx.Host.Frame { Name = "Target", Selectable = true }
			local action, inputContext = ctx.action(frame, "Probe", bindings, enabled, function()
				log.presses += 1
			end, {
				capture = if settings then settings.capture else nil,
				group = if settings then settings.group else nil,
				keepEscape = if settings then settings.keepEscape else nil,
				onReleased = function()
					log.releases += 1
				end,
			})
			ctx.shiftRoute(frame, function() end)
			made.target, made.action, made.context = frame, action, inputContext
			return frame
		end, screen)
		local target = assert(made.target)
		return {
			engine = engine,
			ctx = ctx,
			input = input,
			gui = gui,
			E = engine.types.Enum,
			target = target,
			action = assert(made.action),
			context = assert(made.context),
			enabled = enabled,
			log = log,
			shifted = function(event: InputObject): boolean
				return ctx.shiftActivation(target, event) ~= nil
			end,
			dispose = function()
				stop()
				runtime:dispose()
			end,
		}
	end

	local function key(w: World, name: string, modifier: string?): InputObject
		local event: InputObject = w.engine.new("InputObject")
		event.KeyCode = assert(w.E.KeyCode:FromName(name))
		event.UserInputType = if string.find(name, "^Button") or string.find(name, "^DPad")
			then w.E.UserInputType.Gamepad1
			else w.E.UserInputType.Keyboard
		w.engine.environment.fakeOn(
			VerifyRoblox.assertInstance(event),
			"IsModifierKeyDown",
			function(_: unknown, held: Enum.ModifierKey): boolean
				return held.Name == modifier
			end
		)
		return event
	end

	local function signal(w: World, name: string, event: InputObject): ()
		if name == "InputBegan" then
			keys[event.KeyCode.Name] = true
		elseif name == "InputEnded" then
			keys[event.KeyCode.Name] = nil
		end
		w.engine.environment.fire(VerifyRoblox.assertInstance(w.input), name, event, false)
	end

	local function bound(action: Instance): string
		local names = {}
		for _, child in action:GetChildren() do
			if child:IsA("InputBinding") then
				table.insert(names, child.KeyCode.Name)
			end
		end
		table.sort(names)
		return table.concat(names, " ")
	end

	describe("ctx.action without stale or route reconciliation", function()
		it("a key held when the action becomes enabled presses nothing, and the next press does", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::a key held when the action becomes enabled presses nothing, and the next press does",
			run = function()
				local w = world({ "K" })
				w.enabled:set(false)
				expect(w.context.Enabled):toBe(false)
				w.action:Fire(true)
				w.enabled:set(true)
				expect(w.context.Enabled):toBe(true)
				expect((w.action:GetState())):toBe(false)
				expect(w.log.presses):toBe(0)
				w.action:Fire(false)
				expect(w.log.releases):toBe(0)
				w.action:Fire(true)
				expect(w.log.presses):toBe(1)
				w.enabled:set(false)
				expect(w.log.releases):toBe(1)
				expect((w.action:GetState())):toBe(false)
				w.dispose()
			end,
		})

		it("an Escape binding stays on the action and presses once through the reserved dispatcher", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::an Escape binding stays on the action and presses once through the reserved dispatcher",
			run = function()
				local w = world({ "Escape", "ButtonB" })
				expect(bound(w.action)):toBe("ButtonB Escape")
				expect(#w.context:GetChildren()):toBe(1)
				local preferred = w.action.PreferredBinding
				expect(preferred and preferred.KeyCode.Name):toBe("Escape")
				expect(w.context.Sink):toBe(true)
				local escape = key(w, "Escape")
				signal(w, "InputBegan", escape)
				expect(w.log.presses):toBe(1)
				signal(w, "InputEnded", escape)
				expect(w.log.releases):toBe(1)
				w.action:Fire(true)
				expect(w.log.presses):toBe(2)
				w.action:Fire(false)
				expect(w.log.releases):toBe(2)
				w.enabled:set(false)
				signal(w, "InputBegan", escape)
				signal(w, "InputEnded", escape)
				expect(w.log.presses):toBe(2)
				expect(w.log.releases):toBe(2)
				w.dispose()
			end,
		})

		it("a Tab that reaches both the action and the dispatcher steps once, in either order", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::a Tab that reaches both the action and the dispatcher steps once, in either order",
			run = function()
				local w = world({ "Tab" })
				expect(bound(w.action)):toBe("Tab")
				local tab = key(w, "Tab")
				w.action:Fire(true)
				signal(w, "InputBegan", tab)
				expect(w.log.presses):toBe(1)
				w.action:Fire(false)
				signal(w, "InputEnded", tab)
				signal(w, "InputBegan", tab)
				w.action:Fire(true)
				expect(w.log.presses):toBe(2)
				signal(w, "InputEnded", tab)
				w.action:Fire(false)
				signal(w, "InputBegan", key(w, "Tab", "Ctrl"))
				expect(w.log.presses):toBe(2)
				w.dispose()
			end,
		})

		it("Escape pressed while ButtonB holds the same action presses once", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::Escape pressed while ButtonB holds the same action presses once",
			run = function()
				local w = world({ "Escape", "ButtonB" })
				keys.ButtonB = true
				w.action:Fire(true)
				expect(w.log.presses):toBe(1)
				local escape = key(w, "Escape")
				signal(w, "InputBegan", escape)
				expect(w.log.presses):toBe(1)
				signal(w, "InputEnded", escape)
				keys.ButtonB = nil
				w.action:Fire(false)
				signal(w, "InputBegan", escape)
				expect(w.log.presses):toBe(2)
				signal(w, "InputEnded", escape)
				w.dispose()
			end,
		})

		it(
			"a reserved press whose release the Roblox menu swallowed does not block the next press of another binding",
			{
				id = "input_routes_keys::ctx.action without stale or route reconciliation::a reserved press whose release the Roblox menu swallowed does not block the next press of another binding",
				run = function()
					local w = world({ "Escape", "ButtonB" })
					signal(w, "InputBegan", key(w, "Escape"))
					expect(w.log.presses):toBe(1)
					keys.Escape = nil
					keys.ButtonB = true
					w.action:Fire(true)
					expect(w.log.presses):toBe(2)
					signal(w, "InputBegan", key(w, "Escape"))
					expect(w.log.presses):toBe(2)
					keys.ButtonB = nil
					w.action:Fire(false)
					w.dispose()
				end,
			}
		)

		it("a grouped action keeps its Escape binding and the dispatcher follows the action's gate", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::a grouped action keeps its Escape binding and the dispatcher follows the action's gate",
			run = function()
				local w = world({ "Escape", "X" }, { group = "Probes" })
				expect(w.context.Name):toBe("FacetProbes")
				expect(bound(w.action)):toBe("Escape X")
				w.enabled:set(false)
				expect(w.action.Enabled):toBe(false)
				signal(w, "InputBegan", key(w, "Escape"))
				expect(w.log.presses):toBe(0)
				signal(w, "InputEnded", key(w, "Escape"))
				w.enabled:set(true)
				signal(w, "InputBegan", key(w, "Escape"))
				expect(w.log.presses):toBe(1)
				w.dispose()
			end,
		})

		it("a W press on a selected capture control presses once whichever route sees it first", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::a W press on a selected capture control presses once whichever route sees it first",
			run = function()
				local w = world({ "W", "Up" }, { capture = true })
				w.gui.SelectedObject = w.target
				local letter = key(w, "W")
				signal(w, "InputBegan", letter)
				expect(w.log.presses):toBe(1)
				w.action:Fire(true)
				expect(w.log.presses):toBe(1)
				signal(w, "InputEnded", letter)
				w.action:Fire(false)
				w.action:Fire(true)
				expect(w.log.presses):toBe(2)
				signal(w, "InputBegan", letter)
				expect(w.log.presses):toBe(2)
				w.action:Fire(false)
				signal(w, "InputEnded", letter)
				signal(w, "InputBegan", key(w, "Up"))
				expect(w.log.presses):toBe(3)
				expect(w.target.NextSelectionUp):toBe(w.target)
				signal(w, "InputEnded", key(w, "Up"))
				w.gui.SelectedObject = nil
				signal(w, "InputBegan", letter)
				expect(w.log.presses):toBe(3)
				w.dispose()
			end,
		})

		it("Shift+Return reroutes from the modifier on the activating InputObject", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::Shift+Return reroutes from the modifier on the activating InputObject",
			run = function()
				local w = world({ "K" })
				expect(w.shifted(key(w, "Return", "Shift"))):toBe(true)
				expect(w.shifted(key(w, "Return"))):toBe(false)
				expect(w.shifted(key(w, "K", "Shift"))):toBe(false)
				w.dispose()
			end,
		})

		it("escapeNavigation = false omits Escape from control actions unless keepEscape is set", {
			id = "input_routes_keys::ctx.action without stale or route reconciliation::escapeNavigation = false omits Escape from control actions unless keepEscape is set",
			run = function()
				local stripped = world({ "Escape", "ButtonB" }, { escapeNavigation = false })
				expect(bound(stripped.action)):toBe("ButtonB")
				local escape = key(stripped, "Escape")
				signal(stripped, "InputBegan", escape)
				signal(stripped, "InputEnded", escape)
				expect(stripped.log.presses):toBe(0)
				stripped.action:Fire(true)
				stripped.action:Fire(false)
				expect(stripped.log.presses):toBe(1)
				stripped.dispose()

				local kept = world({ "Escape", "ButtonB" }, { escapeNavigation = false, keepEscape = true })
				expect(bound(kept.action)):toBe("ButtonB Escape")
				local keptEscape = key(kept, "Escape")
				signal(kept, "InputBegan", keptEscape)
				signal(kept, "InputEnded", keptEscape)
				expect(kept.log.presses):toBe(1)
				kept.dispose()
			end,
		})
	end)
end
