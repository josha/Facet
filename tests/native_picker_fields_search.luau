--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Compose = require("../src/vendor/compose/src/core")
	local expect = require("./native_picker_fields_fixtures").expect
	local THREE = require("./native_picker_fields_fixtures").THREE
	local find = require("./native_picker_fields_fixtures").find
	local world = require("./native_picker_fields_fixtures").world

	verifyHarness:suite("native Picker option indicator and search rows", function()
		local case =
			Cases.harness(verifyHarness, "native_picker_fields::native Picker option indicator and search rows::")
		case("a searchable list's chosen row paints no wash and wears a check instead", function()
			local w = world({ label = "Track", query = Compose.cell("") }, "Touch")
			Nodes.fire(Nodes.as(find(w.screen, "Presentation"), "TextButton").Activated)
			local row = Nodes.as(find(assert(find(w.screen, "Choices")), "normal"), "TextButton")
			expect((row:HasTag("facet-selected"))):toBe(false)
			expect((row:HasTag("facet-choice-current"))):toBe(false)
			expect(Nodes.as(find(row, "TrailingIcon"), "ImageLabel").Visible):toBe(true)
			expect(
				Nodes.as(find(assert(find(assert(find(w.screen, "Choices")), "easy")), "TrailingIcon"), "ImageLabel").Visible
			):toBe(false)
			w.stop()
		end)

		case("an automatic picker lists its options as rows at ten feet, whatever the pointer", function()
			local five = table.clone(THREE)
			table.insert(five, { value = "expert", label = "Expert" })
			table.insert(five, { value = "master", label = "Master" })
			local near = world({ options = five }, "KeyboardAndMouse")
			near.engine.environment.poke(near.screen, "AbsoluteSize", near.engine.types.Vector2.new(300, 600))
			expect(find(near.screen, "Trigger") ~= nil):toBe(true)
			near.stop()
			local far = world({ options = five }, "KeyboardAndMouse", true)
			expect((find(far.screen, "Trigger"))):toBeNil()
			expect(find(far.screen, "master") ~= nil):toBe(true)
			far.stop()
		end)
		case("a navigation link opens its list in a panel attached to the control, without dimming the page", function()
			local w = world({ label = "Track", style = "navigationLink" })
			w.engine.environment.poke(w.screen, "AbsoluteSize", w.engine.types.Vector2.new(800, 600))
			local trigger = Nodes.as(find(w.screen, "P"), "TextButton")
			w.engine.environment.poke(trigger, "AbsolutePosition", w.engine.types.Vector2.new(100, 100))
			w.engine.environment.poke(trigger, "AbsoluteSize", w.engine.types.Vector2.new(300, 44))
			Nodes.fire(trigger.Activated)
			local modal = Nodes.as(find(w.screen, "PopoverModal"), "Frame")
			expect(modal ~= nil):toBe(true)
			local backdrop = Nodes.as(find(modal, "Scrim"), "ScrollingFrame")
			expect(backdrop.BackgroundTransparency):toBe(1)
			expect((backdrop:HasTag("facet-scrim"))):toBe(false)
			local panel = Nodes.as(find(modal, "Panel"), "Frame")
			expect((panel:HasTag("facet-panel"))):toBe(true)
			w.engine.environment.poke(panel, "AbsoluteSize", w.engine.types.Vector2.new(344, 200))
			local left = panel.Position.X.Offset - panel.AnchorPoint.X * 344
			local top = panel.Position.Y.Offset - panel.AnchorPoint.Y * 200
			expect(math.abs(left + 344 - 400) < 1):toBe(true)
			expect(top > 144):toBe(true)
			expect(find(panel, "PickerSearch") ~= nil):toBe(true)
			expect(find(modal, "Tail") ~= nil):toBe(true)
			Nodes.fire(Nodes.as(find(assert(find(panel, "Choices")), "hard"), "TextButton").Activated)
			expect((w.selected:peek())):toBe("hard")
			expect((find(w.screen, "PopoverModal"))):toBeNil()
			w.stop()
		end)

		case("normalizes options that supply id without value", function()
			local rawOptions = {
				{ id = "all", label = "All" },
				{ id = "motors", label = "Motors" },
			}
			local w = world({ options = rawOptions, style = "segmented" })
			w.selected:set("all")
			Nodes.fire(Nodes.as(find(w.screen, "motors"), "TextButton").Activated)
			expect((w.selected:peek())):toBe("motors")
			w.stop()
		end)
	end)
end
