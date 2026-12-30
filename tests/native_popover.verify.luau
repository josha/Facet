--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local Compose = require("../src/vendor/compose/src/core")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local caller = require("./native_popover_fixtures").caller
	local content = require("./native_popover_fixtures").content
	local mount = require("./native_popover_fixtures").mount
	local standard = require("./native_popover_fixtures").standard

	describe("native Popover: the caller's fact decides, proposals ask", function()
		local scenario = Cases.bdd(it, "native_popover::native Popover: the caller's fact decides, proposals ask::")
		scenario("shows Close on modal panels and keeps a refused proposal visible", function()
			local open, log, change = caller(false)
			local w = mount(standard(open, log, change, { closeButton = true }))
			open:set(true)
			local close = w.get("CloseCommand", "TextButton")
			expect(close.Visible):toBe(true)
			expect(close.Size.X.Scale):toBe(0)
			expect(close.Size.X.Offset):toBe(close.Size.Y.Offset)
			expect(close:HasTag("facet-appearance-utility")):toBe(true)
			expect(w.get("Panel", "Frame"):FindFirstChildWhichIsA("UICorner")):toBe(nil)
			Nodes.fire(close.Activated)
			expect(open:peek()):toBe(true)
			expect(log.changes[1]):toBe(false)
			w.stop()
		end)
		scenario("an anchored panel shows its title as a heading in the row with Close, above the content", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change, { closeButton = true, title = "Driving options" }))
			open:set(true)
			local header = w.get("CloseHeader", "Frame")
			local title = Nodes.as(header:FindFirstChild("Title"), "TextLabel")
			local close = Nodes.as(header:FindFirstChild("CloseCommand"), "TextButton")
			expect(title.Text):toBe("Driving options")
			expect(title:HasTag("facet-type-heading")):toBe(true)
			expect(close ~= nil):toBe(true)
			expect(title.LayoutOrder < close.LayoutOrder):toBe(true)
			expect(header.LayoutOrder < w.get("Card", "Frame").LayoutOrder):toBe(true)
			w.stop()
			local open2, log2, change2 = caller()
			local w2 = mount(standard(open2, log2, change2, { modal = false, title = "Hint" }))
			open2:set(true)
			local header2 = w2.get("CloseHeader", "Frame")
			expect(Nodes.as(header2:FindFirstChild("Title"), "TextLabel").Text):toBe("Hint")
			expect(header2:FindFirstChild("CloseCommand")):toBe(nil)
			w2.stop()
		end)
		scenario("a trigger press proposes, and an accepted fact presents an anchored panel", function()
			local open, log, change = caller()
			local w = assert(mount(standard(open, log, change)))
			expect((w.find("Panel"))):toBeNil()
			Nodes.fire(w.get("Open", "TextButton").Activated)
			expect(#log.changes):toBe(1)
			expect(log.changes[1]):toBe(true)
			expect(Nodes.as(Nodes.find(w.get("Body", "ScrollingFrame"), "Line"), "TextLabel").Text):toBe("Popover body")
			expect((Nodes.as(w.find("TipModal"), "Frame"):GetAttribute("FacetRoute"))):toBe("popover")
			expect(Nodes.as(w.find("Scrim"), "ScrollingFrame").BackgroundTransparency):toBe(1)
			w.stop()
		end)

		scenario("a refused proposal presents nothing, and a refused close keeps the same surface and focus", function()
			local open, log, change = caller(false)
			local w = assert(mount(standard(open, log, change)))
			Nodes.fire(w.get("Open", "TextButton").Activated)
			expect((w.find("Panel"))):toBeNil()
			open:set(true)
			local panel = w.get("Panel", "Frame")
			expect(panel ~= nil):toBe(true)
			local inner = Nodes.as(Nodes.find(panel, "Inner"), "TextButton")
			w.gui.SelectedObject = inner
			Nodes.fire(Nodes.as(w.find("ModalBack"), "InputAction").Pressed)
			Nodes.fire(Nodes.as(w.find("DismissTarget"), "TextButton").Activated, { Position = Vector2.new(790, 590) })
			expect((w.find("Panel"))):toBe(panel)
			expect(w.gui.SelectedObject):toBe(inner)
			expect(#log.dismissed):toBe(0)
			expect(log.changes[#log.changes]):toBe(false)
			w.stop()
		end)

		scenario("an outside tap closes a popover whose full-screen popup layer covers the tap", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change))
			open:set(true)
			local panel = w.get("Panel", "Frame")
			w.engine.environment.poke(assert(panel.Parent), "AbsoluteSize", Vector2.new(800, 600))
			w.engine.environment.poke(
				assert(w.get("Scrim", "ScrollingFrame").Parent),
				"AbsoluteSize",
				Vector2.new(800, 600)
			)
			w.engine.environment.poke(panel, "AbsolutePosition", Vector2.new(10, 10))
			w.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(200, 100))
			local outline = w.get("OutlineFade", "Frame")
			w.engine.environment.poke(outline, "AbsolutePosition", Vector2.new(0, 0))
			w.engine.environment.poke(outline, "AbsoluteSize", Vector2.new(800, 600))
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated, { Position = Vector2.new(100, 50) })
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated, { Position = Vector2.new(700, 500) })
			expect((w.find("Panel"))):toBeNil()
			expect((table.concat(log.dismissed, ","))):toBe("outside")
			w.stop()
		end)

		scenario("Cancel, an outside tap and a press on the trigger each close with their own reason, once", function()
			for _, case in { "cancel", "outside", "trigger" } do
				local open, log, change = caller()
				local w = mount(standard(open, log, change))
				open:set(true)
				expect(w.get("Panel", "Frame") ~= nil):toBe(true)
				if case == "cancel" then
					Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
				elseif case == "outside" then
					Nodes.fire(w.get("DismissTarget", "TextButton").Activated, { Position = Vector2.new(790, 590) })
				else
					Nodes.fire(w.get("Open", "TextButton").Activated)
					expect(w.get("Panel", "Frame") ~= nil):toBe(true)
					local catcher = w.get("DismissTarget", "TextButton")
					local modal = assert(catcher.Parent)
					w.engine.environment.poke(modal, "AbsoluteSize", Vector2.new(800, 600))
					w.engine.environment.poke(w.get("Popup", "Frame"), "AbsoluteSize", Vector2.new(800, 600))
					w.engine.environment.poke(w.get("Panel", "Frame"), "AbsolutePosition", Vector2.new(177, 212))
					w.engine.environment.poke(w.get("Panel", "Frame"), "AbsoluteSize", Vector2.new(107, 76))
					Nodes.fire(catcher.Activated, { Position = Vector2.new(230, 200) })
					expect(w.get("Panel", "Frame") ~= nil):toBe(true)
					Nodes.fire(catcher.Activated, { Position = Vector2.new(230, 182) })
				end
				expect(`{case}: {tostring(w.find("Panel") == nil)}`):toBe(`{case}: true`)
				expect((open:peek())):toBe(false)
				expect((table.concat(log.dismissed, ","))):toBe(if case == "trigger" then "outside" else case)
				w.stop()
			end
		end)

		scenario("without onPresentedChange nothing interactive opens or closes it; the fact still does", function()
			local open = Compose.cell(false)
			local w = mount(function(UI: FacetControls, Host: RobloxHost)
				return {
					isPresented = open,
					trigger = UI.Button "Open" { label = "Open" },
					content = function(): Instance
						return content(UI, Host)
					end,
				}
			end)
			Nodes.fire(w.get("Open", "TextButton").Activated)
			expect((w.find("Panel"))):toBeNil()
			open:set(true)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			open:set(false)
			expect((w.find("Panel"))):toBeNil()
			w.stop()
		end)
	end)

	describe("native Popover: every input class opens and closes it through a real route", function()
		local scenario = Cases.bdd(
			it,
			"native_popover::native Popover: every input class opens and closes it through a real route::"
		)
		scenario("pointer: a click on the trigger opens it and a click outside closes it", function()
			local open, log, change = caller()
			local w = mount(standard(open, log, change))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
			Nodes.fire(w.get("Open", "TextButton").Activated)
			expect(w.get("Panel", "Frame") ~= nil):toBe(true)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated, { Position = Vector2.new(790, 590) })
			expect((open:peek())):toBe(false)
			expect((table.concat(log.dismissed, ","))):toBe("outside")
			w.stop()
		end)

		scenario(
			"keyboard: Return on the focused trigger opens it into the content, and closing returns focus",
			function()
				local open, log, change = caller()
				local w = assert(mount(standard(open, log, change)))
				local trigger = w.get("Open", "TextButton")
				w.engine.environment.fakeOn(w.input, "GetLastInputType", function()
					return w.Enum.UserInputType.Keyboard
				end)
				w.gui.SelectedObject = trigger
				Nodes.fire(w.action("Activate").Pressed)
				expect((open:peek())):toBe(true)
				expect((assert(w.gui.SelectedObject):IsDescendantOf(w.get("Body", "ScrollingFrame")))):toBe(true)
				open:set(false)
				expect((table.concat(log.dismissed, ","))):toBe("cancel")
				expect(w.gui.SelectedObject):toBe(trigger)
				w.stop()
			end
		)

		scenario("gamepad: ButtonA on the focused trigger opens it, and ButtonB proposes the close", function()
			local open, log, change = caller()
			local w = assert(mount(standard(open, log, change)))
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
			local trigger = w.get("Open", "TextButton")
			w.gui.SelectedObject = trigger
			Nodes.fire(trigger.Activated)
			expect((open:peek())):toBe(true)
			expect((assert(w.gui.SelectedObject):IsDescendantOf(w.get("Panel", "Frame")))):toBe(true)
			Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
			expect((open:peek())):toBe(false)
			expect((table.concat(log.dismissed, ","))):toBe("cancel")
			expect(w.gui.SelectedObject):toBe(trigger)
			w.stop()
		end)
	end)

	require("./native_popover_anchor_loss")(verifyHarness, require("../src/ui/overlay_placement").solve)

	require("./native_popover_compact_sheet")(verifyHarness)

	require("./native_popover_touch_placement")(verifyHarness)
end
