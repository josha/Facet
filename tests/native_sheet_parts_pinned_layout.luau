--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness, c: (name: string, run: (Verify.Context) -> (), id: string?) -> ())
	type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local overlay = require("./lib/overlay_world")
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = require("./native_sheet_parts_fixtures").expect
	local act = require("./native_sheet_parts_fixtures").act
	local mount = require("./native_sheet_parts_fixtures").mount
	local refuseAll = require("./native_sheet_parts_fixtures").refuseAll
	local marginTheme = require("./native_sheet_parts_margin_fixtures").marginTheme
	local centeredPanel = require("./native_sheet_parts_margin_fixtures").centeredPanel

	c("keeps pinned regions in layout units under an ancestor scale", function()
		local w = mount(
			{ detents = { "hug", "large" }, actions = { act("Go") } },
			{ detent = "hug", motionLevel = "none" }
		)
		w.size(w.get("Modal", "Frame"), 400, 300)
		for _, probe in w.all("LayoutUnit", "GuiObject") do
			w.size(probe, 50, 0.5)
		end
		w.size(w.get("Header", "Frame"), 250, 22)
		w.size(w.get("Actions", "Frame"), 250, 22)
		w.poke(
			assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIListLayout")),
			"AbsoluteContentSize",
			V2.new(250, 142)
		)
		expect(w.panel().Size.Y.Offset):toBe(464)
		expect(w.body().Size.Y.Offset):toBe(308)
		w.stop()
	end)

	c("shows Popover Close only for compact or covering modal content and explicit overrides", function()
		type Policy = {
			modal: boolean,
			closeButton: boolean?,
			width: number,
			height: number,
			bodyW: number,
			bodyH: number,
			expected: boolean,
		}
		for _, p: Policy in
			{
				{ modal = true, width = 800, height = 600, bodyW = 200, bodyH = 100, expected = false },
				{ modal = true, width = 390, height = 844, bodyW = 200, bodyH = 100, expected = true },
				{ modal = true, width = 800, height = 600, bodyW = 760, bodyH = 560, expected = true },
				{ modal = false, width = 390, height = 844, bodyW = 200, bodyH = 100, expected = false },
				{
					modal = false,
					closeButton = true,
					width = 800,
					height = 600,
					bodyW = 200,
					bodyH = 100,
					expected = true,
				},
				{
					modal = true,
					closeButton = false,
					width = 390,
					height = 844,
					bodyW = 200,
					bodyH = 100,
					expected = false,
				},
			}
		do
			local shown = Compose.cell(true)
			local w = overlay.new(function(UI, Host)
				return UI.Popover {
					isPresented = shown,
					onPresentedChange = function(v: boolean)
						shown:set(v)
					end,
					modal = p.modal,
					closeButton = p.closeButton,
					compact = "popover",
					source = { rect = { x = 20, y = 20, w = 20, h = 20 } },
					content = function(): Instance
						return Host.Frame "PolicyBody" {}
					end,
				}
			end, nil, { size = V2.new(p.width, p.height) })
			w.size(assert(w.find("PolicyBody")), p.bodyW, p.bodyH)
			local command = Nodes.maybe(w.find("CloseCommand"), "TextButton")
			expect(command ~= nil and command.Visible):toBe(p.expected)
			if p.expected then
				Nodes.fire(assert(command).Activated)
				expect(shown:peek()):toBe(false)
			end
			w.stop()
		end
	end)

	c("a function-bound title renders as its type promises", function()
		local w = mount({
			title = function()
				return "Live title"
			end,
		})
		expect(w.get("Title", "TextLabel").Text):toBe("Live title")
		w.stop()
	end)

	c("explicit placements pin the panel to the bottom or the center", function()
		local w = mount({ placement = "bottom" })
		expect(w.panel().AnchorPoint):toBe(V2.new(0.5, 1))
		expect(w.panel().Position.Y.Scale):toBe(1)
		expect(w.panel().Position.X.Scale):toBe(0.5)
		w.stop()
		local centered = mount({ placement = "center" })
		expect(centered.panel().AnchorPoint):toBe(V2.new(0.5, 0.5))
		expect(centered.panel().Position.Y.Scale):toBe(0.5)
		centered.stop()
		local auto = mount({ placement = "automatic" })
		expect(auto.panel().AnchorPoint):toBe(V2.new(0.5, 1))
		auto.stop()
	end)

	c("side placement docks to its physical edge, detents stay vertical", function()
		local w = mount({ placement = "side" }, { room = V2.new(1200, 800), motionLevel = "none" })
		local panel = w.panel()
		expect(panel.AnchorPoint):toBe(V2.new(1, 1))
		expect(panel.Position.X.Scale):toBe(1)
		expect(panel.Position.X.Offset):toBe(0)
		expect(panel.Position.Y.Scale):toBe(1)
		expect(panel.Size.Y.Offset):toBe(400)
		w.stop()
		local left = mount(
			{ placement = "side", edge = "left", width = "narrow" },
			{ room = V2.new(1200, 800), motionLevel = "none" }
		)
		expect(left.panel().AnchorPoint):toBe(V2.new(0, 1))
		expect(left.panel().Position.X.Scale):toBe(0)
		expect(left.panel().Size.X.Offset):toBe(360)
		left.stop()
	end)

	c("width presets reuse the dialog widths, bounded by safe room", function()
		local widths: { [string]: number } = {}
		for _, preset in { "narrow", "automatic", "wide" } do
			local w = mount({ width = preset }, { room = V2.new(1200, 800) })
			widths[preset] = w.panel().Size.X.Offset
			w.stop()
		end
		expect(widths):toEqual({ narrow = 360, automatic = 560, wide = 800 })
		local narrow = mount({ width = "wide" }, { room = V2.new(500, 800) })
		expect(narrow.panel().Size.X.Offset):toBe(500)
		narrow.stop()
		local centered = mount(
			{ width = "wide", placement = "center" },
			{ room = V2.new(390, 300), detent = "large", motionLevel = "none" }
		)
		expect(centered.panel().Size.X.Offset):toBe(390 - 2 * 16)
		expect(centered.panel().Size.Y.Offset <= 300 - 2 * 8):toBe(true)
		expect(centered.panel().Size.Y.Offset > 300 - 2 * 16):toBe(true)
		centered.stop()
		local roomy = mount(
			{ width = "wide", placement = "center" },
			{ room = V2.new(390, 700), detent = "large", motionLevel = "none" }
		)
		expect(roomy.panel().Size.Y.Offset <= (700 - 2 * 16) * 0.95 + 1):toBe(true)
		roomy.stop()
	end)

	c("a centered sheet keeps a space.m margin at its sides and space.s above a short screen by default", function()
		local theme = marginTheme({ m = 12, s = 8 })
		local sw, sh = centeredPanel(theme, 390, 300)
		expect(sw):toBe(390 - 2 * 12)
		expect(sh):toBe(math.floor((300 - 2 * 8) * 0.95))
		local tw, th = centeredPanel(theme, 390, 700)
		expect(tw):toBe(390 - 2 * 12)
		expect(th):toBe(math.floor((700 - 2 * 12) * 0.95))
	end)

	c("controls.sheet.edgeMargin sets the margin of a centered sheet", function()
		local flush = marginTheme({ m = 12, s = 8 }, { edgeMargin = 0 })
		for _, item in { { 390, 844 }, { 780, 390 } } do
			local pw, ph = centeredPanel(flush, item[1], item[2])
			expect(pw):toBe(item[1])
			expect(ph):toBe(math.floor(item[2] * 0.95))
		end
		local sw, sh = centeredPanel(marginTheme({ m = 12, s = 8 }, { edgeMargin = 0, shortEdgeMargin = 4 }), 390, 300)
		expect(sw):toBe(390)
		expect(sh):toBe(math.floor((300 - 2 * 4) * 0.95))
		local ww, wh = centeredPanel(marginTheme({ m = 12, s = 8 }, { edgeMargin = 20 }), 390, 300)
		expect(ww):toBe(390 - 2 * 20)
		expect(wh):toBe(math.floor((300 - 2 * 8) * 0.95))
	end)

	c("define refuses a sheet edge margin that is not a number of 0 or more", function()
		for _, name in { "edgeMargin", "shortEdgeMargin" } do
			for _, value in typed<<{ number | string }>>({ -1, "12", math.nan, math.huge }) do
				local def = Facet.themes.neutralPackage()
				Nodes.merge(def.metrics.controls, { sheet = { [name] = value } })
				local pkg, report = Facet.themes.define(def)
				expect(pkg == nil):toBeTrueWith(`{name} = {tostring(value)} should be refused`)
				local field = report and report.errors[1] and report.errors[1].field or ""
				expect(string.find(field, "metrics.controls.sheet." .. name, 1, true) ~= nil):toBeTrueWith(
					`{name} = {tostring(value)} reported {field}`
				)
			end
		end
		local def = Facet.themes.neutralPackage()
		def.metrics.controls.sheet = { edgeMargin = 0, shortEdgeMargin = 0 }
		expect(Facet.themes.define(def) ~= nil):toBe(true)
	end)

	c("side sheets enter and leave toward their own edge", function()
		local w = mount({ placement = "side", edge = "left" }, { room = V2.new(1200, 800), unsettled = true })
		local panel = w.panel()
		expect(panel.Position.X.Offset):toBe(-560)
		w.advance(1 / 300, 2)
		w.advance(0.3, 6)
		expect(panel.Position.X.Offset):toBe(0)
		w.shown:set(false)
		expect(w.panel()):toBe(panel)
		w.advance(0.1, 2)
		expect(panel.Position.X.Offset < 0):toBe(true)
		w.advance(0.3, 6)
		expect(w.find("SheetPanel")):toBeNil()
		w.stop()
		local right = mount({ placement = "side" }, { room = V2.new(1200, 800), unsettled = true })
		expect(right.panel().Position.X.Offset):toBe(560)
		right.stop()
		local bottom = mount(nil, { room = V2.new(1200, 800), unsettled = true })
		expect(bottom.panel().Position.X.Offset):toBe(0)
		bottom.shown:set(false)
		expect(bottom.find("SheetPanel")):toBeNil()
		bottom.stop()
	end)

	c("closeButton=false removes Close; Size and interactive dismissal remain", function()
		local w = mount({ closeButton = false })
		expect(w.find("Close")):toBeNil()
		expect(w.grabber().Selectable):toBe(true)
		Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
		expect(w.shown:peek()):toBe(false)
		w.stop()
		local label = Compose.cell("Fertig")
		local named = mount({ closeButton = label })
		local close = named.close()
		local function hasText(wanted: string): boolean
			if close.Text == wanted then
				return true
			end
			for _, node in close:GetDescendants() do
				if node:IsA("TextLabel") and node.Text == wanted then
					return true
				end
			end
			return false
		end
		expect(hasText("Fertig")):toBe(true)
		label:set("Schliessen")
		expect(hasText("Schliessen")):toBe(true)
		Nodes.fire(close.Activated)
		expect(named.shown:peek()):toBe(false)
		named.stop()
	end)

	c("refuses malformed placement, edge, width and closeButton", function()
		refuseAll({
			{ placement = "top" },
			{ edge = "left" },
			{ placement = "side", edge = "start" },
			{ width = "huge" },
			{ closeButton = 4 },
			{ dragIndicator = "sometimes" },
			{ scrollPolicy = "never" },
		})
	end)

	c("the Size control reads player words, never a detent id", function()
		local w = mount({ detents = typed<<{ SheetDetent }>>({ "hug", "medium" }) })
		expect(w.grabber():GetAttribute("AccessibleLabel")):toBe("Close sheet")
		w.detent:set("hug")
		expect(w.grabber():GetAttribute("AccessibleLabel")):toBe("Resize: Fit")
		w.stop()
		local custom = mount(
			{ detents = typed<<{ SheetDetent }>>({ { id = "compact", fraction = 0.3 }, "large" }) },
			{ detent = "compact" }
		)
		expect(custom.grabber():GetAttribute("AccessibleLabel")):toBe("Resize: Compact")
		custom.stop()
	end)
end
