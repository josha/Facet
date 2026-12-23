--!strict
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)

	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2

	type Screen = { read screen: () -> Instance }
	local function scenario<G>(definition: { read build: (ExampleContext) -> G & Screen }, options: ControlOptions?)
		local build, built = Nodes.capture(definition.build)
		local w = overlay.new(function(UI: FacetControls, Host: RobloxHost, engine, _, runtime)
			local ctx =
				Nodes.context { UI = UI, Host = Host, Compose = Compose, types = engine.types, runtime = runtime }
			return build(ctx).screen()
		end, options)
		return w, built()
	end

	verifyHarness:suite("native gallery: the Overlays tab", function()
		verifyHarness:case("opens the about and source popovers from its steps, shows the rich tour, and resets", {
			id = "native_overlays_gallery::native gallery: the Overlays tab::opens the about and source popovers from its steps, shows the rich tour, and resets",
			run = function()
				local w, built = scenario(require("../examples/gallery/scenarios/overlays"), { motionLevel = "none" })
				Verify.expect(w.get("Header", "Frame") ~= nil and w.get("Search", "TextBox") ~= nil):toBe(true)
				built.steps.openAbout()
				Verify.expect(w.get("AboutModal", "Frame") ~= nil):toBe(true)
				Verify.expect(Nodes.as(Nodes.find(w.get("AboutModal", "Frame"), "Body"), "ScrollingFrame").ClassName)
					:toBe("ScrollingFrame")
				Nodes.fire(Nodes.as(w.find("ModalBack"), "InputAction").Pressed)
				Verify.expect(built.report().about):toBe(false)
				Verify.expect(built.report().status):toBe("Last: about closed (cancel)")
				built.steps.openSource()
				Verify.expect(w.find("SourceModal") ~= nil):toBe(true)
				w.engine.environment.poke(
					Nodes.as(w.find("SourceRow"), "TextLabel"),
					"AbsolutePosition",
					Vector2.new(16, 300)
				)
				w.engine.environment.poke(
					Nodes.as(w.find("SourceRow"), "TextLabel"),
					"AbsoluteSize",
					Vector2.new(400, 20)
				)
				w.engine.environment.poke(Nodes.as(w.find("Panel"), "Frame"), "AbsoluteSize", Vector2.new(200, 60))
				Verify.expect(Nodes.as(w.find("Tail"), "Frame").Visible):toBe(true)
				Nodes.fire(
					Nodes.as(w.find("DismissTarget"), "TextButton").Activated,
					{ Position = Vector2.new(790, 590) }
				)
				Verify.expect(built.report().source):toBe(false)
				built.steps.tour()
				local plate = w.find("CalloutPanel")
				Verify.expect(Nodes.as(Nodes.find(plate, "Steps"), "TextLabel").Text):toBe("1 of 3")
				Nodes.fire(Nodes.as(Nodes.find(plate, "Go"), "TextButton").Activated)
				Verify.expect(built.report().step):toBe(2)
				Verify.expect(Nodes.as(Nodes.find(w.find("CalloutPanel"), "Steps"), "TextLabel").Text):toBe("2 of 3")
				Nodes.fire(Nodes.as(Nodes.find(w.find("CalloutPanel"), "Later"), "TextButton").Activated)
				Verify.expect((w.find("CalloutPanel"))):toBeNil()
				built.steps.openDialog()
				Verify.expect(w.find("DialogModal") ~= nil):toBe(true)
				Verify.expect(w.find("Hero") ~= nil):toBe(true)
				Nodes.fire(Nodes.as(Nodes.find(w.find("Actions"), "Stay"), "TextButton").Activated)
				Verify.expect(built.report().dialog):toBe(false)
				built.steps.reset()
				Verify.expect(built.report().status):toBe("Last: nothing yet")
				Verify.expect(built.report().step):toBe(1)
				built.steps.tour()
				Verify.expect(Nodes.as(Nodes.find(w.find("CalloutPanel"), "Steps"), "TextLabel").Text):toBe("1 of 3")
				w.stop()
			end,
		})

		verifyHarness:case("the locked popover and the terms dialog refuse their close until the screen allows it", {
			id = "native_overlays_gallery::native gallery: the Overlays tab::the locked popover and the terms dialog refuse their close until the screen allows it",
			run = function()
				local w, built = scenario(require("../examples/gallery/scenarios/overlays"), { motionLevel = "none" })
				Nodes.fire(w.get("LockedButton", "TextButton").Activated)
				Verify.expect(built.report().locked):toBe(true)
				Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
				Verify.expect(built.report().locked):toBe(true)
				Verify.expect(built.report().status):toBe("Last: close refused")
				Nodes.fire(w.get("Allow", "TextButton").Activated)
				Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
				Verify.expect(built.report().locked):toBe(false)
				Nodes.fire(w.get("TermsButton", "TextButton").Activated)
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect(built.report().terms):toBe(true)
				Nodes.fire(w.get("Read", "TextButton").Activated)
				Nodes.fire(w.get("Close", "TextButton").Activated)
				Verify.expect(built.report().terms):toBe(false)
				Verify.expect(built.report().status):toBe("Last: terms closed (close)")
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("native gallery: the Status tab notices and toasts", function()
		verifyHarness:case("the banner pins to the tab's top and its content moves out of the way, then back", {
			id = "native_overlays_gallery::native gallery: the Status tab notices and toasts::the banner pins to the tab's top and its content moves out of the way, then back",
			run = function()
				local w, built =
					scenario(require("../examples/gallery/scenarios/status_family"), { motionLevel = "none" })
				local frame = w.get("StatusFamily", "Frame")
				local padding = assert(frame:FindFirstChildWhichIsA("UIPadding"))
				Verify.expect(padding.PaddingTop.Offset):toBe(16)
				built.notices.banner:set(true)
				local banner = w.get("Offline", "Frame")
				Verify.expect((banner:IsDescendantOf(frame))):toBe(false)
				w.engine.environment.poke(banner, "AbsolutePosition", Vector2.new(0, 0))
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 48))
				Verify.expect(padding.PaddingTop.Offset):toBe(16 + 48)
				built.notices.banner:set(false)
				Verify.expect(padding.PaddingTop.Offset):toBe(16)
				w.stop()
			end,
		})

		verifyHarness:case(
			"the showcase buttons present through one schedule; a burst is capped, never dropped silently",
			{
				id = "native_overlays_gallery::native gallery: the Status tab notices and toasts::the showcase buttons present through one schedule; a burst is capped, never dropped silently",
				run = function()
					local w, built =
						scenario(require("../examples/gallery/scenarios/status_family"), { motionLevel = "none" })
					Nodes.fire(w.get("SnackMessage", "TextButton").Activated)
					Verify.expect(#w.all("ToastRow", "GuiObject")):toBe(1)
					Verify.expect(Nodes.as(Nodes.find(w.find("ToastRow"), "Message"), "TextLabel").Text)
						:toBe("Saved to your garage.")
					Nodes.fire(Nodes.as(w.find("SnackAction"), "TextButton").Activated)
					Verify.expect(#w.all("Snack", "GuiObject")):toBe(1)
					Nodes.fire(Nodes.as(w.find("SnackBurst"), "TextButton").Activated)
					Verify.expect((built.notices.last:peek())):toBe("Last: toast capacity")
					Verify.expect(#w.all("ToastRow", "GuiObject")):toBe(3)
					w.advance(4.2, 42)
					Verify.expect((built.notices.last:peek())):toBe("Last: toast timeout")
					built.steps.reset()
					Verify.expect(#w.all("Snack", "GuiObject")):toBe(0)
					Verify.expect(#w.all("ToastRow", "GuiObject")):toBe(0)
					w.stop()
				end,
			}
		)
	end)
end
