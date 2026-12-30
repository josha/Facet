--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local release = require("../src/ui/sheet_release")
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = require("./native_sheet_parts_fixtures").expect
	local mount = require("./native_sheet_parts_fixtures").mount
	local sheetInsets = require("./native_sheet_parts_fixtures").sheetInsets
	local dragMove = require("./native_sheet_parts_fixtures").dragMove
	local function suite(title: string, body: (c: (name: string, run: (Verify.Context) -> (), id: string?) -> ()) -> ())
		local prefix = `native_sheet_parts::{title}::`
		verifyHarness:suite(title, function()
			body(function(name: string, run: (Verify.Context) -> (), id: string?)
				if id == "" then
					verifyHarness:case(name, run)
				else
					verifyHarness:case(name, { id = id or (prefix .. name), run = run })
				end
			end)
		end)
	end

	suite("native Sheet: placement, width, title and close", function(c)
		require("./native_sheet_parts_dismissal")(verifyHarness, c)
		require("./native_sheet_parts_pinned_layout")(verifyHarness, c)
	end)

	suite("native Sheet: parts", function(c)
		require("./native_sheet_parts_title")(verifyHarness, c)
		require("./native_sheet_parts_preparation")(verifyHarness, c)
	end)

	suite("native Sheet: gestures", function(c)
		local function flick(w: overlay.World, steps: { { number } }, finish: boolean?): UIDragDetector
			local drag, y = w.get("UIDragDetector", "UIDragDetector"), 0
			Nodes.fire(drag.DragStart, V2.new(0, y))
			for _, step in steps do
				w.tick(step[2])
				y += step[1]
				Nodes.fire(drag.DragContinue, V2.new(0, y))
			end
			if finish ~= false then
				Nodes.fire(drag.DragEnd)
			end
			return drag
		end

		c("a fast flick projects past the nearest detent; a slow drag does not", function()
			local w = mount(nil, { motionLevel = "none" })
			flick(w, { { -40, 0.01 }, { -40, 0.01 } })
			expect(380 + 4000 * release.PROJECTION_S > 570):toBe(true)
			expect(w.detent:peek()):toBe("large")
			w.stop()
			local slow = mount(nil, { motionLevel = "none" })
			flick(slow, { { -40, 0.5 }, { -40, 0.5 } })
			expect(slow.detent:peek()):toBe("medium")
			slow.stop()
		end)

		c("a hold after motion does not fling", function()
			local w = mount(nil, { motionLevel = "none" })
			local drag = flick(w, { { -80, 0.01 } }, false)
			w.tick(0.6)
			Nodes.fire(drag.DragEnd)
			expect(w.detent:peek()):toBe("medium")
			w.stop()
		end)

		c("an unrelated input change carries the drag", function()
			local w = mount(nil, { motionLevel = "none" })
			flick(w, { { -150, 0.1 } }, false)
			w.prefer(w.Enum.PreferredInput.Gamepad)
			expect(w.panel().Size.Y.Offset):toBe(450)
			w.stop()
		end)

		c("an external detent change during a drag wins and drops the stale session", function()
			local w = mount(nil, { motionLevel = "none" })
			local drag = flick(w, { { -100, 0.1 } }, false)
			w.detent:set("large")
			expect(w.panel().Size.Y.Offset):toBe(570)
			Nodes.fire(drag.DragContinue, V2.new(0, -400))
			Nodes.fire(drag.DragEnd)
			expect(w.detent:peek()):toBe("large")
			expect(w.panel().Size.Y.Offset):toBe(570)
			w.stop()
		end)

		c("the panel's native detector acquires only past the pointer slop", function()
			local w = mount(nil, { motionLevel = "none" })
			local panel, detector = w.panel(), w.get("PanelDrag", "UIDragDetector")
			expect(detector.Parent):toBe(panel)
			Nodes.fire(detector.DragStart, V2.new(400, 300))
			w.tick(0.05)
			Nodes.fire(detector.DragContinue, V2.new(400, 296))
			expect(panel.Size.Y.Offset):toBe(300)
			w.tick(0.5)
			Nodes.fire(detector.DragContinue, V2.new(400, 50))
			expect(panel.Size.Y.Offset):toBe(300 + 250 - 6)
			w.tick(0.5)
			Nodes.fire(detector.DragEnd)
			expect(w.detent:peek()):toBe("large")
			w.prefer(w.Enum.PreferredInput.Touch)
			Nodes.fire(detector.DragStart, V2.new(400, 300))
			Nodes.fire(detector.DragContinue, V2.new(400, 310))
			expect(panel.Size.Y.Offset):toBe(570)
			Nodes.fire(detector.DragEnd)
			w.stop()
		end)

		c("a drag on the panel drives the sheet; a second stream cannot take it over", function()
			local w = mount(nil, { motionLevel = "none" })
			local detector, grip = w.get("PanelDrag", "UIDragDetector"), w.get("UIDragDetector", "UIDragDetector")
			Nodes.fire(detector.DragStart, V2.new(400, 300))
			w.tick(0.3)
			Nodes.fire(detector.DragContinue, V2.new(400, 100))
			local height = w.panel().Size.Y.Offset
			expect(height):toBe(300 + 200 - 6)
			dragMove(w, grip, 0, 0, 0, 300)
			expect(w.panel().Size.Y.Offset):toBe(height)
			expect(w.shown:peek()):toBe(true)
			w.tick(0.3)
			Nodes.fire(detector.DragEnd)
			expect(w.detent:peek()):toBe("large")
			w.stop()
			local touch = mount(nil, { motionLevel = "none" })
			touch.prefer(touch.Enum.PreferredInput.Touch)
			local panelDrag = touch.get("PanelDrag", "UIDragDetector")
			Nodes.fire(panelDrag.DragStart, V2.new(400, 300))
			Nodes.fire(panelDrag.DragContinue, V2.new(400, 290))
			expect(touch.panel().Size.Y.Offset):toBe(300)
			Nodes.fire(panelDrag.DragContinue, V2.new(400, 100))
			expect(touch.panel().Size.Y.Offset):toBe(300 + 200 - 14)
			Nodes.fire(panelDrag.DragEnd)
			expect(panelDrag.Enabled):toBe(true)
			touch.prefer(touch.Enum.PreferredInput.Gamepad)
			expect(panelDrag.Enabled):toBe(false)
			touch.stop()
		end)

		c(
			"default scrollPolicy never hands a body pan to the sheet; atLargestDetent yields below the tallest",
			function()
				local w = mount(nil, { motionLevel = "none" })
				expect(w.body().ScrollingEnabled):toBe(true)
				w.stop()
				local policy = mount({ scrollPolicy = "atLargestDetent" }, { motionLevel = "none" })
				local body = policy.body()
				expect(body.ScrollingEnabled):toBe(false)
				expect(body.Active):toBe(false)
				policy.detent:set("large")
				expect(body.ScrollingEnabled):toBe(true)
				expect(body.Active):toBe(true)
				policy.stop()
			end
		)

		c("resistance holds a dismissal-disabled sheet near its lowest detent", function()
			local w = mount({ interactiveDismissDisabled = true }, { motionLevel = "none" })
			local drag, panel = flick(w, { { 400, 0.5 } }, false), w.panel()
			expect(panel.Size.Y.Offset):toBe(300)
			expect(panel.Position.Y.Offset > 0 and panel.Position.Y.Offset <= 44):toBe(true)
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(true)
			expect(panel.Size.Y.Offset):toBe(300)
			expect(panel.Position.Y.Offset):toBe(0)
			w.stop()
		end)

		c("a flick hands its speed to the settle and bounces under 2 percent; reduced motion snaps", function()
			local w = mount()
			flick(w, { { -40, 0.01 }, { -40, 0.01 } })
			expect(w.detent:peek()):toBe("large")
			expect(w.panel().Size.Y.Offset):toBe(380)
			w.advance(1 / 60)
			local early = w.panel().Size.Y.Offset
			expect(`early {early}: {early > 380 + 40 and early < 570}`):toBe(`early {early}: true`)
			local peak = 0
			for _ = 1, 60 do
				w.advance(1 / 60)
				peak = math.max(peak, w.panel().Size.Y.Offset)
			end
			expect(peak > 570 and peak <= 570 * 1.02 + 1):toBe(true)
			w.advance(1, 30)
			expect(w.panel().Size.Y.Offset):toBeCloseTo(570, 0.5)
			w.stop()
			local snap = mount(nil, { motionLevel = "none" })
			flick(snap, { { -40, 0.01 }, { -40, 0.01 } })
			expect(snap.panel().Size.Y.Offset):toBe(570)
			snap.stop()
		end)

		c("disposal mid-drag releases the session and returns to baseline", function()
			local mounted = Compose.cell(false)
			local w = overlay.new(function(UI, Host)
				return Host.Frame {
					Compose.show(mounted, function()
						return UI.Sheet "Sheet" {
							isPresented = Compose.cell(true),
							detent = Compose.cell("medium"),
							title = "T",
							content = function(): Instance
								return Host.TextLabel "Body" { Text = "Body" }
							end,
						}
					end),
				}
			end, { motionLevel = "none" })
			local baseline = w.engine.census()
			mounted:set(true)
			flick(w, { { -100, 0.1 } }, false)
			Nodes.fire(w.get("PanelDrag", "UIDragDetector").DragStart, V2.new(0, 0))
			mounted:set(false)
			expect(w.find("SheetPanel")):toBeNil()
			local after = w.engine.census()
			expect(after.live):toBe(baseline.live)
			expect(after.connections):toBe(baseline.connections)
			w.stop()
		end)
	end)

	suite("native Sheet: the grabber is the close and resize control", function(c)
		c("a docked sheet uses its grabber without a duplicate Close", function()
			local w = mount()
			expect(w.close().Visible):toBe(false)
			local grabber = w.grabber()
			expect(grabber.Selectable):toBe(true)
			expect(grabber:GetAttribute("AccessibleLabel")):toBe("Resize: Medium")
			Nodes.fire(grabber.Activated)
			expect(w.detent:peek()):toBe("large")
			expect(grabber:GetAttribute("AccessibleLabel")):toBe("Close sheet")
			Nodes.fire(grabber.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
			local single = mount({ detents = typed<<{ SheetDetent }>>({ "medium" }) })
			local only = single.grabber()
			expect(only.Selectable):toBe(true)
			expect(only:GetAttribute("AccessibleLabel")):toBe("Close sheet")
			Nodes.fire(only.Activated)
			expect(single.shown:peek()):toBe(false)
			single.stop()
		end, "native_sheet_parts::docked-single-dismissal")

		c("an automatic sheet moves to the centre of a ten-foot screen and docks at the bottom nearby", function()
			local shown = Compose.cell(false)
			local w = mount(nil, { shown = shown })
			w.poke(w.gui, "ViewportDisplaySize", w.Enum.DisplaySize.Large)
			w.poke(w.input, "MouseEnabled", false)
			w.poke(w.input, "TouchEnabled", false)
			shown:set(true)
			local grabber = w.grabber()
			expect(w.panel():GetAttribute("FacetPlacement")):toBe("center")
			expect(grabber.Visible or grabber.Selectable):toBe(false)
			expect(w.close().Visible):toBe(true)
			expect(assert(grabber:FindFirstChildWhichIsA("UIDragDetector")).Enabled):toBe(false)
			local centeredInsets = sheetInsets(w)
			expect(centeredInsets.top):toBe(centeredInsets.bottom)
			w.poke(w.input, "MouseEnabled", true)
			expect(w.panel():GetAttribute("FacetPlacement")):toBe("bottom")
			expect(grabber.Visible and grabber.Selectable):toBe(true)
			expect(w.close().Visible):toBe(false)
			w.stop()
		end)

		c(
			"a press-drag that starts on the grabber pill drags the sheet, shows grab cursors and is not also a tap",
			function()
				local w = mount(nil, { motionLevel = "none" })
				local grabber = w.grabber()
				local drag = assert(grabber:FindFirstChildWhichIsA("UIDragDetector"))
				expect(drag ~= nil):toBe(true)
				expect(drag.CursorIcon):toBe("rbxasset://SystemCursors/SizeNS")
				expect(drag.ActivatedCursorIcon):toBe("rbxasset://SystemCursors/ClosedHand")
				dragMove(w, drag, 0, 0, 0, 30)
				Nodes.fire(grabber.Activated)
				expect(w.detent:peek()):toBe("medium")
				expect(w.shown:peek()):toBe(true)
				w.tick(0.5)
				dragMove(w, drag, 0, 0, 0, 500)
				expect(w.shown:peek()):toBe(false)
				w.stop()
			end
		)

		c("a hidden grabber gets an icon-only Close in the header's trailing corner", function()
			local w = mount({ dragIndicator = "hidden" })
			local close = w.close()
			expect(assert(close.Parent).Name):toBe("Header")
			expect(close:GetAttribute("label")):toBe("Close")
			expect(close.Text):toBe("")
			expect(close.Size.X.Offset >= 44 and close.Size.Y.Offset >= 44):toBe(true)
			expect(close.LayoutOrder > w.get("Title", "TextLabel").LayoutOrder):toBe(true)
			Nodes.fire(close.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
			local opted = mount({ closeButton = true })
			expect(opted.close():GetAttribute("label")):toBe("Close")
			expect(opted.close().Text):toBe("")
			opted.stop()
		end)
	end)

	require("./native_sheet_parts_grabber")(verifyHarness)

	require("./native_sheet_parts_theme")(verifyHarness)
end
