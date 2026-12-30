--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local RadialTypes = require("../src/ui/radial_types")
	local RadialProps = require("../src/ui/radial_props")
	local expect = require("./owns_input_fixtures").expect
	local world = require("./owns_input_fixtures").world
	local engineLib = require("./lib/native_engine")
	local context = require("../src/ui/context")
	local gameplayHold = require("../src/ui/gameplay_hold")
	type Press = {
		KeyCode: Enum.KeyCode?,
		UserInputType: Enum.UserInputType,
		UserInputState: Enum.UserInputState,
	}
	local timed = require("./owns_input_fixtures").timed
	local confirm = require("./owns_input_fixtures").confirm

	verifyHarness:suite("environment.ownsInput", function()
		verifyHarness:case("is true while a Dialog is open and false at rest", {
			id = "owns_input::dialog",
			run = function(check: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return UI.Dialog "Confirm" {
						isPresented = open,
						title = "Confirm",
						content = function(): Instance
							return Host.TextLabel "Line" { Text = "Line" }
						end,
					}
				end)
				check:defer(w.stop)
				expect(probe.owns:peek()):toBe(false)
				open:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(true)
				open:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
				expect(probe.suspended:peek()):toBe(false)
			end,
		})

		verifyHarness:case("is true while a Sheet or a Menu is open", {
			id = "owns_input::sheet and menu",
			run = function(check: Verify.Context)
				local sheet: BooleanCell = Compose.cell(false)
				local menu: BooleanCell = Compose.cell(false)
				local items: { Facet.MenuItem } = { { id = "one", label = "One", onSelect = function() end } }
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return Host.Frame "Root" {
						UI.Sheet "Shop" {
							isPresented = sheet,
							title = "Shop",
							content = function(): Instance
								return Host.TextLabel "Line" { Text = "Line" }
							end,
						},
						UI.Menu "More" {
							label = "More",
							isPresented = menu,
							items = items,
						},
					}
				end)
				check:defer(w.stop)
				expect(probe.owns:peek()):toBe(false)
				sheet:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				sheet:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
				menu:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				menu:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("is true for an open RadialMenu, which does not suspend gameplay", {
			id = "owns_input::radial",
			run = function(check: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local action: RadialTypes.RadialAction<string> = { id = "Wave", label = "Wave" }
				local radial: RadialProps.RadialMenuSpec<string> = { isPresented = open, items = { action } }
				local w, probe = world(function(UI: FacetControls): Instance
					local build: Facet.RadialMenuBuilder = UI.RadialMenu
					return build<<string>>(radial)
				end)
				check:defer(w.stop)
				open:set(true)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(false)
				open:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("is true while a TextInput has focus, without suspending gameplay", {
			id = "owns_input::text input",
			run = function(check: Verify.Context)
				local value = Compose.cell("")
				local shown: BooleanCell = Compose.cell(true)
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return Host.Frame "Root" {
						Compose.show(function(use: Compose.Use): boolean
							return use(shown)
						end, function(): Instance
							return UI.TextInput "Name" { value = value, placeholder = "Name" }
						end),
					}
				end)
				check:defer(w.stop)
				local function field(): TextBox
					local found = Nodes.as(w.find("Name"), "TextBox")
					local box = if found:IsA("TextBox") then found else found:FindFirstChildWhichIsA("TextBox", true)
					return Nodes.as(assert(box), "TextBox")
				end
				expect(probe.owns:peek()):toBe(false)
				local box = field()
				Nodes.fire(box.Focused)
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(false)
				Nodes.fire(box.Focused)
				Nodes.fire(box.FocusLost, false)
				expect(probe.owns:peek()):toBe(false)
				Nodes.fire(box.Focused)
				expect(probe.owns:peek()):toBe(true)
				shown:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("stays true until the last owner releases", {
			id = "owns_input::stacked owners",
			run = function(check: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local value = Compose.cell("")
				local w, probe = world(function(UI: FacetControls): Instance
					return UI.Dialog "Rename" {
						isPresented = open,
						title = "Rename",
						content = function(): Instance
							return UI.TextInput "Name" { value = value }
						end,
					}
				end)
				check:defer(w.stop)
				open:set(true)
				w.advance(1, 4)
				local found = Nodes.as(w.find("Name"), "TextBox")
				local box = if found:IsA("TextBox") then found else found:FindFirstChildWhichIsA("TextBox", true)
				Nodes.fire(box.Focused)
				Nodes.fire(box.FocusLost, false)
				expect(probe.owns:peek()):toBe(true)
				open:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})
	end)

	verifyHarness:suite("environment.ownsInput holds until the closing input ends", function()
		verifyHarness:case("a Back press keeps it true until the button is up, in either event order", {
			id = "owns_input::closing back press",
			run = function(t: Verify.Context)
				for _, order in { "input first", "action first" } do
					local open: BooleanCell = Compose.cell(true)
					local w = timed(t, confirm(open))
					w.settle()
					expect(w.owns:peek()):toBe(true)
					local back = Nodes.as(w.action("ModalBack"), "InputAction")
					local event: Press
					if order == "input first" then
						event = w.press("ButtonB", "Gamepad1")
						Nodes.fire(back.Pressed)
					else
						Nodes.fire(back.Pressed)
						expect(w.owns:peek()):toBe(true)
						event = w.press("ButtonB", "Gamepad1")
					end
					expect(open:peek()):toBe(false)
					expect(w.suspended:peek()):toBe(false)
					expect(w.owns:peek()):toBeTrueWith(order .. ": released during the press")
					w.frame()
					w.frame()
					expect(w.owns:peek()):toBeTrueWith(order .. ": released while the button is down")
					w.lift(event)
					expect(w.owns:peek()):toBeTrueWith(order .. ": released inside the release event")
					w.frame()
					expect(w.owns:peek()):toBe(false)
					expect(w.connections()):toBe(0)
				end
			end,
		})

		verifyHarness:case("a release that closes the surface keeps it true for the rest of that frame", {
			id = "owns_input::closing pointer release",
			run = function(t: Verify.Context)
				local open: BooleanCell = Compose.cell(true)
				local w = timed(t, confirm(open))
				w.settle()
				Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated)
				expect(open:peek()):toBe(false)
				expect(w.owns:peek()):toBe(true)
				w.frame()
				expect(w.owns:peek()):toBe(false)
				expect(w.connections()):toBe(0)
			end,
		})

		verifyHarness:case("a close after the frame's input was handled releases at once", {
			id = "owns_input::render phase close",
			run = function(t: Verify.Context)
				local open: BooleanCell = Compose.cell(true)
				local w = timed(t, confirm(open))
				w.settle()
				w.render()
				open:set(false)
				expect(w.owns:peek()):toBe(false)
				expect(w.connections()):toBe(0)
			end,
		})

		verifyHarness:case("an input whose end never arrives cannot hold it for more than a second", {
			id = "owns_input::lost end",
			run = function(t: Verify.Context)
				local open: BooleanCell = Compose.cell(true)
				local w = timed(t, confirm(open))
				w.settle()
				w.press("Escape")
				open:set(false)
				for _ = 1, 59 do
					w.frame(1 / 60)
				end
				expect(w.owns:peek()):toBe(true)
				w.frame(1 / 60)
				w.frame(1 / 60)
				expect(w.owns:peek()):toBe(false)
				expect(w.connections()):toBe(0)
			end,
		})

		verifyHarness:case("an input that began before the surface opened is not waited for", {
			id = "owns_input::earlier input",
			run = function(t: Verify.Context)
				local open: BooleanCell = Compose.cell(false)
				local w = timed(t, confirm(open))
				w.press("W")
				open:set(true)
				w.frame()
				expect(w.owns:peek()):toBe(true)
				w.render()
				open:set(false)
				expect(w.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("opening again during the hold keeps it true and the next close holds again", {
			id = "owns_input::reopen during hold",
			run = function(t: Verify.Context)
				local open: BooleanCell = Compose.cell(true)
				local w = timed(t, confirm(open))
				w.settle()
				local event = w.press("Escape")
				open:set(false)
				expect(w.owns:peek()):toBe(true)
				open:set(true)
				w.lift(event)
				w.frame()
				w.frame()
				expect(w.owns:peek()):toBe(true)
				w.render()
				open:set(false)
				expect(w.owns:peek()):toBe(false)
			end,
		})

		verifyHarness:case("the key or click that ends text editing stays owned until it is up", {
			id = "owns_input::closing text input",
			run = function(t: Verify.Context)
				local E = engineLib.types.Enum
				for _, closing in { { "Return", "Keyboard" }, { "", "MouseButton1" } } do
					local value = Compose.cell("")
					local w = timed(t, function(UI: FacetControls): Instance
						return UI.TextInput "Name" { value = value }
					end)
					local found = Nodes.as(w.find("Name"), "TextBox")
					local box = if found:IsA("TextBox") then found else found:FindFirstChildWhichIsA("TextBox", true)
					w.frame()
					Nodes.fire(box.Focused)
					expect(w.owns:peek()):toBe(true)
					w.frame()
					w.render()
					local event = {
						KeyCode = E.KeyCode:FromName(closing[1]),
						UserInputType = assert(E.UserInputType:FromName(closing[2])),
						UserInputState = E.UserInputState.Begin,
					}
					Nodes.fire(box.FocusLost, closing[1] == "Return", event)
					expect(w.owns:peek()):toBeTrueWith(closing[2] .. ": released inside FocusLost")
					w.frame()
					expect(w.owns:peek()):toBeTrueWith(closing[2] .. ": released while the input is down")
					w.lift(event)
					w.frame()
					expect(w.owns:peek()):toBe(false)
				end
			end,
		})
	end)

	verifyHarness:suite("the typed entry of a DateTimePicker owns input while it has focus", function()
		verifyHarness:case("focus takes input, and losing focus or leaving the tree gives it back", {
			id = "owns_input::date entry",
			run = function(check: Verify.Context)
				local shown: BooleanCell = Compose.cell(true)
				local when = Compose.cell<<Facet.CivilDate?>>(nil)
				local w, probe = world(function(UI: FacetControls, Host: RobloxHost): Instance
					return Host.Frame "Root" {
						Compose.show(function(use: Compose.Use): boolean
							return use(shown)
						end, function(): Instance
							return UI.DateTimePicker "When" { value = when, onChange = function() end }
						end),
					}
				end)
				check:defer(w.stop)
				local entry = Nodes.as(w.find("Entry"), "TextBox")
				expect(entry:IsA("TextBox")):toBe(true)
				expect(probe.owns:peek()):toBe(false)
				Nodes.fire(entry.Focused)
				expect(probe.owns:peek()):toBe(true)
				expect(probe.suspended:peek()):toBe(false)
				Nodes.fire(entry.Focused)
				Nodes.fire(entry.FocusLost, false)
				expect(probe.owns:peek()):toBe(false)
				Nodes.fire(entry.Focused)
				expect(probe.owns:peek()):toBe(true)
				shown:set(false)
				w.advance(1, 4)
				expect(probe.owns:peek()):toBe(false)
			end,
		})
	end)

	verifyHarness:suite("the input lease", function()
		local function lease(t: Verify.Context)
			local engine = engineLib.new()
			local gui = engine.new("GuiService")
			local runtime = Facet.Roblox.createRuntime(engine)
			t:defer(function()
				runtime:dispose()
			end)
			local ctx = context(Compose, runtime, { types = engine.types, services = { GuiService = gui } })
			return ctx, gui
		end

		verifyHarness:case("a release that runs twice gives back one ownership", {
			id = "owns_input::double release",
			run = function(t: Verify.Context)
				local ctx, gui = lease(t)
				local owned = gameplayHold.owned(ctx)
				local first, second = gameplayHold.own(ctx, gui), gameplayHold.own(ctx, gui)
				first()
				first()
				expect(owned:peek()):toBe(true)
				second()
				expect(owned:peek()):toBe(false)
				local third = gameplayHold.own(ctx, gui)
				expect(owned:peek()):toBe(true)
				second()
				first()
				expect(owned:peek()):toBe(true)
				third()
				third()
				expect(owned:peek()):toBe(false)
				local hold = gameplayHold.hold(ctx, gui, true)
				local other = gameplayHold.own(ctx, gui)
				hold()
				hold()
				expect(owned:peek()):toBe(true)
				expect(gameplayHold.suspended(ctx):peek()):toBe(false)
				other()
				expect(owned:peek()):toBe(false)
			end,
		})

		verifyHarness:case("a restore waits for the last owner and every restore runs", {
			id = "owns_input::restores",
			run = function(t: Verify.Context)
				local ctx, gui = lease(t)
				local ran: { string } = {}
				gameplayHold.afterOwned(ctx, function()
					table.insert(ran, "idle")
				end)
				expect(table.concat(ran, ",")):toBe("idle")
				local first, second = gameplayHold.own(ctx, gui), gameplayHold.own(ctx, gui)
				gameplayHold.afterOwned(ctx, function()
					table.insert(ran, "a")
					error("restore failed", 0)
				end)
				gameplayHold.afterOwned(ctx, function()
					table.insert(ran, "b")
				end)
				first()
				expect(table.concat(ran, ",")):toBe("idle")
				local ok, failure = pcall(second, nil)
				expect(table.concat(ran, ",")):toBe("idle,a,b")
				expect(ok):toBe(false)
				expect(string.find(tostring(failure), "restore failed", 1, true) ~= nil):toBe(true)
				expect(gameplayHold.owned(ctx):peek()):toBe(false)
				gameplayHold.own(ctx, gui)()
				expect(table.concat(ran, ",")):toBe("idle,a,b")
			end,
		})
	end)
end
