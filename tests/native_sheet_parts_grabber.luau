--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local overlay = require("./lib/overlay_world")
	local themes = require("./native_sheet_parts_fixtures").themes
	local fantasy = assert((require("../examples/themes/fantasy_ornate").build(themes)))
	local parchment = assert((require("../examples/themes/fantasy_parchment").build(themes)))
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = require("./native_sheet_parts_fixtures").expect
	local noop = require("./native_sheet_parts_fixtures").noop
	type MountOptions = {
		read detent: string?,
		read shown: Compose.Value<boolean>?,
		read room: Vector2?,
		read unsettled: boolean?,
		read motionLevel: ("normal" | "limited" | "none")?,
		read theme: Facet.Input<Facet.ReadOnlyThemePackage>?,
		read environment: typeof(require("@repo/tools/typecheck/aliases").ControlOptions.environment),
	}
	type Mounted = overlay.World & {
		detent: Compose.Value<string>,
		shown: Compose.Value<boolean>,
		builds: () -> number,
		poke: (node: Instance, key: string, value: unknown) -> (),
		panel: () -> Frame,
		grabber: () -> TextButton,
		close: () -> TextButton,
		room: () -> ScrollingFrame,
		body: () -> ScrollingFrame,
		press: (name: string, root: Instance?) -> (),
		selected: () -> string,
		prefer: (kind: Enum.PreferredInput) -> (),
		kb: (height: number, visible: boolean, width: number?) -> (),
	}
	local built = require("./native_sheet_parts_fixtures").built
	local act = require("./native_sheet_parts_fixtures").act
	local mount = require("./native_sheet_parts_fixtures").mount
	local sheetInsets = require("./native_sheet_parts_fixtures").sheetInsets
	local insetSides = require("./native_sheet_parts_fixtures").insetSides
	local sides = require("./native_sheet_parts_fixtures").sides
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

	suite("native Sheet: the grabber sits on the edge the sheet came from", function(c)
		local WIDE: MountOptions = { room = V2.new(1200, 800), motionLevel = "none" }
		local function grip(w: Mounted)
			local handle, part = w.grabber(), w.get("DragHandle", "Frame")
			expect(part.ClassName):toBe("Frame")
			expect(part.Selectable):toBe(false)
			return handle, part, sheetInsets(w)
		end

		c("explicit Close replaces the grabber without a hidden selection link", function()
			local w = mount({ closeButton = true }, WIDE)
			local grabber, close = w.grabber(), w.close()
			expect(grabber.Visible or grabber.Selectable):toBe(false)
			expect(close.NextSelectionUp == grabber or close.NextSelectionLeft == grabber):toBe(false)
			Nodes.fire(close.Activated)
			expect(w.shown:peek()):toBe(false)
			w.stop()
		end, "native_sheet_parts::explicit-close-replaces-grabber")

		c("links the visible dismissal control directly to content in every placement", function()
			local placements: { { [string]: unknown } } = {
				{},
				{ placement = "side", edge = "left" },
				{ placement = "side", edge = "right" },
				{ placement = "center" },
				{ dragIndicator = "hidden" },
				{ header = false, hero = { image = "rbxassetid://1", height = 100, sticky = true } },
			}
			for _, extra in placements do
				extra.content = built(function(UI)
					return UI.VStack { UI.Button "First" { label = "First" }, UI.Button "Second" { label = "Second" } }
				end)
				local w = mount(extra, WIDE)
				local grabber, close, first, panel = w.grabber(), w.close(), w.get("First", "TextButton"), w.panel()
				local command = if grabber.Visible then grabber else close
				expect(close.Visible ~= grabber.Visible):toBe(true)
				expect(command.Selectable):toBe(true)
				expect(command.NextSelectionDown):toBe(first)
				expect(first.NextSelectionUp):toBe(command)
				expect(command.SelectionOrder < first.SelectionOrder):toBe(true)
				expect(command:IsDescendantOf(panel)):toBe(true)
				local modal = Nodes.as(panel.Parent, "Frame")
				expect(modal.SelectionGroup):toBe(true)
				for _, direction in { "Up", "Down", "Left", "Right" } do
					expect(Nodes.selectionBehavior(modal)[direction]):toBe(w.Enum.SelectionBehavior.Stop)
				end
				Nodes.fire(command.Activated, { UserInputType = w.Enum.UserInputType.MouseButton1 })
				expect(w.shown:peek()):toBe(false)
				w.stop()
			end
		end, "native_sheet_parts::visible-dismissal-selection")

		c("the grip and content share an unpadded presentation group", function()
			for _, extra in typed<<{ {} }>>({ {}, { placement = "side" } }) do
				local w = mount(extra, { room = WIDE.room, motionLevel = "none", theme = fantasy })
				local panel = w.panel()
				local group = Nodes.as(panel:FindFirstChild("Fade"), "CanvasGroup")
				expect(group.ClassName):toBe("CanvasGroup")
				expect(w.grabber().Parent):toBe(group)
				expect(group:FindFirstChildWhichIsA("UIListLayout")):toBeNil()
				expect(group:FindFirstChildWhichIsA("UIPadding")):toBeNil()
				expect(panel:FindFirstChildWhichIsA("UIListLayout")):toBeNil()
				local inset = assert(panel:FindFirstChildWhichIsA("UIPadding"))
				expect(inset.PaddingLeft.Offset == 0 and inset.PaddingTop.Offset == 0):toBe(true)
				expect(w.room().Parent):toBe(group)
				w.stop()
			end
		end)

		c("a bottom sheet has a horizontal bar at the top and reserves the top", function()
			local w = mount(nil, WIDE)
			local handle, pill, padding = grip(w)
			local D2 = w.engine.types.UDim2
			expect(handle.Size):toBe(D2.fromOffset(88, 44))
			expect(handle.Position):toBe(D2.new(0.5, 0, 0, 10))
			expect(handle.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(pill.Size):toBe(D2.fromOffset(36, 5))
			expect(handle:IsDescendantOf(w.room())):toBe(false)
			expect(padding.top):toBe(40)
			expect(padding.left):toBe(padding.right)
			w.stop()
		end)

		c("a sheet from the right has a vertical bar on its left edge and reserves the left", function()
			local w = mount({ placement = "side" }, WIDE)
			local handle, pill, padding = grip(w)
			local D2 = w.engine.types.UDim2
			expect(handle.Size):toBe(D2.fromOffset(44, 88))
			expect(handle.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(handle.Position):toBe(D2.new(0, 10, 0.5, 0))
			expect(pill.Size):toBe(D2.fromOffset(5, 36))
			expect(padding.left - 28):toBe(padding.right)
			expect(padding.top):toBe(12)
			expect(padding.right):toBe(16)
			w.stop()
			local left = mount({ placement = "side", edge = "left" }, WIDE)
			local leftHandle, _, leftPadding = grip(left)
			expect(leftHandle.AnchorPoint):toBe(V2.new(0.5, 0.5))
			expect(leftHandle.Position):toBe(left.engine.types.UDim2.new(1, -10, 0.5, 0))
			expect(leftPadding.right):toBe(44)
			expect(leftPadding.left):toBe(16)
			left.stop()
		end)

		c("a hidden grabber reserves no side", function()
			local w = mount({ dragIndicator = "hidden", placement = "side" }, WIDE)
			local handle, _, padding = grip(w)
			expect(handle.Visible):toBe(false)
			expect(padding.left):toBe(16)
			expect(padding.top):toBe(12)
			w.stop()
		end)

		c("dragging a side grabber toward its edge dismisses; a short pull springs back", function()
			local w = mount({ placement = "side" }, { room = V2.new(1200, 800) })
			w.advance(0.5, 10)
			local panel, drag = w.panel(), w.get("UIDragDetector", "UIDragDetector")
			expect(drag.DragAxis):toBe(V2.new(1, 0))
			Nodes.fire(drag.DragStart, V2.new(100, 300))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(130, 300))
			expect(panel.Position.X.Offset):toBe(30)
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(true)
			w.advance(0.5, 10)
			expect(panel.Position.X.Offset):toBe(0)
			Nodes.fire(drag.DragStart, V2.new(100, 300))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(400, 300))
			expect(panel.Position.X.Offset):toBe(300)
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(false)
			w.advance(0.05, 1)
			expect(panel.Position.X.Offset >= 300):toBe(true)
			w.stop()
		end)
	end)

	suite("native Sheet: the whole sheet moves as one unit", function(c)
		c("a drag below the lowest detent moves the whole sheet down; dismissal continues from there", function()
			local w = mount({ actions = { act("Apply") } })
			w.advance(0.5, 10)
			local panel, drag = w.panel(), w.get("UIDragDetector", "UIDragDetector")
			local rest = panel.Size.Y.Offset
			expect(rest):toBe(300)
			Nodes.fire(drag.DragStart, V2.new(0, 0))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(0, 100))
			expect(panel.Size.Y.Offset):toBe(rest)
			expect(panel.Position.Y.Offset):toBe(100)
			expect(w.get("Actions", "Frame"):IsDescendantOf(panel)):toBe(true)
			Nodes.fire(drag.DragContinue, V2.new(0, 250))
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(false)
			expect(panel.Position.Y.Offset):toBe(250)
			w.advance(0.02, 1)
			expect(panel.Size.Y.Offset):toBe(rest)
			expect(panel.Position.Y.Offset >= 250):toBe(true)
			w.stop()
		end)
	end)

	suite("native Sheet: a bottom sheet's plate reaches the glass", function(c)
		type Bands = { width: number, height: number, top: number, left: number, bottom: number, right: number }
		type GlassSpec = {
			width: string?,
			placement: string?,
			motionLevel: ("normal" | "limited" | "none")?,
			unsettled: boolean?,
		}
		local PORTRAIT: Bands = { width = 390, height = 844, top = 106, left = 0, bottom = 34, right = 0 }
		local LANDSCAPE: Bands = { width = 844, height = 390, top = 58, left = 47, bottom = 21, right = 47 }
		local RADIUS = 12

		local function glassSheet(bands: Bands, spec: GlassSpec): Mounted
			local safe = V2.new(bands.width - bands.left - bands.right, bands.height - bands.top - bands.bottom)
			local w = mount(
				{ width = spec.width, placement = spec.placement },
				{ shown = Compose.cell(false), motionLevel = spec.motionLevel, unsettled = spec.unsettled },
				{ size = safe }
			)
			local T = w.engine.types
			w.engine.environment.fakeOn(w.gui, "GetInsetArea", function(_self: unknown, inset: unknown): unknown
				if inset == T.Enum.ScreenInsets.None then
					return T.Rect.new(0, 0, bands.width, bands.height)
				end
				return T.Rect.new(bands.left, bands.top, bands.width - bands.right, bands.height - bands.bottom)
			end)
			w.poke(w.gui, "TopbarInset", T.Rect.new(0, 0, bands.width, bands.top))
			w.screen.ScreenInsets = T.Enum.ScreenInsets.CoreUISafeInsets
			w.screen.ClipToDeviceSafeArea = true
			w.shown:set(true)
			w.poke(w.get("Modal", "Frame"), "AbsoluteSize", safe)
			if not spec.unsettled then
				w.advance(1 / 300, 2)
			end
			return w
		end

		local function box(node: GuiObject): { number }
			return { node.Position.X.Offset, node.Position.Y.Offset, node.Size.X.Offset, node.Size.Y.Offset }
		end

		c("the plate continues under the home indicator; the content keeps its safe place", function()
			local safe = V2.new(390, 704)
			local plain = mount(nil, { room = safe, motionLevel = "none" }, { size = safe })
			local room, grip = box(plain.room()), box(plain.grabber())
			expect(box(plain.panel())):toEqual({ 0, 0, 390, 352 })
			plain.stop()
			local w = glassSheet(PORTRAIT, { motionLevel = "none" })
			local band = 34 + RADIUS
			expect(box(w.panel())):toEqual({ 0, band, 390, 352 + band })
			expect(box(w.room())):toEqual(room)
			expect(box(w.grabber())):toEqual(grip)
			expect(w.panel():HasTag("facet-sheet")):toBe(true)
			w.kb(250, true, 390)
			expect(box(w.panel())):toEqual({ 0, -250, 390, 227 })
			w.kb(250, false, 390)
			expect(box(w.panel())):toEqual({ 0, band, 390, 352 + band })
			w.stop()
		end)

		c("the plate shares the device clipping lease with the scrim and returns it", function()
			local w = glassSheet(PORTRAIT, { motionLevel = "none" })
			local scrim = w.get("Scrim", "ScrollingFrame")
			expect(scrim.Position.Y.Offset):toBe(-106)
			expect(scrim.Size.Y.Offset):toBe(106 + 34)
			expect(w.screen.ClipToDeviceSafeArea):toBe(false)
			w.kb(250, true, 390)
			expect(w.panel().Position.Y.Offset):toBe(-250)
			expect(w.screen.ClipToDeviceSafeArea):toBe(false)
			w.kb(250, false, 390)
			w.shown:set(false)
			w.advance(0.5, 10)
			expect(w.find("SheetPanel")):toBeNil()
			expect(w.find("Scrim")):toBeNil()
			expect(w.screen.ClipToDeviceSafeArea):toBe(true)
			w.shown:set(true)
			w.size(w.get("Modal", "Frame"), 390, 704)
			w.advance(1 / 300, 2)
			expect(w.panel().Position.Y.Offset):toBe(34 + RADIUS)
			expect(w.screen.ClipToDeviceSafeArea):toBe(false)
			w.stop()
		end)

		c("a sheet as wide as the screen also reaches the side cutouts", function()
			for _, side in
				{
					{ left = 47, right = 47, past = 47 },
					{ left = 0, right = 48, past = 0 },
					{ left = 0, right = 47, past = 1 },
				}
			do
				local bands: Bands =
					{ width = 844, height = 390, top = 58, left = side.left, bottom = 21, right = side.right }
				local band = 21 + RADIUS
				local w = glassSheet(bands, { width = "wide", motionLevel = "none" })
				local panel, room = w.panel(), w.room()
				expect(panel.Size.X.Offset):toBe(844 - side.left + side.past)
				expect(panel.Position.X.Offset):toBe((side.right - side.past) / 2)
				expect(panel.Position.Y.Offset):toBe(band)
				expect(room.Position.X.Offset):toBe(16 + side.past)
				expect(room.Size.X.Offset):toBe(-32 - side.past - side.right)
				expect(w.grabber().Position.X.Offset):toBe((side.past - side.right) / 2)
				w.stop()
				local narrow = glassSheet(bands, { motionLevel = "none" })
				local nb = box(narrow.panel())
				expect(nb[1]):toBe(0)
				expect(nb[2]):toBe(band)
				expect(nb[3]):toBe(560)
				expect(box(narrow.room())[1]):toBe(16)
				narrow.stop()
			end
		end)

		c("side and center sheets keep their plate at the safe area", function()
			local safe = V2.new(750, 311)
			for _, placement in { "side", "center" } do
				local plain = mount({ placement = placement }, { room = safe, motionLevel = "none" }, { size = safe })
				local panel, room = box(plain.panel()), box(plain.room())
				plain.stop()
				local w = glassSheet(LANDSCAPE, { placement = placement, motionLevel = "none" })
				expect(box(w.panel())):toEqual(panel)
				expect(box(w.room())):toEqual(room)
				expect(w.screen.ClipToDeviceSafeArea):toBe(false)
				w.shown:set(false)
				w.advance(0.5, 10)
				expect(w.screen.ClipToDeviceSafeArea):toBe(true)
				w.stop()
			end
		end)

		c("the plate moves with the panel past the glass and through a drag", function()
			local w = glassSheet(PORTRAIT, { unsettled = true })
			local panel, band = w.panel(), 34 + RADIUS
			expect(panel.Size.Y.Offset):toBe(352 + band)
			expect(panel.Position.Y.Offset - panel.Size.Y.Offset):toBe(band)
			w.advance(1 / 300, 2)
			w.advance(0.5, 10)
			expect(box(panel)):toEqual({ 0, band, 390, 352 + band })
			local drag = w.get("UIDragDetector", "UIDragDetector")
			Nodes.fire(drag.DragStart, V2.new(0, 0))
			w.tick(0.5)
			Nodes.fire(drag.DragContinue, V2.new(0, 100))
			expect(box(panel)):toEqual({ 0, 100 + band, 390, 352 + band })
			Nodes.fire(drag.DragContinue, V2.new(0, 250))
			w.tick(0.5)
			Nodes.fire(drag.DragEnd)
			expect(w.shown:peek()):toBe(false)
			w.advance(0.02, 1)
			expect(panel.Size.Y.Offset):toBe(352 + band)
			expect(panel.Position.Y.Offset >= 250 + band):toBe(true)
			w.advance(1, 20)
			expect(w.find("SheetPanel")):toBeNil()
			expect(w.screen.ClipToDeviceSafeArea):toBe(true)
			w.stop()
		end)
	end)

	suite("native panels: a skinned panel keeps its content inside the art carve", function(c)
		c("a skinned Sheet insets header, body and actions by the carve; the grabber sits inside it", function()
			local w = mount({ actions = { act("Apply") } }, { theme = fantasy })
			expect(insetSides(w)):toBe("70 46 42 46")
			local bar = w.grabber().Position.Y.Offset
			expect(bar - 10 >= 30 and bar + 10 <= 58):toBe(true)
			expect(w.grabber():GetAttribute("FacetFocusPart")):toBe("DragHandle")
			w.stop()
			local side = mount({ placement = "side" }, { theme = fantasy, room = V2.new(1200, 800) })
			expect(insetSides(side)):toBe("42 46 42 74")
			local x = side.grabber().Position.X.Offset
			expect(x - 10 >= 30 and x + 10 <= 58):toBe(true)
			side.stop()
		end)

		c("keeps Sheet spacing inside a live theme carve even without body padding", function()
			local theme = Compose.cell(fantasy)
			local w = mount({ contentInset = "none", dragIndicator = "hidden" }, { theme = theme })
			expect(insetSides(w)):toBe("42 46 42 46")
			theme:set(parchment)
			expect(insetSides(w)):toBe("30 34 30 34")
			theme:set(assert((themes.define(themes.neutralPackage()))))
			expect(insetSides(w)):toBe("12 16 12 16")
			w.stop()
		end)

		c("stacks Sheet actions when the theme frame leaves too little width", function()
			local w = mount({
				actionLayout = "row",
				actions = { act("Cancel"), act("Apply") },
			}, { theme = parchment, room = V2.new(390, 640) })
			w.poke(w.get("Cancel", "TextButton"), "TextBounds", V2.new(150, 20))
			w.poke(w.get("Apply", "TextButton"), "TextBounds", V2.new(150, 20))
			expect(assert(w.get("Actions", "Frame"):FindFirstChildWhichIsA("UIListLayout")).FillDirection):toBe(
				w.Enum.FillDirection.Vertical
			)
			w.stop()
		end)

		c("a wrapping Sheet title takes its height at the width it gets, so it never runs into the body", function()
			local w = mount({ closeButton = true })
			local title = w.get("Title", "TextLabel")
			expect(title.TextWrapped):toBe(true)
			expect(title.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			expect(title.Size.X.Scale):toBe(1)
			w.stop()
		end)

		c("a skinned Dialog and Popover inset by the carve and follow a live theme change", function()
			local theme = Compose.cell(fantasy)
			local w = overlay.new(function(UI, Host)
				return Host.Frame {
					UI.Dialog "Confirm" {
						isPresented = Compose.cell(true),
						onPresentedChange = noop,
						title = "Leave?",
						content = function(): Instance
							return Host.TextLabel "Line" { Text = "Body" }
						end,
					},
					UI.Popover "Tip" {
						isPresented = Compose.cell(true),
						onPresentedChange = noop,
						trigger = UI.Button "Open" { label = "Open" },
						content = function(): Instance
							return Host.TextLabel "PopLine" { Text = "Body" }
						end,
					},
				}
			end, { theme = theme })
			local dialog, popover: Instance = w.get("Regions", "Frame"), w.get("PopLine", "TextLabel")
			while popover.Name ~= "Panel" do
				popover = assert(popover.Parent)
			end
			expect(sides(assert(dialog:FindFirstChildWhichIsA("UIPadding")))):toBe("30 30 30 30")
			expect(sides(assert(popover:FindFirstChildWhichIsA("UIPadding")))):toBe("30 30 30 30")
			theme:set(themes.neutralPackage())
			expect(sides(assert(dialog:FindFirstChildWhichIsA("UIPadding")))):toBe("16 16 16 16")
			w.stop()
		end)
	end)
end
