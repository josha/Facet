--!strict
local typed = require("./lib/typed")
local Bdd = require("@verify/src/bdd")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Facet = require("../src")
local Compose = require("../src/vendor/compose/src/core")
local OverlayProps = require("../src/ui/overlay_props")
local Nodes = require("./lib/nodes")
local overlay = require("./lib/overlay_world")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type Builder = (Facet.Controls, Facet.Host) -> OverlayProps.DialogSpec
	local V2 = require("./native_dialog_fixtures").V2
	local act = require("./native_dialog_fixtures").act
	local caller = require("./native_dialog_fixtures").caller
	local standard = require("./native_dialog_fixtures").standard
	local mount = require("./native_dialog_fixtures").mount
	local openDialog = require("./native_dialog_fixtures").openDialog
	local btn = require("./native_dialog_fixtures").btn
	local listOf = require("./native_dialog_fixtures").listOf
	local poke = require("./native_dialog_fixtures").poke
	local findTraverse = require("./native_dialog_fixtures").findTraverse
	local function suite(title: string, body: (case: (string, Bdd.Body, string?) -> ()) -> ())
		describe(title, function()
			body(Cases.bdd(it, `native_dialog::{title}::`))
		end)
	end

	suite("native Dialog: composition, layout and the height budget", function(case)
		case("the spec is closed and malformed compositions are refused by name", function()
			local function refuses(spec: Nodes.Fields, fragment: string)
				local ok, failure = pcall(function()
					Nodes.invoke(mount, function()
						return spec
					end).stop()
				end)
				expect(ok):toBe(false)
				expect(`{fragment}: {string.find(tostring(failure), fragment, 1, true) ~= nil}`):toBe(
					`{fragment}: true`
				)
			end
			local fact = Compose.cell(true)
			local readonlyFact = Compose.formula(function()
				return true
			end)
			local badSpecs: { { spec: Nodes.Fields, fragment: string } } = {
				{ spec = { title = "T", closeButton = false }, fragment = "isPresented" },
				{ spec = { isPresented = readonlyFact, title = "T" }, fragment = "onPresentedChange" },
				{ spec = { isPresented = fact, closeButton = false }, fragment = "nothing to show" },
				{ spec = { isPresented = fact, closeButton = false, title = "T", widht = "wide" }, fragment = "widht" },
				{ spec = { isPresented = fact, closeButton = false, title = "T", width = "huge" }, fragment = "width" },
				{
					spec = { isPresented = fact, closeButton = false, title = "T", actionLayout = "grid" },
					fragment = "actionLayout",
				},
				{
					spec = { isPresented = fact, closeButton = false, title = "T", presentation = "cover" },
					fragment = "presentation",
				},
				{
					spec = { isPresented = fact, closeButton = false, title = "T", hero = { image = "x" } },
					fragment = "aspectRatio",
				},
				{
					spec = {
						isPresented = fact,
						closeButton = false,
						actions = { act("A", "default"), act("B", "default") },
					},
					fragment = "role default",
				},
				{
					spec = { isPresented = fact, closeButton = false, actions = { act("A"), act("A") } },
					fragment = "unique",
				},
				{ spec = { isPresented = fact, closeButton = false, content = "text" }, fragment = "content" },
			}
			for _, item in badSpecs do
				refuses(item.spec, item.fragment)
			end
			for _, height in typed<<{ unknown }>>({ -1, math.huge, math.nan, "hug" }) do
				refuses({ isPresented = fact, closeButton = false, title = "T", bodyHeight = height }, "bodyHeight")
			end
			for _, width in typed<<{ unknown }>>({ 0, -1, math.huge, math.nan }) do
				refuses({ isPresented = fact, closeButton = false, title = "T", width = width }, "width")
			end
			refuses({ isPresented = fact, closeButton = false, title = "T", align = "left" }, "align")
		end)

		local function sized(w: overlay.World, bodyHeight: number)
			w.size(w.get("Header", "Frame"), 400, 44)
			if w.find("ActionLabel") then
				w.size(w.get("ActionLabel", "TextLabel"), 400, 20)
			end
			w.size(w.get("Actions", "Frame"), 400, 44)
			w.size(Nodes.as(Nodes.find(w.get("Body", "ScrollingFrame"), "Content"), "Frame"), 400, bodyHeight)
		end

		case("a tiny room unpins every region into one scroller: the last action is reachable", function(own)
			local w = openDialog(own, { actionLabel = "Leaving forfeits this heat." }, nil, { size = V2.new(320, 160) })
			sized(w, 400)
			local body, room = w.get("Body", "ScrollingFrame"), w.get("Room", "ScrollingFrame")
			local stay, leave = btn(w, "Stay"), btn(w, "Leave")
			expect(room.ScrollingEnabled):toBe(true)
			expect(room.Size.Y.Offset):toBe(160)
			expect(body.ScrollingEnabled):toBe(false)
			expect(body.Size.Y.Offset):toBe(400)
			expect(leave:IsDescendantOf(room)):toBe(true)
			expect(room.Selectable):toBe(false)
			w.at(room, 16, 32)
			w.size(room, 288, 96)
			poke(w, room, "AbsoluteWindowSize", V2.new(288, 96))
			poke(w, room, "AbsoluteCanvasSize", V2.new(288, 600))
			w.at(stay, 16, 60)
			w.size(stay, 120, 44)
			w.at(leave, 16, 520)
			w.size(leave, 120, 44)
			local scrolling = w.scrolls(room, { stay, leave })
			local function press(keyCode: Enum.KeyCode)
				Nodes.fire(w.input.InputBegan, { KeyCode = keyCode })
				w.advance(1 / 10, 6)
			end
			local function dpad(target: GuiObject, keyCode: Enum.KeyCode)
				w.gui.SelectedObject = target
				w.advance(1 / 60)
				press(keyCode)
			end
			dpad(stay, w.Enum.KeyCode.DPadDown)
			expect(w.gui.SelectedObject):toBe(leave)
			expect(room.CanvasPosition.Y):toBe(520 + 44 - (32 + 96 - 16))
			scrolling:Disconnect()
			w.gui.SelectedObject = leave
			w.at(leave, 16, 84)
			w.at(stay, 16, -376)
			dpad(leave, w.Enum.KeyCode.DPadUp)
			expect(w.gui.SelectedObject):toBe(stay)
			w.advance(1 / 60)
			w.gui.SelectedObject = leave
			press(w.Enum.KeyCode.DPadUp)
			expect(w.gui.SelectedObject):toBe(leave)
			poke(w, w.screen, "AbsoluteSize", V2.new(320, 900))
			expect(room.ScrollingEnabled):toBe(false)
			dpad(stay, w.Enum.KeyCode.DPadDown)
			expect(w.gui.SelectedObject):toBe(stay)
			expect(room.ScrollingEnabled):toBe(false)
			expect(body.ScrollingEnabled):toBe(true)
			poke(w, w.screen, "AbsoluteSize", V2.new(320, 90))
			expect(room.Size.Y.Offset):toBe(90)
		end)

		case("a phone dialog hugs its content and rows two actions that fit", function(own)
			local w = openDialog(own, nil, nil, { size = V2.new(390, 844) })
			sized(w, 60)
			local panel = w.get("Panel", "Frame")
			expect(w.get("Body", "ScrollingFrame").Size.Y.Offset):toBe(60)
			expect(panel.Size.X.Offset):toBe(390 - 32)
			expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			poke(w, btn(w, "Stay"), "TextBounds", V2.new(40, 20))
			poke(w, btn(w, "Leave"), "TextBounds", V2.new(48, 20))
			expect(listOf(w).FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			expect(btn(w, "Stay").LayoutOrder < btn(w, "Leave").LayoutOrder):toBe(true)
		end)

		case(
			"a dialog that cannot keep clear margins covers the safe area so page chrome cannot read as its own",
			function(own)
				local w = openDialog(own, nil, nil, { size = V2.new(749, 323) })
				sized(w, 40)
				local panel, room = w.get("Panel", "Frame"), w.get("Room", "ScrollingFrame")
				local padding =
					assert(Nodes.as(room:FindFirstChild("Regions"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
				local card = panel.Size.X.Offset
				expect(card < 749):toBe(true)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				expect(padding.PaddingLeft.Offset):toBe(16)
				sized(w, 180)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
				expect(panel.Size.X.Offset):toBe(749)
				expect(panel.Size.Y.Offset):toBe(323)
				expect(room.Size.Y.Offset):toBe(323)
				expect(padding.PaddingLeft.Offset):toBe(16 + math.floor((749 - card) / 2))
				expect(padding.PaddingRight.Offset):toBe(16 + (749 - card) - math.floor((749 - card) / 2))
				expect(w.get("Body", "ScrollingFrame").Size.Y.Offset > 180):toBe(true)
				sized(w, 40)
				expect(panel.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				expect(panel.Size.X.Offset):toBe(card)
			end
		)

		case("a covering dialog sizes its room from the theme's real panel insets", function(own)
			local themes = require("../src/ui/themes")(Compose)
			local package = themes.neutralPackage()
			package.chrome =
				{ panel = { kind = "native", contentInsets = { left = 24, right = 24, top = 24, bottom = 24 } } }
			local w = openDialog(own, nil, { theme = assert((themes.define(package))) }, { size = V2.new(749, 323) })
			sized(w, 180)
			local panel, room = w.get("Panel", "Frame"), w.get("Room", "ScrollingFrame")
			local padding =
				assert(Nodes.as(room:FindFirstChild("Regions"), "Frame"):FindFirstChildWhichIsA("UIPadding"))
			expect(panel.Size.Y.Offset):toBe(323)
			expect(padding.PaddingTop.Offset):toBe(24)
			expect(padding.PaddingBottom.Offset):toBe(24)
			expect(room.Size.Y.Offset):toBe(323)
			expect(padding.PaddingLeft.Offset > 24):toBe(true)
		end)

		case("stacks two actions when the longer label does not fit its equal share of the row", function(own)
			local w = openDialog(own, nil, nil, { size = V2.new(390, 844) })
			sized(w, 60)
			local list = listOf(w)
			poke(w, btn(w, "Stay"), "TextBounds", V2.new(40, 20))
			poke(w, btn(w, "Leave"), "TextBounds", V2.new(200, 20))
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
			poke(w, btn(w, "Leave"), "TextBounds", V2.new(48, 20))
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
		end)

		case("automatic actions stack for three; an explicit row that cannot fit falls to the safe stack", function(own)
			local three = { act("A"), act("B"), act("C") }
			local w = openDialog(own, { actions = three })
			expect(listOf(w).FillDirection):toBe(w.Enum.FillDirection.Vertical)
			expect(btn(w, "A").Size.X.Scale):toBe(1)
			local w2 = openDialog(own, { actionLayout = "row" }, nil, { size = V2.new(390, 844) })
			local list2 = listOf(w2)
			expect(list2.FillDirection):toBe(w2.Enum.FillDirection.Horizontal)
			expect(btn(w2, "Stay").TextTruncate):toBe(w2.Enum.TextTruncate.None)
			poke(w2, btn(w2, "Stay"), "TextBounds", V2.new(200, 20))
			poke(w2, btn(w2, "Leave"), "TextBounds", V2.new(200, 20))
			expect(list2.FillDirection):toBe(w2.Enum.FillDirection.Vertical)
			expect(btn(w2, "Stay").TextTruncate):toBe(w2.Enum.TextTruncate.AtEnd)
			local w4 = openDialog(
				own,
				{ actions = three, actionLayout = "row", width = "wide" },
				nil,
				{ size = V2.new(844, 390) }
			)
			expect(listOf(w4).FillDirection):toBe(w4.Enum.FillDirection.Horizontal)
			local w3 = openDialog(own, { actionLayout = "stacked" })
			expect(listOf(w3).FillDirection):toBe(w3.Enum.FillDirection.Vertical)
			expect(btn(w3, "Stay").LayoutOrder > btn(w3, "Leave").LayoutOrder):toBe(true)
		end)
	end)

	suite("native Dialog: reactive width and action layout", function(case)
		case("follows a readable width and a readable actionLayout while presented", function(own)
			local width, layout = Compose.cell("narrow"), Compose.cell("row")
			local w = openDialog(own, { width = width, actionLayout = layout })
			local panel = w.get("Panel", "Frame")
			local narrow = panel.Size.X.Offset
			width:set("wide")
			expect(panel.Size.X.Offset > narrow):toBe(true)
			local list = listOf(w)
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
			layout:set("stacked")
			expect(list.FillDirection):toBe(w.Enum.FillDirection.Vertical)
		end)
	end)

	suite("native Dialog: a plain overflowing body is one pad stop that scrolls", function(case)
		local function overflow(w: overlay.World): ScrollingFrame
			w.size(w.get("Header", "Frame"), 400, 44)
			w.size(w.get("Actions", "Frame"), 400, 44)
			local body = w.get("Body", "ScrollingFrame")
			w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 1500)
			poke(w, body, "AbsoluteWindowSize", V2.new(400, 400))
			poke(w, body, "AbsoluteCanvasSize", V2.new(400, 1500))
			return body
		end

		case("the ring reaches the body, Down scrolls it to the end, and then moves on to the actions", function(own)
			local w = openDialog(own)
			expect(w.screen:FindFirstChild("FacetDialogBodyDown")):toBe(nil)
			expect(w.screen:FindFirstChild("FacetDialogBodyUp")):toBe(nil)
			local body = overflow(w)
			expect(body.Selectable):toBe(true)
			w.gui.SelectedObject = body
			local down = w.action("DialogBodyDown")
			expect(down ~= nil):toBe(true)
			expect(w.findAction("DialogBodyUp")):toBe(nil)
			Nodes.fire(down.Pressed)
			expect(body.CanvasPosition.Y):toBe(320)
			for _ = 1, 5 do
				local again = w.findAction("DialogBodyDown")
				if again then
					Nodes.fire(again.Pressed)
				end
			end
			expect(body.CanvasPosition.Y):toBe(1100)
			expect(w.findAction("DialogBodyDown")):toBe(nil)
			expect(w.findAction("DialogBodyUp") ~= nil):toBe(true)
			w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 40)
			expect(w.screen:FindFirstChild("FacetDialogBodyDown")):toBe(nil)
			expect(w.screen:FindFirstChild("FacetDialogBodyUp")):toBe(nil)
		end)

		case("Tab and Shift+Tab stop on the overflowing body", function(own)
			local w = openDialog(own, nil, nil, { inputs = true })
			local body = overflow(w)
			poke(w, w.input, "KeyboardEnabled", true)
			local traverse = assert(findTraverse(w))
			expect(traverse ~= nil):toBe(true)
			local visited: { [GuiObject?]: boolean } = {}
			for _ = 1, 8 do
				Nodes.fire(traverse.Pressed)
				Nodes.fire(traverse.Released)
				visited[w.gui.SelectedObject] = true
			end
			expect(visited[body]):toBe(true)
		end)

		case("a body that fits offers no stop, and contentSelectable = false never does", function(own)
			local w = openDialog(own)
			local body = w.get("Body", "ScrollingFrame")
			w.size(Nodes.as(Nodes.find(body, "Content"), "Frame"), 400, 40)
			expect(body.Selectable):toBe(false)
			local w2 = openDialog(own, { contentSelectable = false })
			local body2 = w2.get("Body", "ScrollingFrame")
			w2.size(Nodes.as(Nodes.find(body2, "Content"), "Frame"), 400, 3000)
			expect(body2.Selectable):toBe(false)
			w2.gui.SelectedObject = body2
			expect(w2.findAction("DialogBodyDown")):toBe(nil)
		end)
	end)

	suite("native Dialog: lifetime", function(case)
		case("reuses its body while closed and releases it with its owner", function()
			local open, message = Compose.cell(false), Compose.cell("First")
			local built, released = 0, 0
			local w = mount(function(_, Host: Facet.Host)
				return {
					isPresented = open,
					onPresentedChange = function(value: boolean)
						open:set(value)
					end,
					content = function(): Instance
						built += 1
						Compose.cleanup(function()
							released += 1
						end)
						return Host.TextLabel "RetainedBody" { Text = message }
					end,
				}
			end)
			expect(built):toBe(0)
			open:set(true)
			local panel, body = w.get("Panel", "Frame"), w.get("RetainedBody", "TextLabel")
			open:set(false)
			expect(w.find("Panel")):toBe(nil)
			expect(panel.Parent):toBe(nil)
			expect(w.findAction("ModalBack")):toBe(nil)
			expect(released):toBe(0)
			message:set("Changed while closed")
			open:set(true)
			expect(w.find("Panel") ~= panel):toBe(true)
			expect(w.find("RetainedBody")):toBe(body)
			expect(body.Text):toBe("Changed while closed")
			expect(built):toBe(1)
			w.stop()
			expect(released):toBe(1)
			expect(w.engine.environment.isAlive(panel)):toBe(false)
			expect(w.engine.environment.isAlive(body)):toBe(false)
		end)

		case(
			"owner disposal releases physically and reports cancel once; reopen cycles return to baseline",
			function(own)
				local open, log, change = caller()
				local shown = Compose.cell(true)
				local w = overlay.new(function(UI: Facet.Controls, Host: Facet.Host)
					return Host.Frame {
						Compose.show(shown, function()
							return UI.Dialog(standard(open, log, change, { closeButton = true })(UI, Host), "Confirm")
						end),
					}
				end)
				own(w.stop)
				expect(w.get("Panel", "Frame") ~= nil):toBe(true)
				shown:set(false)
				expect(w.find("Panel")):toBe(nil)
				expect(table.concat(log.dismissed, ",")):toBe("cancel")
				expect(#log.changes):toBe(0)
				shown:set(true)
				open:set(false)
				local baseline = w.engine.census()
				for _ = 1, 3 do
					open:set(true)
					Nodes.fire(w.get("Close", "TextButton").Activated)
				end
				local after = w.engine.census()
				expect(after.live):toBe(baseline.live)
				expect(after.connections):toBe(baseline.connections)
				expect(table.concat(log.dismissed, ",")):toBe("cancel,cancel,close,close,close")
			end
		)
	end)
end
