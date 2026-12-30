--!strict
local Bdd = require("@verify/src/bdd")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local parts = require("../src/ui/overlay_parts")
local Nodes = require("./lib/nodes")
local World = require("./lib/world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	local UIT = require("./native_dialog_fixtures").UIT
	local act = require("./native_dialog_fixtures").act
	local caller = require("./native_dialog_fixtures").caller
	local standard = require("./native_dialog_fixtures").standard
	local mount = require("./native_dialog_fixtures").mount
	local openDialog = require("./native_dialog_fixtures").openDialog
	local btn = require("./native_dialog_fixtures").btn
	local function suite(title: string, body: (case: (string, Bdd.Body, string?) -> ()) -> ())
		describe(title, function()
			body(Cases.bdd(it, `native_dialog::{title}::`))
		end)
	end

	suite("native Dialog: the caller's fact decides", function(case)
		case("keeps the claimed selection and parent when the entry fade completes", function(own)
			local w = openDialog(own, nil, nil, { lastInputType = UIT.Keyboard })
			local stay = btn(w, "Leave")
			expect(w.find("Fade") ~= nil and stay:IsDescendantOf(w.get("Fade", "CanvasGroup"))):toBe(true)
			expect(w.gui.SelectedObject):toBe(stay)
			stay.AncestryChanged:Connect(function()
				if w.gui.SelectedObject == stay then
					w.gui.SelectedObject = nil
				end
			end)
			w.advance(1, 60)
			expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(0)
			expect(w.gui.SelectedObject):toBe(stay)
		end)

		case("a child that arrives while the entry fade runs joins the fading group", function(own)
			local w = openDialog(own)
			local fade = w.get("Fade", "CanvasGroup")
			expect(fade ~= nil):toBe(true)
			local late = w.engine.new("Frame")
			late.Name, late.Parent = "Late", fade.Parent
			w.advance(1 / 60)
			expect(late.Parent):toBe(fade)
			w.advance(1, 60)
			expect(w.get("Fade", "CanvasGroup").GroupTransparency):toBe(0)
			expect(late.Parent):toBe(fade)
		end)

		case("a dialog with actions has no close control unless it asks; one without actions keeps it", function(own)
			local w = openDialog(own, { closeButton = true })
			expect((w.get("Close", "TextButton"):IsDescendantOf(w.get("Header", "Frame")))):toBe(true)
			local bare = openDialog(own, { actions = {} })
			expect(bare.get("Close", "TextButton") ~= nil):toBe(true)
		end)

		case("the icon close control meets the theme's minimum target at ten-foot distance", function(own)
			local themes = require("../src/ui/themes")(Compose)
			local far = themes.forDistance(themes.neutralPackage(), "ten-foot")
			local minimum = far.metrics.targetSizes.minimum
			expect(minimum > 44):toBe(true)
			local w = openDialog(own, { closeButton = true }, { theme = far })
			local close = w.get("Close", "TextButton")
			expect(close.Size.X.Offset):toBe(minimum)
			expect(close.Size.Y.Offset):toBe(minimum)
		end)

		case(
			"the close button proposes: refused keeps the same surface and focus, accepted reports close",
			function(own)
				local w, _, log = openDialog(own, { closeButton = true }, nil, { lastInputType = UIT.Keyboard }, false)
				local panel, close = w.get("Panel", "Frame"), w.get("Close", "TextButton")
				w.gui.SelectedObject = close
				Nodes.fire(close.Activated)
				expect(w.get("Panel", "Frame")):toBe(panel)
				expect(w.gui.SelectedObject):toBe(close)
				expect(log.changes[#log.changes]):toBe(false)
				expect(#log.dismissed):toBe(0)
				local w2, _, log2 = openDialog(own, { closeButton = true }, nil, { lastInputType = UIT.Keyboard })
				expect(w2.gui.SelectedObject):toBe(btn(w2, "Leave"))
				Nodes.fire(w2.get("Close", "TextButton").Activated)
				expect(w2.find("Panel")):toBe(nil)
				expect(table.concat(log2.dismissed, ",")):toBe("close")
				expect(w2.gui.SelectedObject):toBe(w2.find("Opener"))
			end
		)

		case("Cancel runs an eligible cancel action first; without one it proposes cancel", function(own)
			local w, _, log = openDialog(own)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect(table.concat(log.pressed, ",")):toBe("Stay")
			expect(w.find("Panel")):toBe(nil)
			expect(table.concat(log.dismissed, ",")):toBe("action")
			local w2, _, log2 = openDialog(own, {
				actions = { act("Stay", "cancel", nil, { enabled = false }), act("Leave") },
			})
			Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
			expect(w2.find("Panel")):toBe(nil)
			expect(table.concat(log2.dismissed, ",")):toBe("cancel")
		end)

		case("an action that accepts false during its callback closes with reason action", function(own)
			local open, log, change = caller()
			local w = mount(standard(open, log, change, {
				actions = { act("Leave", "default", function()
					open:set(false)
				end) },
			}))
			own(w.stop)
			Nodes.fire(btn(w, "Leave").Activated)
			expect(w.find("Panel")):toBe(nil)
			expect(table.concat(log.dismissed, ",")):toBe("action")
		end)

		case("an action press proposes the close after its callback; keepOpen opts out", function(own)
			local open, log, change = caller()
			local w = mount(standard(open, log, change, {
				actions = {
					act("Apply", nil, function()
						table.insert(log.pressed, "Apply")
					end, { keepOpen = true }),
					act("Leave", nil, function()
						table.insert(log.pressed, "Leave")
					end),
				},
			}))
			own(w.stop)
			Nodes.fire(btn(w, "Apply").Activated)
			expect(#log.changes):toBe(0)
			expect(w.find("Panel") ~= nil):toBe(true)
			Nodes.fire(btn(w, "Leave").Activated)
			expect(table.concat(log.pressed, ",")):toBe("Apply,Leave")
			expect(#log.changes == 1 and log.changes[1] == false):toBe(true)
			expect(table.concat(log.dismissed, ",")):toBe("action")
			local kept, _, refusedLog = openDialog(own, nil, nil, nil, false)
			Nodes.fire(btn(kept, "Leave").Activated)
			expect(#refusedLog.changes == 1 and refusedLog.changes[1] == false):toBe(true)
			expect(kept.find("Panel") ~= nil):toBe(true)
			expect(table.concat(refusedLog.dismissed, ",")):toBe("")
			expect(function()
				Nodes.invoke(
					parts.checkActions,
					{},
					"UI.Sheet",
					{ { id = "A", label = "A", keepOpen = true, onActivate = print } },
					2
				)
			end):toThrow()
		end)

		case("a throwing action proposes nothing and leaves the bookkeeping sound", function(own)
			local w, open, log = openDialog(own, {
				actions = { act("Boom", nil, function()
					error("caller bug")
				end) },
			})
			local ok, failure = pcall(function()
				Nodes.fire(btn(w, "Boom").Activated)
			end)
			expect(ok):toBe(false)
			expect(World.mentions(tostring(failure), "caller bug")):toBe(true)
			expect(w.find("Panel") ~= nil):toBe(true)
			open:set(false)
			expect(table.concat(log.dismissed, ",")):toBe("cancel")
		end)

		case("a throwing proposal is raised and changes nothing", function(own)
			local open, log = caller()
			local w = mount(standard(open, log, function()
				error("proposal bug")
			end, { closeButton = true }))
			own(w.stop)
			local ok, failure = pcall(function()
				Nodes.fire(w.get("Close", "TextButton").Activated)
			end)
			expect(ok):toBe(false)
			expect(World.mentions(tostring(failure), "proposal bug")):toBe(true)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			open:set(false)
			expect(table.concat(log.dismissed, ",")):toBe("cancel")
		end)

		case("the backdrop proposes outside; with no callback and no close it only swallows", function(own)
			local w, _, log = openDialog(own)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
			expect(table.concat(log.dismissed, ",")):toBe("outside")
			local fact = Compose.cell(true)
			local w2 = mount(function(_, Host: Facet.Host)
				return {
					isPresented = fact,
					closeButton = false,
					title = "Read this",
					content = function(): Instance
						return Host.TextLabel "Line" { Text = "Body" }
					end,
				}
			end)
			own(w2.stop)
			expect(w2.find("Close")):toBe(nil)
			Nodes.fire(w2.get("DismissTarget", "TextButton").Activated)
			Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
			expect(w2.get("Panel", "Frame") ~= nil):toBe(true)
			fact:set(false)
			expect(w2.find("Panel")):toBe(nil)
		end)

		case("Return fires the default action; a disabled or busy one cannot fire by any route", function(own)
			local w, _, log = openDialog(own)
			Nodes.fire(w.action("Shortcut").Pressed)
			expect(table.concat(log.pressed, ",")):toBe("Leave")
			local open2, log2, change2 = caller()
			local w2 = mount(standard(open2, log2, change2, {
				closeButton = false,
				actions = {
					act("Go", "default", function()
						table.insert(log2.pressed, "Go")
					end, { busy = true }),
					act("Stop", "cancel", function()
						table.insert(log2.pressed, "Stop")
					end, { busy = true }),
				},
			}))
			own(w2.stop)
			expect(w2.findAction("Shortcut")):toBe(nil)
			Nodes.fire(btn(w2, "Go").Activated)
			expect(#log2.pressed):toBe(0)
			Nodes.fire(w2.get("ModalBack", "InputAction").Pressed)
			expect(#log2.pressed):toBe(0)
			expect(table.concat(log2.dismissed, ",")):toBe("cancel")
		end)

		case("the default action has the emphasis appearance; cancel and destructive keep their paint", function(own)
			local w, open = openDialog(own, {
				actions = { act("Stay", "cancel"), act("Sell", "destructive"), act("Later"), act("Buy", "default") },
			})
			local checks: { { id: string, appearance: string, accent: boolean, tag: string? } } = {
				{ id = "Buy", appearance = "emphasis", accent = true, tag = "facet-role-default" },
				{ id = "Stay", appearance = "standard", accent = false, tag = "facet-role-cancel" },
				{ id = "Sell", appearance = "standard", accent = false, tag = "facet-role-destructive" },
				{ id = "Later", appearance = "standard", accent = false },
			}
			for _, item in checks do
				local button = btn(w, item.id)
				expect(button:GetAttribute("appearance")):toBe(item.appearance)
				expect(button:HasTag("facet-accent")):toBe(item.accent)
				if item.tag then
					expect(button:HasTag(item.tag)):toBe(true)
				end
			end
			Nodes.fire(w.action("Shortcut").Pressed)
			expect((open:peek())):toBe(false)
			local plain = openDialog(own, { actions = { act("Retry"), act("Leave") } })
			for _, id in { "Retry", "Leave" } do
				expect(btn(plain, id):GetAttribute("appearance")):toBe("standard")
			end
		end)
	end)
end
