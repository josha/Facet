--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local caller = require("./native_toast_action_fixtures").caller
	local UNDO = require("./native_toast_action_fixtures").UNDO
	local mount = require("./native_toast_action_fixtures").mount
	local frames = require("./native_toast_action_fixtures").frames

	verifyHarness:suite("native Toast with an action: focus and input", function()
		local scenario =
			Cases.harness(verifyHarness, "native_toast_action::native Toast with an action: focus and input::")
		scenario(
			"arrival never steals focus; Cancel on a focused row returns focus to the content even when refused",
			function()
				local a = caller(false)
				local w = mount({ { c = a } })
				local content = w.get("Content", "TextButton")
				w.gui.SelectedObject = content
				a.shown:set(true)
				Verify.expect(w.gui.SelectedObject):toBe(content)
				w.gui.SelectedObject = w.get("Close", "TextButton")
				Nodes.fire(w.action("ToastCancel").Pressed)
				Verify.expect(a.changes):toEqual({ false })
				Verify.expect(w.gui.SelectedObject):toBe(content)
				Verify.expect((w.rows())):toBe(1)
				w.stop()
			end
		)

		scenario("accepted removal of the focused row puts focus back on the content", function()
			local a = caller()
			local w = mount({ { c = a } })
			local content = w.get("Content", "TextButton")
			w.gui.SelectedObject = content
			a.shown:set(true)
			w.gui.SelectedObject = w.get("Close", "TextButton")
			Nodes.fire(w.get("Close", "TextButton").Activated)
			Verify.expect((w.rows())):toBe(0)
			Verify.expect(w.gui.SelectedObject):toBe(content)
			w.stop()
		end)

		scenario("an owner teardown of the focused row puts focus back on the content", function()
			local a = caller()
			local w = mount({ { c = a } })
			local content = w.get("Content", "TextButton")
			w.gui.SelectedObject = content
			a.shown:set(true)
			w.gui.SelectedObject = w.get("Action", "TextButton")
			w.gate:set(false)
			Verify.expect((w.rows())):toBe(0)
			Verify.expect(w.gui.SelectedObject):toBe(content)
			w.stop()
		end)

		scenario("one Down from the control that raised the row reaches it, and the link goes with the row", function()
			local a = caller()
			local w = mount({ { c = a } })
			local content = w.get("Content", "TextButton")
			w.gui.SelectedObject = content
			a.shown:set(true)
			local undo = w.get("Action", "TextButton")
			Verify.expect(undo ~= nil):toBe(true)
			Verify.expect(content.NextSelectionDown):toBe(undo)
			a.shown:set(false)
			frames(w, 1)
			Verify.expect(content.NextSelectionDown):toBe(nil)
			w.stop()
		end)

		scenario("the Down link from the raiser goes away once the selection moves on", function()
			local a = caller()
			local w = mount({ { c = a } })
			local content = w.get("Content", "TextButton")
			w.gui.SelectedObject = content
			a.shown:set(true)
			Verify.expect(content.NextSelectionDown):toBe(w.get("Action", "TextButton"))
			w.gui.SelectedObject = w.get("Action", "TextButton")
			Verify.expect(content.NextSelectionDown):toBe(w.get("Action", "TextButton"))
			local page = w.get("Page", "Frame")
			page.Selectable = true
			w.gui.SelectedObject = page
			Verify.expect(content.NextSelectionDown):toBe(nil)
			Verify.expect((w.rows())):toBe(1)
			w.stop()
		end)

		scenario("a pointer press on Close leaves no click-eating catcher behind", function()
			local a = caller()
			a.shown:set(true)
			local w = mount({ { c = a } })
			Nodes.fire(w.get("Close", "TextButton").Activated)
			Verify.expect((w.find("Scrim"))):toBeNil()
			Verify.expect((w.find("ModalBack"))):toBeNil()
			w.stop()
		end)
	end)

	verifyHarness:suite("native Toast with an action: without a binding", function()
		verifyHarness:case("the action runs and retires it; Close retires it; no duration never expires", {
			id = "native_toast_action::native Toast with an action: without a binding::the action runs and retires it; Close retires it; no duration never expires",
			run = function()
				local runs, reasons = 0, {}
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Compose.show(shown, function()
							return Host.Frame {
								UI.Toast "A" {
									message = "Kart sold",
									action = {
										label = "Undo",
										onActivate = function()
											runs += 1
										end,
									},
									onDismiss = function(
										reason: "action" | "cancel" | "capacity" | "close" | "manual" | "preempt" | "supersede" | "timeout"
									)
										table.insert(reasons, reason)
									end,
								},
								UI.Toast "B" {
									message = "Saved",
									action = UNDO,
									onDismiss = function(
										reason: "action" | "cancel" | "capacity" | "close" | "manual" | "preempt" | "supersede" | "timeout"
									)
										table.insert(reasons, reason)
									end,
								},
							}
						end),
					}
				end, { motionLevel = "none" })
				frames(w, 30)
				Verify.expect((w.get("A", "Frame"):GetAttribute("ToastVisible"))):toBe(true)
				Verify.expect((w.get("B", "Frame"):GetAttribute("ToastQueued"))):toBe(true)
				Nodes.fire(w.get("Action", "TextButton").Activated)
				Verify.expect(runs):toBe(1)
				Verify.expect((w.get("B", "Frame"):GetAttribute("ToastVisible"))):toBe(true)
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect((table.concat(reasons, ","))):toBe("action,close")
				Verify.expect(#w.all("Snack", "GuiObject")):toBe(0)
				w.stop()
			end,
		})
	end)
end
