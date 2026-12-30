--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness, c: (name: string, run: (Verify.Context) -> (), id: string?) -> ())
	type SheetDetent = typeof(require("@repo/tools/typecheck/aliases").SheetDetent)
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local V2 = require("./lib/native_engine").types.Vector2
	local expect = require("./native_sheet_parts_fixtures").expect
	local noop = require("./native_sheet_parts_fixtures").noop
	local built = require("./native_sheet_parts_fixtures").built
	local act = require("./native_sheet_parts_fixtures").act
	local mount = require("./native_sheet_parts_fixtures").mount
	local content = require("./native_sheet_parts_fixtures").content
	local sheetInsets = require("./native_sheet_parts_fixtures").sheetInsets
	local refuseAll = require("./native_sheet_parts_fixtures").refuseAll

	c("default parts: pinned title and utilities, one body scroller (the panel no longer scrolls)", function()
		local w = mount({ closeButton = true })
		local room, body, flow = w.room(), w.body(), w.get("SheetFlow", "Frame")
		expect(assert(w.get("Title", "TextLabel").Parent).Name):toBe("Header")
		expect(assert(w.close().Parent).Name):toBe("Header")
		expect(body.ClassName):toBe("ScrollingFrame")
		expect(body.Parent):toBe(room)
		expect(w.get("Header", "Frame").Parent):toBe(room)
		expect(room.ScrollingEnabled):toBe(false)
		expect(body.ScrollingEnabled):toBe(true)
		expect(w.get("Copy", "TextLabel"):IsDescendantOf(flow)):toBe(true)
		expect(flow:IsDescendantOf(body)):toBe(true)
		w.stop()
	end)

	c("contentInset none drops only the body padding", function()
		local w = mount()
		local padding = assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingLeft.Scale > 0):toBe(true)
		expect(padding.PaddingTop.Offset):toBe(8)
		expect(padding.PaddingBottom.Offset):toBe(8)
		w.stop()
		local none = mount({ contentInset = "none" })
		local pad = assert(none.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIPadding"))
		expect(pad.PaddingLeft.Offset):toBe(0)
		expect(pad.PaddingLeft.Scale):toBe(0)
		expect(sheetInsets(none).left):toBe(16)
		none.stop()
	end)

	c("updates horizontal feedback clearance with the theme while keeping its minimum inset", function()
		local theme = Compose.cell(Facet.themes.neutralPackage())
		local w = mount({ width = "wide" }, { theme = theme })
		local padding = assert(w.get("SheetFlow", "Frame"):FindFirstChildWhichIsA("UIPadding"))
		expect(padding.PaddingLeft.Scale):toBeCloseTo(0.04, 0.0001)
		local stronger = Facet.themes.neutralPackage()
		assert(stronger.metrics.motion.materialize).lift = 1.12
		theme:set(stronger)
		expect(padding.PaddingLeft.Scale):toBeCloseTo(0.12, 0.0001)
		expect(padding.PaddingRight.Scale):toBe(padding.PaddingLeft.Scale)
		local still = Facet.themes.neutralPackage()
		assert(still.metrics.motion.materialize).lift = 1
		theme:set(still)
		expect(padding.PaddingLeft.Scale):toBe(0)
		expect(padding.PaddingLeft.Offset):toBe(8)
		expect(padding.PaddingTop.Offset):toBe(8)
		expect(padding.PaddingBottom.Offset):toBe(8)
		w.stop()
	end)

	c("a header replaces the title; header=false removes it; utilities stay", function()
		local w = mount({
			header = built(function(_, Host)
				return Host.TextLabel "Custom" { Text = "Lobby" }
			end),
			closeButton = true,
		})
		expect(w.find("Title")):toBeNil()
		expect(assert(w.get("Custom", "TextLabel").Parent).Name):toBe("Header")
		expect(assert(w.close().Parent).Name):toBe("Header")
		expect(w.grabber() ~= nil):toBe(true)
		w.stop()
		local bare = mount({ header = false, closeButton = true })
		expect(bare.find("Title")):toBeNil()
		expect(assert(bare.close().Parent).Name):toBe("Header")
		bare.stop()
	end)

	c("pinned actions stay reachable over a long body; Cancel runs the cancel action", function()
		local pressed: { string } = {}
		local function log(name: string): () -> ()
			return function()
				table.insert(pressed, name)
			end
		end
		local w = mount({
			actions = { act("Later", "cancel", log("Later")), act("Join", "default", log("Join"), "Join race") },
		})
		local actions, body = w.get("Actions", "Frame"), w.body()
		expect(actions.Parent):toBe(w.room())
		expect(actions:IsDescendantOf(body)):toBe(false)
		w.press("Join", actions)
		expect(table.concat(pressed, ",")):toBe("Join")
		expect(w.shown:peek()):toBe(true)
		Nodes.fire(w.get("ModalBack", "InputAction").Pressed)
		expect(table.concat(pressed, ",")):toBe("Join,Later")
		expect(w.shown:peek()):toBe(true)
		w.stop()
	end)

	c("the default action has the emphasis appearance, as in a Dialog", function()
		local w = mount({
			actions = { act("Skip", "cancel"), act("Reset", "destructive"), act("Map"), act("Join", "default") },
		})
		local actions = w.get("Actions", "Frame")
		local appearances: { string } = {}
		for _, id in { "Skip", "Reset", "Map", "Join" } do
			table.insert(appearances, `{id}={w.get(id, "TextButton", actions):GetAttribute("appearance")}`)
		end
		expect(table.concat(appearances, ",")):toBe("Skip=standard,Reset=standard,Map=standard,Join=emphasis")
		expect(w.get("Join", "TextButton", actions):HasTag("facet-accent")):toBe(true)
		expect(w.get("Reset", "TextButton", actions):HasTag("facet-role-destructive")):toBe(true)
		expect(w.get("Skip", "TextButton", actions):HasTag("facet-role-cancel")):toBe(true)
		w.stop()
	end)

	c("a room too small for the pinned regions unpins them into one scroller", function()
		local w = mount({
			closeButton = true,
			actionLayout = "stacked",
			actions = { act("One"), act("Two"), act("Three") },
		}, { room = V2.new(800, 400), motionLevel = "none" })
		local room, body, actions = w.room(), w.body(), w.get("Actions", "Frame")
		w.size(w.get("Header", "Frame"), 500, 44)
		w.size(actions, 500, 3 * 44 + 16)
		content(w, 900)
		expect(room.ScrollingEnabled):toBe(true)
		expect(body.ScrollingEnabled):toBe(false)
		expect(body.Size.Y.Offset):toBe(900)
		expect(assert(body:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(w.Enum.UIFlexMode.None)
		local one, two, three =
			w.get("One", "TextButton", actions),
			w.get("Two", "TextButton", actions),
			w.get("Three", "TextButton", actions)
		expect(three:IsDescendantOf(room)):toBe(true)
		expect(room.Selectable):toBe(false)
		w.at(room, 0, 200)
		w.size(room, 500, 150)
		w.poke(room, "AbsoluteWindowSize", V2.new(500, 150))
		w.poke(room, "AbsoluteCanvasSize", V2.new(500, 1200))
		for i, node in { one, two, three } do
			w.size(node, 500, 44)
			w.at(node, 0, 1048 + i * 52)
		end
		local close = w.close()
		w.at(close, 450, 210)
		w.size(close, 44, 44)
		local scrolling = w.scrolls(room, { one, two, three })
		w.gui.SelectedObject = close
		w.advance(1 / 60)
		Nodes.fire(w.input.InputBegan, { KeyCode = w.Enum.KeyCode.DPadDown })
		w.advance(1 / 10, 6)
		expect(w.gui.SelectedObject):toBe(one)
		expect(room.CanvasPosition.Y):toBe(1100 + 44 - 350)
		scrolling:Disconnect()
		w.detent:set("large")
		w.advance(0.5, 5)
		w.size(w.get("Modal", "Frame"), 800, 900)
		expect(room.ScrollingEnabled):toBe(false)
		expect(body.ScrollingEnabled):toBe(true)
		expect(assert(body:FindFirstChildWhichIsA("UIFlexItem")).FlexMode):toBe(w.Enum.UIFlexMode.Fill)
		w.stop()
	end)

	c("a sticky image hero stays pinned; header=false puts Close over it", function()
		local w = mount({
			header = false,
			closeButton = true,
			hero = { image = "rbxassetid://1", height = 160, sticky = true },
		})
		local hero, close = w.get("Hero", "Frame"), w.close()
		expect(hero.Parent):toBe(w.room())
		expect(hero.Size.Y.Offset):toBe(160)
		expect(close:IsDescendantOf(hero)):toBe(true)
		expect(w.find("Header")):toBeNil()
		expect(close.Size.Y.Offset >= 44):toBe(true)
		Nodes.fire(close.Activated)
		expect(w.shown:peek()):toBe(false)
		w.stop()
	end)

	c("a scrolling content hero reserves the utility strip; utilities stay pinned", function()
		local w = mount({
			header = false,
			closeButton = true,
			hero = built(function(UI)
				return { height = 200, content = UI.Button "Top" { label = "Top of hero" } }
			end),
		})
		expect(w.get("Hero", "Frame"):IsDescendantOf(w.body())):toBe(true)
		local strip, top, close = w.get("Strip", "Frame"), w.get("Top", "TextButton"), w.close()
		expect(strip.Size.Y.Offset):toBeGreaterThanOrEqual(
			w.get("Utilities", "Frame").Position.Y.Offset + close.Size.Y.Offset
		)
		expect(strip.LayoutOrder < top.LayoutOrder):toBe(true)
		expect(close:IsDescendantOf(w.get("Utilities", "Frame"))):toBe(true)
		expect(close:HasTag("facet-appearance-inverse")):toBe(true)
		expect(assert(w.get("Art", "Frame"):FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Offset):toBe(16)
		w.stop()
	end)

	c("a hero given as an Instance survives a dismissal and shows again on the next presentation", function()
		local banner: TextLabel
		local w = mount({
			header = false,
			hero = built(function(_, Host)
				banner = Host.TextLabel "Banner" { Text = "Lobby" }
				return { height = 140, content = banner }
			end),
		}, { motionLevel = "none" })
		expect(banner:IsDescendantOf(w.get("Hero", "Frame"))):toBe(true)
		w.shown:set(false)
		w.advance(1 / 30, 60)
		expect(not w.engine.environment.isAlive(banner)):toBe(false)
		w.shown:set(true)
		w.advance(1 / 300, 2)
		expect(w.shown:peek()):toBe(true)
		expect(banner:IsDescendantOf(w.get("Hero", "Frame"))):toBe(true)
		w.stop()
	end)

	c("content and a header given as Instances survive a dismissal and show again", function()
		local copy: TextLabel, head: TextLabel
		local w = mount({
			content = built(function(_, Host)
				copy = Host.TextLabel "Body" { Text = "Body" }
				return copy
			end),
			header = built(function(_, Host)
				head = Host.TextLabel "Head" { Text = "Head" }
				return head
			end),
		}, { motionLevel = "none" })
		for _ = 1, 2 do
			expect(copy:IsDescendantOf(w.get("SheetFlow", "Frame"))):toBe(true)
			expect(w.get("Head", "TextLabel")):toBe(head)
			w.shown:set(false)
			w.advance(1 / 30, 60)
			expect(not w.engine.environment.isAlive(copy)):toBe(false)
			expect(not w.engine.environment.isAlive(head)):toBe(false)
			w.shown:set(true)
			w.advance(1 / 300, 2)
			expect(w.shown:peek()):toBe(true)
		end
		w.stop()
	end)

	c("a non-sticky hero spans the panel width without the body inset", function()
		local w = mount({ hero = { image = "rbxassetid://1", aspectRatio = 16 / 9 } })
		local hero, flow, inset = w.get("Hero", "Frame"), w.get("SheetFlow", "Frame"), w.get("Inset", "Frame")
		expect(hero.Parent):toBe(flow)
		expect(flow:FindFirstChildWhichIsA("UIPadding")):toBeNil()
		expect(w.get("Copy", "TextLabel"):IsDescendantOf(inset)):toBe(true)
		expect(assert(inset:FindFirstChildWhichIsA("UIPadding")).PaddingLeft.Scale > 0):toBe(true)
		expect(hero.Size.X.Scale):toBe(1)
		local ratio = assert(hero:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
		expect(ratio.AspectRatio):toBe(16 / 9)
		expect(ratio.DominantAxis.Name):toBe("Width")
		w.stop()
	end)

	c("the keyboard takes its room from the one safe rectangle", function()
		local w = mount({ actions = { act("Go") } }, { detent = "large", motionLevel = "none" })
		local panel = w.panel()
		local tall = panel.Size.Y.Offset
		w.kb(250, true)
		expect(panel.Size.Y.Offset):toBe(math.floor(350 * 0.95))
		expect(panel.Position.Y.Offset):toBe(-250)
		expect(panel.Size.Y.Offset < tall):toBe(true)
		expect(w.get("Actions", "Frame"):IsDescendantOf(panel)):toBe(true)
		w.kb(250, false)
		expect(panel.Size.Y.Offset):toBe(tall)
		w.stop()
	end)

	c("keyboard dismissal keeps the native pointer target still through release or cancellation", function()
		for _, kind in { "Touch", "MouseButton1" } do
			for _, ending in { "End", "Cancel", "Destroy" } do
				local w = mount({
					content = built(function(UI)
						return function(): Instance
							return UI.TextInput "Message" {
								value = Compose.cell("Draft"),
								trailing = UI.Button "Send" { label = "Send", onActivate = noop },
							}
						end
					end),
				}, { detent = "large", motionLevel = "none" })
				local panel, field = w.panel(), w.get("Field", "TextBox")
				w.kb(250, true)
				local connections = w.engine.census().connections
				local press = w.engine.new("InputObject")
				w.poke(press, "UserInputType", assert(w.Enum.UserInputType:FromName(kind)))
				w.poke(press, "UserInputState", w.Enum.UserInputState.Begin)
				Nodes.fire(field.FocusLost, false, press)
				w.poke(w.input, "OnScreenKeyboardSize", V2.new(0, 0))
				expect(panel.Position.Y.Offset):toBe(-250)
				w.poke(w.input, "OnScreenKeyboardVisible", false)
				expect(panel.Position.Y.Offset):toBe(-250)
				if ending == "Destroy" then
					w.stop()
					w.poke(press, "UserInputState", w.Enum.UserInputState.End)
					w.advance(1 / 60, 2)
				else
					w.poke(press, "UserInputState", assert(w.Enum.UserInputState:FromName(ending)))
					expect(panel.Position.Y.Offset):toBe(-250)
					w.advance(1 / 60, 2)
					expect(panel.Position.Y.Offset):toBe(0)
					expect(w.engine.census().connections):toBe(connections)
					w.stop()
				end
				expect(w.engine.census().connections):toBe(0)
			end
		end
	end)

	c("keyboard submission releases its clearance without waiting for a pointer", function()
		local w = mount({
			content = built(function(UI)
				return function(): Instance
					return UI.TextInput "Message" { value = Compose.cell("Draft") }
				end
			end),
		}, { detent = "large", motionLevel = "none" })
		w.kb(250, true)
		local press = w.engine.new("InputObject")
		w.poke(press, "UserInputType", w.Enum.UserInputType.Keyboard)
		w.poke(press, "KeyCode", w.Enum.KeyCode.Return)
		w.poke(press, "UserInputState", w.Enum.UserInputState.End)
		Nodes.fire(w.get("Message", "TextBox").FocusLost, true, press)
		w.kb(0, false)
		expect(w.panel().Position.Y.Offset):toBe(0)
		w.stop()
	end)

	c("refuses malformed header, hero, actions and inset before mounting", function()
		refuseAll({
			{ header = true },
			{ header = "Title" },
			{ headerVisible = "hidden" },
			{ contentInset = "wide" },
			{ hero = { image = "rbxassetid://1", content = function() end, height = 10 } },
			{ hero = { height = 10 } },
			{ hero = { content = function() end, height = 10, scaleMode = "fit" } },
			{ hero = { image = "rbxassetid://1", height = 10, sticky = "yes" } },
			{ actions = { { id = "A", label = "A" } } },
			{ actions = { act("A", "default"), act("B", "default") } },
			{ actionLayout = "grid" },
		})
	end)

	c("returns hidden header space without remounting its content", function()
		local headerVisible = Compose.cell(true)
		local w = mount({
			headerVisible = headerVisible,
			placement = "center",
			closeButton = true,
			detents = { { id = "fixed", height = 420 } },
		}, { detent = "fixed", motionLevel = "none" })
		local header, body, close = w.get("Header", "Frame"), w.body(), w.close()
		w.size(header, 500, 44)
		content(w, 600)
		local original = body.Size.Y.Offset
		headerVisible:set(false)
		w.advance(1 / 60, 3)
		expect(header.Visible):toBe(false)
		expect(close.Visible):toBe(false)
		expect(body.Size.Y.Offset):toBe(original + 52)
		expect(w.get("Header", "Frame")):toBe(header)
		expect(w.body()):toBe(body)
		expect(w.builds()):toBe(1)
		headerVisible:set(true)
		w.advance(1 / 60, 3)
		expect(header.Visible):toBe(true)
		expect(close.Visible):toBe(true)
		expect(body.Size.Y.Offset):toBe(original)
		Nodes.fire(close.Activated)
		expect(w.shown:peek()):toBe(false)
		w.stop()
	end, "native_sheet_parts::reactive-header-space")

	c("hug fits the whole body plus the pinned regions, and follows live copy both ways", function()
		local w = mount(
			{ detents = typed<<{ SheetDetent }>>({ "hug", "large" }), actions = { act("Go") } },
			{ detent = "hug", motionLevel = "none" }
		)
		local panel, body = w.panel(), w.body()
		w.size(w.get("Header", "Frame"), 500, 44)
		w.size(w.get("Actions", "Frame"), 500, 44)
		content(w, 120)
		local extra = (20 + 24 + 8 + 8) + (44 + 44 + 2 * 8)
		local short = panel.Size.Y.Offset
		expect(short):toBe(math.max(208, 120 + extra))
		expect(body.Size.Y.Offset >= 120):toBe(true)
		content(w, 300)
		expect(panel.Size.Y.Offset):toBe(300 + extra)
		expect(body.Size.Y.Offset >= 300):toBe(true)
		content(w, 120)
		expect(panel.Size.Y.Offset):toBe(short)
		expect(w.builds()):toBe(1)
		w.stop()
	end)

	c("keeps a growing hug detent above the bottom edge", function()
		local room = V2.new(390, 786)
		local w = mount({ detents = { "hug" } }, { detent = "hug", room = room }, { size = room })
		local panel = w.panel()
		content(w, 370)
		w.advance(2, 120)
		local before = panel.Size.Y.Offset
		content(w, 460)
		local standing = panel.Size.Y.Offset
		expect(standing >= before + 90):toBe(true)
		expect(standing - panel.Position.Y.Offset >= standing):toBe(true)
		expect(room.Y + panel.Position.Y.Offset <= room.Y):toBe(true)
		w.stop()
	end, "native_sheet_parts::hug-growth")

	c("hug measures the content, not the scroll canvas that fills the window", function()
		local w = mount({ detents = typed<<{ SheetDetent }>>({ "hug" }) }, { detent = "hug" })
		local panel, body = w.panel(), w.body()
		content(w, 120)
		w.advance(1, 30)
		local settled = panel.Size.Y.Offset
		for _ = 1, 20 do
			w.poke(body, "AbsoluteCanvasSize", V2.new(500, math.max(body.Size.Y.Offset, 120) + 40))
			w.advance(1 / 60)
			expect(panel.Size.Y.Offset):toBe(settled)
		end
		w.stop()
	end)

	c("text and height settle off screen before the sheet moves, and hold during the slide", function()
		local w = mount({ detents = typed<<{ SheetDetent }>>({ "hug" }) }, { detent = "hug", unsettled = true })
		local panel = w.panel()
		for _, h in { 40, 160 } do
			content(w, h)
			w.advance(1 / 60)
			expect(panel.Position.Y.Offset):toBe(panel.Size.Y.Offset)
		end
		w.advance(1 / 60)
		local height, previous = panel.Size.Y.Offset, panel.Position.Y.Offset
		for _ = 1, 20 do
			w.advance(1 / 60)
			expect(panel.Size.Y.Offset):toBe(height)
			expect(panel.Position.Y.Offset <= previous):toBe(true)
			previous = panel.Position.Y.Offset
		end
		expect(previous):toBe(0)
		w.stop()
	end)
end
