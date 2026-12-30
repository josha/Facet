--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local materialize = require("./lib/materialize")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_menu_fixtures").Compose
	local UDim2 = require("./native_menu_fixtures").UDim2
	local Vector2 = require("./native_menu_fixtures").Vector2
	local FRAME = require("./native_menu_fixtures").FRAME
	local items = require("./native_menu_fixtures").items
	local labelled = require("./native_menu_fixtures").labelled
	local panelOf = require("./native_menu_fixtures").panelOf
	local modalOf = require("./native_menu_fixtures").modalOf
	local lay = require("./native_menu_fixtures").lay
	local open = require("./native_menu_fixtures").open
	local scenario = Cases.harness(verifyHarness, "native_menu::native menu parity with main::")

	verifyHarness:case("reuses successful font preparation across menu lifetimes", function(t)
		local prepare = require("../src/ui/font_readiness")
		local environment, pending = getfenv(prepare), {}
		local original = environment.task
		environment.task = {
			defer = function(callback: () -> ()): thread
				local work = coroutine.create(callback)
				table.insert(pending, work)
				return work
			end,
			cancel = function(work: thread)
				coroutine.close(work)
			end,
		}
		t:defer(function()
			environment.task = original
		end)
		local world = labelled({ items = items(1) })
		t:defer(world.stop)
		local calls = 0
		local service = {
			GetTextBoundsAsync = function()
				calls += 1
				return Vector2.new(40, 16)
			end,
		}
		world.runtime.mount(function()
			local node = world.Host.TextLabel { Text = "Edit" }
			local context = {
				Compose = Compose,
				Host = world.Host,
				config = { services = { TextService = service } },
			}
			local first = Nodes.invoke(prepare, context, { node })
			Verify.expect(first()):toBe(false)
			Verify.expect(coroutine.resume(pending[1])):toBe(true)
			Verify.expect(first()):toBe(true)
			local second = Nodes.invoke(prepare, context, { node })
			Verify.expect(second()):toBe(true)
			Verify.expect(calls):toBe(1)
			node.TextSize += 1
			Verify.expect(second()):toBe(false)
			Verify.expect(coroutine.resume(pending[2])):toBe(true)
			Verify.expect(second()):toBe(true)
			Verify.expect(calls):toBe(2)
			return node
		end, world.screen)
	end)

	scenario("a menu watches its trigger's surroundings only while it is open", function()
		local shown = Compose.cell(false)
		local world = labelled({ items = items(2), isPresented = shown })
		local root = world.get("M", "Frame")
		local count = world.engine.environment.connectionsOfInstance
		local closed = count(root)
		shown:set(true)
		Verify.expect(panelOf(world) ~= nil):toBe(true)
		Verify.expect(count(root) > closed):toBe(true)
		shown:set(false)
		for _ = 1, 30 do
			world.engine.heartbeat:Fire(FRAME)
		end
		Verify.expect(count(root)):toBe(closed)
		world.stop()
	end)

	scenario("menu width follows icon content instead of the stretched row", function()
		local world =
			labelled({ items = { { id = "edit", label = "Edit", icon = "edit", onSelect = function() end } } })
		local panel = Nodes.as(open(world), "Frame")
		local content = Nodes.as(world.get("edit", "TextButton", panel):FindFirstChild("Content"), "Frame")
		local layout = assert(content:FindFirstChildWhichIsA("UIListLayout"))
		local title = Nodes.as(content:FindFirstChild("Title"), "TextLabel")
		world.engine.environment.poke(content, "AbsoluteSize", Vector2.new(360, 24))
		world.engine.environment.poke(title, "AbsoluteSize", Vector2.new(22, 16))
		world.engine.environment.poke(title, "TextBounds", Vector2.new(22, 16))
		world.engine.environment.poke(layout, "AbsoluteContentSize", Vector2.new(50, 20))
		Verify.expect(panel.Size.X.Offset):toBe(220)
		world.engine.environment.poke(layout, "AbsoluteContentSize", Vector2.new(250, 20))
		Verify.expect(panel.Size.X.Offset):toBe(298)
		world.stop()
	end)

	scenario("keeps native row marks reactive across selection and icon states", function()
		local checked, enabled = Compose.cell(false), Compose.cell(true)
		local world = labelled({
			items = { { id = "checked", label = "Checked", checked = checked, enabled = enabled } },
		}, {
			motionLevel = "none",
			icons = {
				checkmark = {
					default = "rbxassetid://1",
					hover = "rbxassetid://2",
					pressed = "rbxassetid://3",
					selected = "rbxassetid://4",
					disabled = "rbxassetid://5",
				},
			},
		})
		local row = world.get("checked", "TextButton", open(world))
		local mark = Nodes.as(row:FindFirstChild("TrailingIcon"), "ImageLabel")
		Verify.expect(row.Text):toBe("Checked")
		Verify.expect(mark.Visible):toBe(false)
		Nodes.fire(row.Activated)
		Verify.expect(checked:peek()):toBe(true)
		Verify.expect(mark.Visible):toBe(true)
		Verify.expect(mark.Image):toBe("rbxassetid://4")
		world.engine.environment.poke(row, "GuiState", world.engine.types.Enum.GuiState.Hover)
		Verify.expect(mark.Image):toBe("rbxassetid://2")
		world.engine.environment.poke(row, "GuiState", world.engine.types.Enum.GuiState.Press)
		Verify.expect(mark.Image):toBe("rbxassetid://3")
		enabled:set(false)
		Verify.expect(mark.Image):toBe("rbxassetid://5")
		Nodes.fire(row.Activated)
		Verify.expect(checked:peek()):toBe(true)
		checked:set(false)
		Verify.expect(mark.Visible):toBe(false)
		world.stop()
		Verify.expect(not world.engine.environment.isAlive(mark)):toBe(true)
	end)

	scenario("keeps live labels and actions when a plain row gains and loses a description", function()
		local count = 0
		local label = Compose.cell("Save")
		local action: Facet.MenuCommand = {
			id = "save",
			label = label,
			dismiss = false,
			onSelect = function()
				count += 1
			end,
		}
		local actions: { Facet.MenuItem<string> } = { action }
		local source = Compose.cell(actions)
		local world = labelled({ items = source })
		local panel = Nodes.as(open(world), "Frame")
		local row = world.get("save", "TextButton", panel)
		Verify.expect(row:FindFirstChild("Content")):toBe(nil)
		label:set("Save race")
		Verify.expect(row.Text):toBe("Save race")
		Nodes.fire(row.Activated)
		local described: Facet.MenuCommand = {
			id = action.id,
			label = label,
			dismiss = false,
			description = "Keep this lap",
			onSelect = action.onSelect,
		}
		source:set({ described })
		Verify.expect(world.get("Description", "TextLabel", panel).Text):toBe("Keep this lap")
		Nodes.fire(world.get("save", "TextButton", panel).Activated)
		source:set({ action })
		Verify.expect(world.get("save", "TextButton", panel).Text):toBe("Save race")
		Verify.expect(world.find("Description", panel)):toBe(nil)
		Nodes.fire(world.get("save", "TextButton", panel).Activated)
		Verify.expect(count):toBe(3)
		world.stop()
	end)

	scenario("keeps the stationary panel mask synchronized with its persistent child group", function()
		local world = labelled({ items = items(3), presentation = "menu" }, {})
		local panel = Nodes.as(open(world), "Frame")
		lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 140))
		world.engine.heartbeat:Fire(FRAME)
		world.engine.heartbeat:Fire(FRAME)
		local group = world.get("MenuGroup", "Frame", panel)
		local held = Nodes.as(group:FindFirstChild("Fade"), "CanvasGroup")
		local rootMask = Nodes.as(panel:FindFirstChild("PresentationFade"), "UIGradient")
		Verify.expect(panel:FindFirstChild("PresentationPaint", true)):toBeNil()
		for _ = 1, 34 do
			world.engine.heartbeat:Fire(FRAME)
			Verify.expect(held.Parent):toBe(group)
			Verify.expect(held.GroupTransparency):toBeCloseTo(rootMask.Transparency.Keypoints[1].Value, 1e-7)
		end
		Verify.expect(held.GroupTransparency):toBe(0)
		Verify.expect(rootMask.Parent):toBe(panel)
		world.stop()
	end)

	scenario("fades an authored sheet scrim with the menu entrance and departure", function()
		local world = labelled({ items = items(3), presentation = "sheet" }, {})
		for _ = 1, 2 do
			local panel = Nodes.as(open(world), "Frame")
			lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 140))
			local scrim = world.get("Scrim", "ScrollingFrame", world.screen.Parent)
			local mask = Nodes.as(panel:FindFirstChild("PresentationFade"), "UIGradient")
			Verify.expect(scrim.BackgroundTransparency):toBe(1)
			local faded = false
			for _ = 1, 30 do
				world.engine.heartbeat:Fire(FRAME)
				local alpha = mask.Transparency.Keypoints[1].Value
				Verify.expect(scrim.BackgroundTransparency):toBeCloseTo(0.5 + 0.5 * alpha, 5)
				faded = faded or scrim.BackgroundTransparency > 0.5 and scrim.BackgroundTransparency < 1
			end
			Verify.expect(faded):toBe(true)
			Verify.expect(scrim.BackgroundTransparency):toBe(0.5)
			Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
			world.engine.heartbeat:Fire(FRAME)
			Verify.expect(scrim.BackgroundTransparency > 0.5):toBe(true)
			for _ = 1, 30 do
				world.engine.heartbeat:Fire(FRAME)
			end
		end
		world.stop()
	end)

	scenario("keeps a menu sheet inside the device safe area of a full-screen overlay", function()
		local world = labelled({ items = items(8), presentation = "sheet" }, { motionLevel = "none" })
		local Rect = world.engine.types.Rect
		world.screen.ScreenInsets = world.engine.types.Enum.ScreenInsets.None
		world.engine.environment.fakeOn(world.gui, "GetInsetArea", function(_, inset: Enum.ScreenInsets): Rect
			if inset == world.engine.types.Enum.ScreenInsets.CoreUISafeInsets then
				return Rect.new(0, 47, 389, 809)
			end
			return Rect.new(0, 0, 389, 843)
		end)
		local panel = Nodes.as(open(world), "Frame")
		lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(365, 433))
		world.engine.environment.poke(Nodes.as(modalOf(world, panel), "Frame"), "AbsoluteSize", Vector2.new(389, 843))
		for _ = 1, 30 do
			world.engine.heartbeat:Fire(FRAME)
		end
		local top = panel.Position.Y.Offset
		Verify.expect(top >= 47):toBe(true)
		Verify.expect(top + 433 <= 809):toBe(true)
		world.stop()
	end)

	scenario("fits a content-sized menu inside a narrow viewport", function()
		local world = labelled({ items = items(3), presentation = "menu" }, { motionLevel = "none" })
		local panel = Nodes.as(open(world), "Frame")
		world.engine.environment.poke(Nodes.as(modalOf(world, panel), "Frame"), "AbsoluteSize", Vector2.new(200, 600))
		for _ = 1, 10 do
			world.engine.heartbeat:Fire(FRAME)
		end
		Verify.expect(panel.Size.X.Offset <= 184):toBe(true)
		world.stop()
	end)

	scenario("keeps row captions clear of the badge and shortcut accessories", function()
		local world = labelled({
			items = {
				{
					id = "cost",
					label = "Sonar",
					badge = "15 Sparks",
					description = "Earn Sparks from Lucky Tile or quests.",
					onSelect = function() end,
				},
			},
		})
		local row = world.get("cost", "TextButton", open(world))
		local accessories = Nodes.as(row:FindFirstChild("Accessories"), "Frame")
		local content = Nodes.as(row:FindFirstChild("Content"), "Frame")
		world.engine.environment.poke(accessories, "AbsoluteSize", Vector2.new(126, 24))
		world.engine.heartbeat:Fire(FRAME)
		Verify.expect(content.Size.X.Scale):toBe(1)
		Verify.expect(content.Size.X.Offset):toBe(-134)
		world.stop()
	end)

	scenario("keeps the pointer anchor through departure", function()
		local shown = Compose.cell(false)
		local world = labelled({ items = items(2), isPresented = shown, presentation = "menu" }, {})
		local trigger = world.get("Trigger", "TextButton")
		Nodes.fire(trigger.InputBegan, {
			UserInputType = world.engine.types.Enum.UserInputType.MouseButton2,
			Position = world.engine.types.Vector3.new(240, 180, 0),
		})
		local panel = Nodes.as(panelOf(world), "Frame")
		lay(world, panel, Vector2.new(20, 30), Vector2.new(500, 40), Vector2.new(280, 100))
		for _ = 1, 30 do
			world.engine.heartbeat:Fire(FRAME)
		end
		local x, y = panel.Position.X.Offset, panel.Position.Y.Offset
		shown:set(false)
		for _ = 1, 5 do
			Verify.expect(panel.Position.X.Offset):toBe(x)
			Verify.expect(panel.Position.Y.Offset):toBe(y)
			world.engine.heartbeat:Fire(FRAME)
		end
		world.stop()
	end)

	scenario("keeps the secondary-click anchor through dismissal motion", function()
		for _, route in { "action", "outside", "model", "disabled", "cancel" } do
			local shown, enabled = Compose.cell(false), Compose.cell(true)
			local ran: { string } = {}
			local world = labelled({
				items = items(2, ran),
				isPresented = shown,
				enabled = enabled,
				presentation = "menu",
			}, {})
			Nodes.fire(world.get("Trigger", "TextButton").InputBegan, {
				UserInputType = world.engine.types.Enum.UserInputType.MouseButton2,
				Position = world.engine.types.Vector3.new(240, 180, 0),
			})
			local panel = Nodes.as(panelOf(world), "Frame")
			lay(world, panel, Vector2.new(20, 30), Vector2.new(500, 40), Vector2.new(280, 100))
			for _ = 1, 30 do
				world.engine.heartbeat:Fire(FRAME)
			end
			Verify.expect(materialize.position(panel)):toBe(UDim2.fromOffset(240, 180))
			if route == "action" then
				Nodes.fire(world.get("row1", "TextButton", panel).Activated)
				Verify.expect(ran):toEqual({ "row1" })
			elseif route == "outside" then
				Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
			elseif route == "model" then
				shown:set(false)
			elseif route == "disabled" then
				enabled:set(false)
			else
				Nodes.fire(world.action("ModalBack").Pressed)
			end
			Verify.expect(shown:peek()):toBe(false)
			Verify.expect(not world.engine.environment.isAlive(panel)):toBe(false)
			for _ = 1, 30 do
				if world.engine.environment.isAlive(panel) then
					Verify.expect(materialize.position(panel)):toBe(UDim2.fromOffset(240, 180))
				end
				world.engine.heartbeat:Fire(FRAME)
			end
			Verify.expect(not world.engine.environment.isAlive(panel)):toBe(true)
			enabled:set(true)
			panel = open(world)
			lay(world, panel, Vector2.new(20, 30), Vector2.new(500, 40), Vector2.new(280, 100))
			for _ = 1, 30 do
				world.engine.heartbeat:Fire(FRAME)
			end
			Verify.expect(materialize.position(panel)):toBe(UDim2.fromOffset(20, 74))
			world.stop()
		end
	end)

	scenario("anchors a secondary-click menu at the pointer and resets to the trigger on activation", function()
		local shown = Compose.cell(false)
		local enabled = Compose.cell(true)
		local world = labelled({ items = items(2), isPresented = shown, enabled = enabled, presentation = "menu" })
		local trigger = world.get("Trigger", "TextButton")
		local caption = world.engine.new("TextLabel")
		caption.Parent = trigger
		Nodes.fire(caption.InputBegan, {
			UserInputType = world.engine.types.Enum.UserInputType.MouseButton2,
			Position = world.engine.types.Vector3.new(240, 180, 0),
		})
		local panel = Nodes.as(panelOf(world), "Frame")
		lay(world, panel, Vector2.new(20, 30), Vector2.new(500, 40), Vector2.new(280, 100))
		Verify.expect(panel.Position.X.Offset):toBe(240)
		Verify.expect(panel.Position.Y.Offset):toBe(180)
		shown:set(false)
		enabled:set(false)
		Nodes.fire(caption.InputBegan, {
			UserInputType = world.engine.types.Enum.UserInputType.MouseButton2,
			Position = world.engine.types.Vector3.new(300, 220, 0),
		})
		Verify.expect((shown:peek())):toBe(false)
		enabled:set(true)
		panel = open(world)
		lay(world, panel, Vector2.new(20, 30), Vector2.new(500, 40), Vector2.new(280, 100))
		Verify.expect(panel.Position.X.Offset):toBe(20)
		Verify.expect(panel.Position.Y.Offset):toBe(74)
		world.stop()
	end)

	scenario("attaches to the caller's trigger node and returns that same node without a wrapper", function()
		local authored: Instance? = nil
		local returned: Instance? = nil
		local ran: { string } = {}
		local world = worlds.new(function(UI, Host)
			local trigger = UI.Button "Opener" { label = "More" }
			local menu = UI.Menu {
				trigger = trigger,
				LayoutOrder = 3,
				items = items(2, ran),
			}
			authored, returned = trigger, menu
			return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), menu }
		end, { motionLevel = "none" })
		local opener = assert(authored)
		Verify.expect(returned):toBe(opener)
		Verify.expect(assert(opener.Parent).Name):toBe("S")
		Verify.expect(opener.Name):toBe("Opener")
		Verify.expect(world.get("Opener", "TextButton").LayoutOrder):toBe(3)
		Nodes.fire(world.get("Opener", "TextButton").Activated)
		local panel = Nodes.as(panelOf(world), "Frame")
		Verify.expect(panel ~= nil):toBe(true)
		Nodes.fire(world.get("row2", "TextButton", panel).Activated)
		Verify.expect(ran):toEqual({ "row2" })
		world.stop()
		local named = worlds.new(function(UI, Host)
			return Host.Frame {
				UI.Menu "Actions" {
					trigger = UI.Button "Opener" { label = "More" },
					items = items(1),
				},
			}
		end, { motionLevel = "none" })
		Verify.expect(named.get("Actions", "TextButton").ClassName):toBe("TextButton")
		Verify.expect((named.find("Opener"))):toBeNil()
		named.stop()
	end)

	scenario("fills each row title so a submenu chevron or check sits at the trailing edge", function()
		local plain: Facet.MenuCommand = { id = "plain", label = "Plain", onSelect = function() end }
		local leaf: Facet.MenuCommand = { id = "leaf", label = "Leaf", onSelect = function() end }
		local deeper: FixtureNavigationTypes.MenuSubmenu = { id = "deeper", label = "Deeper", children = { leaf } }
		local world = worlds.new(function(UI, Host)
			local spec: Facet.MenuSpec = {
				trigger = UI.Button "Opener" { label = "More" },
				items = { plain, deeper },
			}
			return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), UI.Menu(spec) }
		end, { motionLevel = "none" })
		Nodes.fire(world.get("Opener", "TextButton").Activated)
		local panel = Nodes.as(panelOf(world), "Frame")
		for _, id in { "plain", "deeper" } do
			local row = world.get(id, "TextButton", panel)
			local content = Nodes.maybe(row:FindFirstChild("Content"), "GuiObject")
			if content then
				local words = content:FindFirstChild("Captions") or content:FindFirstChild("Title")
				Verify.expect(words ~= nil and words:FindFirstChildWhichIsA("UIFlexItem") ~= nil):toBe(true)
				Verify.expect(content.Size.X.Scale):toBe(1)
			else
				Verify.expect(row.Text):toBe(if id == "plain" then "Plain" else "Deeper")
				Verify.expect(row.TextXAlignment):toBe(world.engine.types.Enum.TextXAlignment.Left)
				Verify.expect(row.Size.X.Scale):toBe(1)
				if id == "deeper" then
					local mark = Nodes.as(row:FindFirstChild("TrailingIcon"), "ImageLabel")
					Verify.expect(mark.AnchorPoint):toBe(Vector2.new(1, 0.5))
					Verify.expect(mark.Position.X.Scale):toBe(1)
					Verify.expect(mark.Position.X.Offset)
						:toBe(assert(row:FindFirstChildWhichIsA("UIPadding")).PaddingRight.Offset)
				end
			end
		end
		world.stop()
	end)
end
