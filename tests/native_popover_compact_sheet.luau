--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local OverlayProps = require("../src/ui/overlay_props")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	type Log = { changes: { boolean }, dismissed: { string } }
	local caller = require("./native_popover_fixtures").caller
	local content = require("./native_popover_fixtures").content
	type Builder = (FacetControls, RobloxHost) -> OverlayProps.PopoverSpec
	local mount = require("./native_popover_fixtures").mount
	local standard = require("./native_popover_fixtures").standard

	describe("native Popover: the compact sheet and the live route switch", function()
		local scenario = Cases.bdd(it, "native_popover::native Popover: the compact sheet and the live route switch::")
		local function compactWorld(extra: Nodes.Fields?): (overlay.World, Compose.Value<boolean>, Log)
			local open, log, change = caller()
			local w = mount(standard(open, log, change, extra))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			return w, open, log
		end

		scenario("a compact touch screen presents it as a sheet; compact = popover suppresses that", function()
			local w, open = compactWorld()
			open:set(true)
			expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
			expect((w.find("Popup"))):toBeNil()
			expect(Nodes.as(Nodes.find(w.get("SheetContent", "ScrollingFrame"), "Line"), "TextLabel").Text):toBe(
				"Popover body"
			)
			w.stop()
			local p, openP = compactWorld({ compact = "popover" })
			openP:set(true)
			expect((p.find("SheetPanel"))):toBeNil()
			expect(p.find("Popup") ~= nil):toBe(true)
			p.stop()
		end)

		scenario("the sheet's Close asks first: refused keeps it, accepted closes with cancel", function()
			local open, log, change = caller(false)
			local w = mount(standard(open, log, change))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			open:set(true)
			local panel = w.get("SheetPanel", "Frame")
			Nodes.fire(w.get("Grabber", "TextButton").Activated)
			expect((w.get("SheetPanel", "Frame"))):toBe(panel)
			expect(log.changes[#log.changes]):toBe(false)
			expect(#log.dismissed):toBe(0)
			w.stop()
			local w2, open2, log2 = compactWorld()
			open2:set(true)
			Nodes.fire(w2.get("Grabber", "TextButton").Activated)
			expect((w2.find("SheetPanel"))):toBeNil()
			expect((table.concat(log2.dismissed, ","))):toBe("cancel")
			w2.stop()
		end)

		scenario("keeps the first outside touch through the phone route change", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change))
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			open:set(true)
			local panel = w.get("Panel", "Frame")
			w.engine.environment.poke(FixtureRoblox.assertInstance(panel), "AbsolutePosition", Vector2.new(100, 100))
			w.engine.environment.poke(FixtureRoblox.assertInstance(panel), "AbsoluteSize", Vector2.new(200, 150))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
			local touch = {
				UserInputType = w.Enum.UserInputType.Touch,
				UserInputState = w.Enum.UserInputState.Begin,
				Position = Vector2.new(10, 10),
			}
			Nodes.fire(w.input.InputBegan, touch)
			touch.UserInputState = w.Enum.UserInputState.End
			Nodes.fire(w.input.InputEnded, touch)
			expect(open:peek()):toBe(false)
			expect(log.dismissed[1]):toBe("outside")
			w.stop()
		end)

		scenario("takes no outside mouse press through the touch route", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change))
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			open:set(true)
			local panel = w.get("Panel", "Frame")
			w.engine.environment.poke(FixtureRoblox.assertInstance(panel), "AbsolutePosition", Vector2.new(100, 100))
			w.engine.environment.poke(FixtureRoblox.assertInstance(panel), "AbsoluteSize", Vector2.new(200, 150))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			local click = {
				UserInputType = w.Enum.UserInputType.MouseButton1,
				UserInputState = w.Enum.UserInputState.Begin,
				Position = Vector2.new(10, 10),
			}
			Nodes.fire(w.input.InputBegan, click)
			click.UserInputState = w.Enum.UserInputState.End
			Nodes.fire(w.input.InputEnded, click)
			expect(open:peek()):toBe(true)
			expect(#log.dismissed):toBe(0)
			local touch = {
				UserInputType = w.Enum.UserInputType.Touch,
				UserInputState = w.Enum.UserInputState.Begin,
				Position = Vector2.new(10, 10),
			}
			Nodes.fire(w.input.InputBegan, touch)
			touch.UserInputState = w.Enum.UserInputState.End
			Nodes.fire(w.input.InputEnded, touch)
			expect(open:peek()):toBe(false)
			expect(log.dismissed[1]):toBe("outside")
			w.stop()
		end)

		scenario("a live class change switches the route silently, with one content owner", function()
			local builds, live = 0, 0
			local open, log, change = caller()
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				local spec = standard(open, log, change)(UI, Host)
				spec.content = function()
					builds += 1
					live += 1
					Compose.cleanup(function()
						live -= 1
					end)
					return content(UI, Host)
				end
				return spec
			end)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			open:set(true)
			expect(w.get("Popup", "Frame") ~= nil):toBe(true)
			w.gui.SelectedObject = w.get("Inner", "TextButton")
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			expect((w.find("Popup"))):toBeNil()
			expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
			expect(builds):toBe(2)
			expect(live):toBe(1)
			expect(#log.changes):toBe(0)
			expect(#log.dismissed):toBe(0)
			expect(w.gui.SelectedObject):toBeNil()
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
			expect(w.get("Popup", "Frame") ~= nil):toBe(true)
			expect(live):toBe(1)
			w.stop()
		end)

		scenario("a refused drag on the compact sheet goes back to the accepted detent", function()
			local open, log, change = caller(false)
			local w = mount(standard(open, log, change), { motionLevel = "none" })
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			open:set(true)
			local rest = w.get("SheetPanel", "Frame").Size.Y.Offset
			local drag = w.get("UIDragDetector", "UIDragDetector")
			Nodes.fire(drag.DragStart, w.Vector2.new(0, 0))
			Nodes.fire(drag.DragContinue, w.Vector2.new(0, 500))
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(log.changes[#log.changes]):toBe(false)
			expect(w.get("SheetPanel", "Frame") ~= nil):toBe(true)
			expect(w.get("SheetPanel", "Frame").Size.Y.Offset):toBe(rest)
			w.stop()
		end)
	end)

	describe("native Popover: callbacks that throw or re-enter, and branch cycles", function()
		local scenario =
			Cases.bdd(it, "native_popover::native Popover: callbacks that throw or re-enter, and branch cycles::")
		scenario("a throwing onPresentedChange changes nothing, and a throwing onDismiss still closes once", function()
			local open = Compose.cell(true)
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = open,
					onPresentedChange = function(): ()
						error("proposal bug")
					end,
					trigger = UI.Button "Open" { label = "Open" },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			local ok, failure = pcall(function()
				Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			end)
			expect(ok):toBe(false)
			expect(string.find(tostring(failure), "proposal bug", 1, true) ~= nil):toBe(true)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			w.stop()
			local fact, calls = Compose.cell(true), 0
			local w2 = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = fact,
					onDismiss = function(): ()
						calls += 1
						error("dismiss bug")
					end,
					trigger = UI.Button "Open" { label = "Open" },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			pcall(function()
				fact:set(false)
			end)
			expect((w2.find("Panel"))):toBeNil()
			expect(calls):toBe(1)
			w2.stop()
		end)

		scenario("a caller that re-opens inside its own close callback keeps one live surface", function()
			local open = Compose.cell(true)
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = open,
					onPresentedChange = function(nextValue: boolean)
						open:set(nextValue)
						if not nextValue then
							open:set(true)
						end
					end,
					trigger = UI.Button "Open" { label = "Open" },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect(#w.all("Panel", "GuiObject")):toBe(1)
			expect((open:peek())):toBe(true)
			w.stop()
		end)

		scenario("open/close/branch cycles return the native tree to its baseline", function()
			local open, log, change = caller()
			local shown = Compose.cell(true)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "S",
					Compose.show(shown, function()
						return UI.Popover(standard(open, log, change)(UI, Host), "Tip")
					end),
				}
			end)
			local baseline = w.engine.census()
			for _ = 1, 3 do
				Nodes.fire(w.get("Open", "TextButton").Activated)
				Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
				shown:set(false)
				shown:set(true)
			end
			local after = w.engine.census()
			expect(after.live):toBe(baseline.live)
			expect(after.connections):toBe(baseline.connections)
			expect((table.concat(log.dismissed, ","))):toBe("cancel,cancel,cancel")
			w.stop()
		end)
	end)

	describe("native Popover: lifetime and contract", function()
		local scenario = Cases.bdd(it, "native_popover::native Popover: lifetime and contract::")
		scenario("owner disposal releases physically and reports cancel once; two worlds stay apart", function()
			local open, log, change = caller()
			local shown = Compose.cell(true)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.Frame {
					Name = "S",
					Compose.show(shown, function()
						return UI.Popover(standard(open, log, change)(UI, Host), "Tip")
					end),
				}
			end)
			local open2, log2, change2 = caller()
			local w2 = mount(standard(open2, log2, change2))
			open:set(true)
			open2:set(true)
			shown:set(false)
			expect((w.find("Panel"))):toBeNil()
			expect((table.concat(log.dismissed, ","))):toBe("cancel")
			expect(#log.changes):toBe(0)
			expect(w2.get("Panel", "Frame") ~= nil):toBe(true)
			expect(#log2.dismissed):toBe(0)
			w.stop()
			w2.stop()
		end)

		scenario("the spec is closed and the contract is refused by name", function()
			local function refuses(specOf: (FacetControls, RobloxHost) -> unknown, fragment: string)
				local ok, failure = pcall(function()
					Nodes.invoke(mount, specOf).stop()
				end)
				expect(ok):toBe(false)
				expect(`{fragment}: {string.find(tostring(failure), fragment, 1, true) ~= nil}`):toBe(
					`{fragment}: true`
				)
			end
			local function base(UI: FacetControls, Host: RobloxHost, extra: Nodes.Fields)
				local spec: { [string]: unknown } = {
					isPresented = Compose.cell(false),
					trigger = UI.Button "Open" { label = "Open" },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
				for key, value in extra do
					spec[key] = if value == "nil" then nil else value
				end
				return spec
			end
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { isPresented = "nil" })
			end, "isPresented")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { content = "nil" })
			end, "content")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { source = { rect = { x = 0, y = 0, w = 1, h = 1 } } })
			end, "exactly one")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { trigger = "nil", source = { rect = { x = 0, y = 0, w = 1, h = math.huge } } })
			end, "source.rect.h")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { edge = "overlap" })
			end, "edge")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { align = "middle" })
			end, "align")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { crossOffset = math.nan })
			end, "crossOffset")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { maxWidth = -4 })
			end, "maxWidth")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { compact = "never" })
			end, "compact")
			refuses(function(UI: FacetControls, Host: RobloxHost)
				return base(UI, Host, { widht = 3 })
			end, "widht")
		end)
	end)

	describe("native Popover: anchored chrome and the cancel policy (restored from 0.11 presentAnchored)", function()
		local scenario = Cases.bdd(
			it,
			"native_popover::native Popover: anchored chrome and the cancel policy (restored from 0.11 presentAnchored)::"
		)
		scenario("cancelPolicy = none keeps the panel through Cancel and an outside tap", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change, { cancelPolicy = "none" }))
			open:set(true)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated, { Position = Vector2.new(790, 590) })
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			expect(#log.changes):toBe(0)
			open:set(false)
			expect((w.find("Panel"))):toBeNil()
			w.stop()
		end)

		scenario("modal = false is chrome: no catcher, no Cancel, no selection taken", function()
			local open, log, change = caller()
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				local spec = standard(open, log, change, { modal = false })(UI, Host)
				spec.trigger = nil
				spec.source = { rect = { x = 100, y = 100, w = 40, h = 40 } }
				return spec
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			local other = w.get("Other", "TextButton")
			w.gui.SelectedObject = other
			open:set(true)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			expect((w.find("Scrim"))):toBeNil()
			expect((w.find("ModalBack"))):toBeNil()
			expect(w.get("Popup", "Frame").Active):toBe(false)
			expect(w.gui.SelectedObject):toBe(other)
			open:set(false)
			expect((w.find("Panel"))):toBeNil()
			w.stop()
		end)

		scenario("refuses a malformed modal or cancelPolicy by name", function()
			local refused: { Nodes.Fields } = { { modal = "no" }, { cancelPolicy = "never" } }
			for _, extra in refused do
				local open, log, change = caller()
				local ok, failure = pcall(function()
					mount(standard(open, log, change, extra)).stop()
				end)
				expect(ok):toBe(false)
				local key = if extra.modal ~= nil then "modal" else "cancelPolicy"
				expect(string.find(tostring(failure), key, 1, true) ~= nil):toBe(true)
			end
		end)
	end)

	describe("app.presentAnchored", function()
		local scenario = Cases.bdd(it, "native_popover::app.presentAnchored::")
		local Facet = require("../src")
		local engineLib = require("./lib/native_engine")
		local function app()
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui, input = engine.new("GuiService"), engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetFocusedTextBox", function()
				return nil
			end)
			local target = engine.new("Folder")
			return Facet.app({
				runtime = runtime,
				types = engine.types,
				parent = target,
				services = { GuiService = gui, UserInputService = input },
				motionLevel = "none",
			}),
				target
		end

		scenario("builds a panel beside a rect in its own layer and close releases it", function()
			local a, target = app()
			local dismissed = {}
			local close, screen = a.presentAnchored(function(UI: FacetControls)
				return UI.Text "Hint" { text = "Drag to steer" }
			end, {
				source = { rect = { x = 100, y = 100, w = 40, h = 40 } },
				modal = false,
				onDismiss = function(reason)
					table.insert(dismissed, reason)
				end,
			})
			expect(screen.Parent):toBe(target)
			expect(Nodes.get(screen, "Hint", "TextLabel").Text):toBe("Drag to steer")
			close()
			expect(screen.Parent):toBeNil()
			expect(dismissed):toEqual({ "cancel" })
			close()
			a.dispose()
		end)

		scenario("an outside tap on a modal panel dismisses it and releases the layer", function()
			local a = app()
			local dismissed = {}
			local _, screen = a.presentAnchored(function(UI: FacetControls)
				return UI.Text "Hint" { text = "Tap outside" }
			end, {
				source = { rect = { x = 100, y = 100, w = 40, h = 40 } },
				onDismiss = function(reason)
					table.insert(dismissed, reason)
				end,
			})
			Nodes.fire(Nodes.get(screen, "DismissTarget", "TextButton").Activated, { Position = Vector2.new(790, 590) })
			expect(dismissed):toEqual({ "outside" })
			expect(screen.Parent):toBeNil()
			a.dispose()
		end)
	end)
end
