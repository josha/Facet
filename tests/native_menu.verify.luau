--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local exampleThemes = require("./lib/example_themes")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local NativeTypes = require("../src/ui/types")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type MenuItem = typeof(require("@repo/tools/typecheck/aliases").MenuItem)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")

	local materialize = require("./lib/materialize")
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose: ComposeModule = Facet.Compose
	local themes = require("../src/ui/themes")(Compose)
	local datatypes = require("./lib/native_engine").types
	local UDim2, UDim, Vector2 = datatypes.UDim2, datatypes.UDim, datatypes.Vector2

	local FRAME = 1 / 60

	local function items(count: number, log: { string }?): { Facet.MenuItem }
		local out: { Facet.MenuItem } = {}
		for index = 1, count do
			local row: Facet.MenuCommand = {
				id = `row{index}`,
				label = `Row {index}`,
				onSelect = function()
					if log then
						table.insert(log, `row{index}`)
					end
				end,
			}
			out[index] = row
		end
		return out
	end

	local NESTED = {
		{ id = "plain", label = "Plain", onSelect = function() end } :: MenuItem,
		{
			id = "adjust",
			label = "Adjust",
			children = {
				{ id = "head", label = "Head", onSelect = function() end },
				{ id = "body", label = "Body", onSelect = function() end },
			},
		} :: MenuItem,
		{ id = "skin", label = "Skin", onSelect = function() end } :: MenuItem,
	}

	local function labelled(spec: Facet.MenuSpec, options: ControlOptions?): worlds.World
		local fields = table.clone(spec)
		if fields.trigger == nil and fields.label == nil then
			fields.label = "Options"
		end
		return worlds.new(function(UI, Host)
			return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), UI.Menu "M"(fields) }
		end, options or { motionLevel = "none" })
	end

	local function panelOf(world: worlds.World)
		return world.get("MenuPanel", "Frame", world.screen.Parent)
	end

	local function modalOf(world: worlds.World, panel: Frame)
		local modal = panel.Parent
		while modal and modal.Parent and modal.Parent ~= world.screen and modal.Parent.ClassName ~= "ScreenGui" do
			modal = modal.Parent
		end
		return modal
	end

	local function lay(world: worlds.World, panel: Frame, at: Vector2, size: Vector2, panelSize: Vector2)
		local trigger = world.get("Trigger", "TextButton")
		world.engine.environment.poke(trigger, "AbsolutePosition", at)
		world.engine.environment.poke(trigger, "AbsoluteSize", size)
		world.engine.environment.poke(Nodes.as(modalOf(world, panel), "Frame"), "AbsoluteSize", Vector2.new(800, 600))
		world.engine.environment.poke(panel, "AbsoluteSize", panelSize)
	end

	local function open(world: worlds.World)
		Nodes.fire(world.get("Trigger", "TextButton").Activated)
		return panelOf(world)
	end

	verifyHarness:suite("native menu parity with main", function()
		verifyHarness:case("reuses successful font preparation across menu lifetimes", function(t)
			local prepare = require("../src/ui/font_readiness")
			local environment, pending = getfenv(prepare), {} :: { thread }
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
				local context = (
					{
						Compose = Compose,
						Host = world.Host,
						config = { services = { TextService = service } },
					} :: unknown
				) :: NativeTypes.Context
				local first = prepare(context, { node })
				Verify.expect(first()):toBe(false)
				Verify.expect(coroutine.resume(pending[1])):toBe(true)
				Verify.expect(first()):toBe(true)
				local second = prepare(context, { node })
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
		verifyHarness:case("a menu watches its trigger's surroundings only while it is open", {
			id = "native_menu::native menu parity with main::a menu watches its trigger's surroundings only while it is open",
			run = function()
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
			end,
		})
		verifyHarness:case("menu width follows icon content instead of the stretched row", {
			id = "native_menu::native menu parity with main::menu width follows icon content instead of the stretched row",
			run = function()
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
			end,
		})
		verifyHarness:case("keeps native row marks reactive across selection and icon states", {
			id = "native_menu::native menu parity with main::keeps native row marks reactive across selection and icon states",
			run = function()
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
			end,
		})
		verifyHarness:case("keeps live labels and actions when a plain row gains and loses a description", {
			id = "native_menu::native menu parity with main::keeps live labels and actions when a plain row gains and loses a description",
			run = function()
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
			end,
		})
		verifyHarness:case("keeps the stationary panel mask synchronized with its persistent child group", {
			id = "native_menu::native menu parity with main::keeps the stationary panel mask synchronized with its persistent child group",
			run = function()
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
			end,
		})

		verifyHarness:case("fades an authored sheet scrim with the menu entrance and departure", {
			id = "native_menu::native menu parity with main::fades an authored sheet scrim with the menu entrance and departure",
			run = function()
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
			end,
		})

		verifyHarness:case("keeps a menu sheet inside the device safe area of a full-screen overlay", {
			id = "native_menu::native menu parity with main::keeps a menu sheet inside the device safe area of a full-screen overlay",
			run = function()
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
				world.engine.environment.poke(
					Nodes.as(modalOf(world, panel), "Frame"),
					"AbsoluteSize",
					Vector2.new(389, 843)
				)
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local top = panel.Position.Y.Offset
				Verify.expect(top >= 47):toBe(true)
				Verify.expect(top + 433 <= 809):toBe(true)
				world.stop()
			end,
		})

		verifyHarness:case("fits a content-sized menu inside a narrow viewport", {
			id = "native_menu::native menu parity with main::fits a content-sized menu inside a narrow viewport",
			run = function()
				local world = labelled({ items = items(3), presentation = "menu" }, { motionLevel = "none" })
				local panel = Nodes.as(open(world), "Frame")
				world.engine.environment.poke(
					Nodes.as(modalOf(world, panel), "Frame"),
					"AbsoluteSize",
					Vector2.new(200, 600)
				)
				for _ = 1, 10 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect(panel.Size.X.Offset <= 184):toBe(true)
				world.stop()
			end,
		})

		verifyHarness:case("keeps row captions clear of the badge and shortcut accessories", {
			id = "native_menu::native menu parity with main::keeps row captions clear of the badge and shortcut accessories",
			run = function()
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
			end,
		})

		verifyHarness:case("keeps the pointer anchor through departure", {
			id = "native_menu::native menu parity with main::keeps the pointer anchor through departure",
			run = function()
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
			end,
		})

		verifyHarness:case("keeps the secondary-click anchor through dismissal motion", {
			id = "native_menu::native menu parity with main::keeps the secondary-click anchor through dismissal motion",
			run = function()
				for _, route in { "action", "outside", "model", "disabled", "cancel" } do
					local shown, enabled = Compose.cell(false), Compose.cell(true)
					local ran: { string } = {}
					local world = labelled({
						items = items(2, ran),
						isPresented = shown,
						enabled = enabled,
						presentation = "menu" :: "menu",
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
			end,
		})

		verifyHarness:case("anchors a secondary-click menu at the pointer and resets to the trigger on activation", {
			id = "native_menu::native menu parity with main::anchors a secondary-click menu at the pointer and resets to the trigger on activation",
			run = function()
				local shown = Compose.cell(false)
				local enabled = Compose.cell(true)
				local world =
					labelled({ items = items(2), isPresented = shown, enabled = enabled, presentation = "menu" })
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
			end,
		})

		verifyHarness:case("attaches to the caller's trigger node and returns that same node without a wrapper", {
			id = "native_menu::native menu parity with main::attaches to the caller's trigger node and returns that same node without a wrapper",
			run = function()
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
			end,
		})

		verifyHarness:case("fills each row title so a submenu chevron or check sits at the trailing edge", {
			id = "native_menu::native menu parity with main::fills each row title so a submenu chevron or check sits at the trailing edge",
			run = function()
				local plain: Facet.MenuCommand = { id = "plain", label = "Plain", onSelect = function() end }
				local leaf: Facet.MenuCommand = { id = "leaf", label = "Leaf", onSelect = function() end }
				local deeper: FixtureNavigationTypes.MenuSubmenu =
					{ id = "deeper", label = "Deeper", children = { leaf } }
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
			end,
		})

		verifyHarness:case("dims the page behind a menu presented as a sheet and not behind a panel", {
			id = "native_menu::native menu parity with main::dims the page behind a menu presented as a sheet and not behind a panel",
			run = function()
				local one: Facet.MenuCommand = { id = "one", label = "One", onSelect = function() end }
				local cases: { { presentation: "sheet" | "menu", dims: boolean } } = {
					{ presentation = "sheet", dims = true },
					{ presentation = "menu", dims = false },
				}
				for _, case in cases do
					local world = worlds.new(function(UI, Host)
						local spec: Facet.MenuSpec = {
							trigger = UI.Button "Opener" { label = "More" },
							presentation = case.presentation,
							items = { one },
						}
						return Host.Frame { Name = "S", Size = UDim2.fromOffset(800, 600), UI.Menu(spec) }
					end, { motionLevel = "none" })
					Nodes.fire(world.get("Opener", "TextButton").Activated)
					local panel = Nodes.as(panelOf(world), "Frame")
					world.engine.environment.poke(
						world.get("Opener", "TextButton"),
						"AbsolutePosition",
						Vector2.new(100, 100)
					)
					world.engine.environment.poke(
						world.get("Opener", "TextButton"),
						"AbsoluteSize",
						Vector2.new(200, 40)
					)
					world.engine.environment.poke(
						Nodes.as(modalOf(world, panel), "Frame"),
						"AbsoluteSize",
						Vector2.new(800, 600)
					)
					world.engine.environment.poke(panel, "AbsoluteSize", Vector2.new(220, 140))
					world.engine.heartbeat:Fire(FRAME)
					world.engine.heartbeat:Fire(FRAME)
					local catcher = world.get("Scrim", "ScrollingFrame")
					Verify.expect(`{case.presentation}: {catcher.BackgroundTransparency < 1}`)
						:toBe(`{case.presentation}: {case.dims}`)
					world.stop()
				end
			end,
		})

		verifyHarness:case("calls onOpen and onClose once for each open and each close on every route", {
			id = "native_menu::native menu parity with main::calls onOpen and onClose once for each open and each close on every route",
			run = function()
				local log: { string } = {}
				local presented = Compose.cell(false)
				local world = labelled({
					items = NESTED,
					isPresented = presented,
					presentation = "menu" :: "menu",
					onOpen = function()
						table.insert(log, "open")
					end,
					onClose = function()
						table.insert(log, "close")
					end,
				})
				Verify.expect(log):toEqual({})
				open(world)
				Nodes.fire(world.get("skin", "TextButton", panelOf(world)).Activated)
				Verify.expect(log):toEqual({ "open", "close" })
				open(world)
				Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
				Verify.expect(log):toEqual({ "open", "close", "open", "close" })
				presented:set(true)
				Verify.expect(log):toEqual({ "open", "close", "open", "close", "open" })
				Nodes.fire(world.get("Trigger", "TextButton").Activated)
				Verify.expect(#log):toBe(5)
				world.gui.SelectedObject = world.get("adjust", "TextButton", panelOf(world))
				Nodes.fire(world.action("ModalBack").Pressed)
				Verify.expect(log):toEqual({ "open", "close", "open", "close", "open", "close" })
				Verify.expect((presented:peek())):toBe(false)
				presented:set(true)
				world.stop()
				Verify.expect(log[#log]):toBe("close")
				Verify.expect(#log):toBe(8)
			end,
		})

		verifyHarness:case("grows a Back row only in the sheet and shows the open path on the parent level", {
			id = "native_menu::native menu parity with main::grows a Back row only in the sheet and shows the open path on the parent level",
			run = function()
				for _, presentation in { "menu", "sheet" } :: { "menu" | "sheet" } do
					local world = labelled({ presentation = presentation :: "menu" | "sheet", items = NESTED })
					local panel = Nodes.as(open(world), "Frame")
					Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
					Verify.expect(`{presentation} {world.find("Back", panel) ~= nil}`)
						:toBe(`{presentation} {presentation == "sheet"}`)
					if presentation == "menu" then
						local parent = world.get("AncestorMenu", "ScrollingFrame", world.screen.Parent)
						local row = world.get("adjust", "TextButton", parent)
						Verify.expect((row:HasTag("facet-selected"))):toBe(true)
						Verify.expect((world.get("skin", "TextButton", parent):HasTag("facet-selected"))):toBe(false)
						Verify.expect(
							Nodes.as(world.get("skin", "TextButton", parent):FindFirstChild("Hairline"), "Frame").Visible
						)
							:toBe(true)
						for _, id in { "plain", "adjust", "skin" } do
							local button = world.get(id, "TextButton", parent)
							local content = button:FindFirstChild("Content")
							local alignment = if content
								then assert(content:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment
								else button.TextXAlignment
							Verify.expect(`{id} {alignment.Name}`):toBe(`{id} Left`)
						end
					end
					world.stop()
				end
			end,
		})

		verifyHarness:case("insets an open ancestor level by the current theme's space.xs, following a theme swap", {
			id = "native_menu::native menu parity with main::insets an open ancestor level by the current theme's space.xs, following a theme swap",
			run = function()
				local theme = Compose.cell(themes.neutralPackage())
				local world = labelled(
					{ presentation = "menu" :: "menu", items = NESTED },
					{ motionLevel = "none", theme = theme }
				)
				local panel = Nodes.as(open(world), "Frame")
				Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
				local parent = world.get("AncestorMenu", "ScrollingFrame", world.screen.Parent)
				local padding = assert(parent:FindFirstChildWhichIsA("UIPadding"))
				Verify.expect(padding.PaddingLeft.Offset):toBe(theme:peek().metrics.space.xs)
				local roomy = themes.neutralPackage()
				roomy.metrics.space.xs = 10
				theme:set(roomy)
				Verify.expect(`{padding.PaddingLeft.Offset} {padding.PaddingTop.Offset}`):toBe("10 10")
				world.stop()
			end,
		})

		verifyHarness:case("a skinned panel sizes to its rows plus the art carve and keeps them in its content box", {
			id = "native_menu::native menu parity with main::a skinned panel sizes to its rows plus the art carve and keeps them in its content box",
			run = function()
				for _, name in { "pixel_quest", "fantasy_ornate" } do
					local package = exampleThemes.build(name, Facet.themes)
					local insets = assert(assert(package.chrome).panel.contentInsets)
					local carve = {
						left = assert(insets.left),
						right = assert(insets.right),
						top = assert(insets.top),
						bottom = assert(insets.bottom),
					}
					for _, count in { 3, 30 } do
						local world = labelled(
							{ items = items(count), presentation = "menu" :: "menu" },
							{ theme = package }
						)
						local panel = Nodes.as(open(world), "Frame")
						lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 200))
						local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
						world.engine.environment.poke(rows, "AbsoluteSize", Vector2.new(220, count * 44))
						local padding = assert(panel:FindFirstChildWhichIsA("UIPadding"))
						Verify.expect(
							`{padding.PaddingLeft.Offset} {padding.PaddingTop.Offset} {padding.PaddingRight.Offset} {padding.PaddingBottom.Offset}`
						):toBe(`{carve.left} {carve.top} {carve.right} {carve.bottom}`)
						local at: GuiObject = Nodes.as(rows.Parent, "ScrollingFrame")
						while at ~= panel do
							if at ~= rows.Parent or at:IsA("ScrollingFrame") then
								Verify.expect(`{at.Name} {at.Size} {at.Position}`)
									:toBe(`{at.Name} {UDim2.fromScale(1, 1)} {UDim2.new()}`)
							end
							at = Nodes.as(at.Parent, "GuiObject")
						end
						local want = math.min(count * 44 + carve.top + carve.bottom, 600 - 24)
						Verify.expect(`{name} {count} {panel.Size.Y.Offset}`):toBe(`{name} {count} {want}`)
						Verify.expect(panel.Size.X.Offset):toBe(220 + carve.left + carve.right)
						world.stop()
					end
				end
			end,
		})

		verifyHarness:case("a panel on a live theme without an art carve keeps its rows in its content box", {
			id = "native_menu::native menu parity with main::a panel on a live theme without an art carve keeps its rows in its content box",
			run = function()
				for _, presentation in { "menu", "sheet" } do
					for _, count in { 1, 30 } do
						local world = labelled(
							{ items = items(count), presentation = presentation },
							{ theme = Compose.cell(themes.neutralPackage()), motionLevel = "none" }
						)
						local panel = Nodes.as(open(world), "Frame")
						lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 200))
						local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
						world.engine.environment.poke(rows, "AbsoluteSize", Vector2.new(220, count * 44 + 16))
						local padding = assert(panel:FindFirstChildWhichIsA("UIPadding"))
						local vertical = if padding then padding.PaddingTop.Offset + padding.PaddingBottom.Offset else 0
						local horizontal = if padding
							then padding.PaddingLeft.Offset + padding.PaddingRight.Offset
							else 0
						local want = math.min(count * 44 + 16, 600 - 24)
						Verify.expect(`{presentation} {count} {panel.Size.Y.Offset - vertical}`)
							:toBe(`{presentation} {count} {want}`)
						Verify.expect(`{presentation} {count} {horizontal}`):toBe(`{presentation} {count} 0`)
						world.stop()
					end
				end
			end,
		})

		verifyHarness:case(
			"a 300-row sheet level cross-fades through a window-sized group, never one as tall as its rows",
			{
				id = "native_menu::native menu parity with main::a 300-row sheet level cross-fades through a window-sized group, never one as tall as its rows",
				run = function()
					local world = labelled({
						items = { { id = "big", label = "Big", children = items(300) } },
						presentation = "sheet" :: "sheet",
					}, {})
					local panel = Nodes.as(open(world), "Frame")
					lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(776, 200))
					for _ = 1, 40 do
						world.engine.heartbeat:Fire(FRAME)
					end
					Nodes.fire(world.get("big", "TextButton", panel).Activated)
					for _ = 1, 3 do
						world.engine.heartbeat:Fire(FRAME)
					end
					local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
					local scroller = Nodes.as(panel:FindFirstChild("MenuScroll", true), "ScrollingFrame")
					local fading = 0
					for _, node in panel:GetDescendants() do
						if node:IsA("CanvasGroup") then
							Verify.expect((node:IsDescendantOf(scroller))):toBe(false)
							if rows:IsDescendantOf(node) then
								Verify.expect(node.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
								Verify.expect(node.Size):toBe(UDim2.fromScale(1, 1))
								fading += 1
							end
						end
					end
					Verify.expect(fading >= 1):toBe(true)
					world.stop()
				end,
			}
		)

		verifyHarness:case("fades each stationary level in and dips out faster", {
			id = "native_menu::native menu parity with main::fades each stationary level in and dips out faster",
			run = function()
				local world = labelled(
					{ edge = "top" :: "top", align = "end" :: "end", items = NESTED, presentation = "menu" :: "menu" },
					{}
				)
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(300, 300), Vector2.new(200, 40), Vector2.new(220, 200))
				local scale = materialize.of(panel)
				local group = world.get("MenuGroup", "Frame", panel)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect((fadeKit.of(group))):toBe(1)
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect(fadeKit.of(group) > 0):toBe(true)
				local shrink = 1 - scale.Scale
				Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(280 + 220 * shrink, 1)
				Verify.expect(materialize.position(panel).Y.Offset):toBeCloseTo(96 + 200 * shrink, 2)
				local enter = 2
				while fadeKit.of(group) > 0 and enter < 60 do
					world.engine.heartbeat:Fire(FRAME)
					enter += 1
				end
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(280, 96))
				Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect((fadeKit.of(group))):toBe(1)
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect(fadeKit.of(group) > 0):toBe(true)
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect(scale.Scale):toBe(1)
				Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
				local exit, cleared = 0, 0
				while world.engine.environment.isAlive(panel) and exit < 60 do
					world.engine.heartbeat:Fire(FRAME)
					exit += 1
					if cleared == 0 and fadeKit.of(group) >= 0.95 then
						cleared = exit
					end
				end
				local timing = assert(require("../src/ui/themes")(Compose).neutralPackage().metrics.motion.menu)
				Verify.expect(timing.exit < timing.enter):toBe(true)
				Verify.expect(exit > 0 and exit <= math.ceil(timing.exit / FRAME) + 1):toBe(true)
				Verify.expect(cleared < enter - 2):toBe(true)
				Verify.expect(`clear {cleared} exit {exit} early {cleared > 0 and cleared < exit}`)
					:toBe(`clear {cleared} exit {exit} early true`)
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect((not world.engine.environment.isAlive(panel))):toBe(true)
				world.stop()
			end,
		})

		verifyHarness:case("keeps default trailing and centered panels at their final anchor through the fade", {
			id = "native_menu::native menu parity with main::keeps default trailing and centered panels at their final anchor through the fade",
			run = function()
				for
					_,
					case: {
					edge: "trailing" | "bottom" | nil,
					align: "start" | "center" | nil,
					pivot: typeof(Vector2.new(0, 0)) | typeof(Vector2.new(110, 0)),
					at: typeof(Vector2.new(100, 144)) | typeof(Vector2.new(304, 100)) | typeof(Vector2.new(90, 144)),
				}
				in
					{
						{ edge = nil, align = nil, pivot = Vector2.new(0, 0), at = Vector2.new(100, 144) },
						{
							edge = "trailing" :: "trailing",
							align = "start" :: "start",
							pivot = Vector2.new(0, 0),
							at = Vector2.new(304, 100),
						},
						{
							edge = "bottom" :: "bottom",
							align = "center" :: "center",
							pivot = Vector2.new(110, 0),
							at = Vector2.new(90, 144),
						},
					} :: {
						{
							edge: "trailing" | "bottom" | nil,
							align: "start" | "center" | nil,
							pivot: typeof(Vector2.new(0, 0)) | typeof(Vector2.new(110, 0)),
							at: typeof(Vector2.new(100, 144))
								| typeof(Vector2.new(304, 100))
								| typeof(Vector2.new(90, 144)),
						}
					}
				do
					local world = labelled({ edge = case.edge, align = case.align, items = items(3) }, {})
					local panel = Nodes.as(open(world), "Frame")
					lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 200))
					world.engine.heartbeat:Fire(FRAME)
					world.engine.heartbeat:Fire(FRAME)
					local shrink = 1 - materialize.of(panel).Scale
					Verify.expect(shrink):toBe(0)
					Verify.expect(materialize.position(panel).X.Offset)
						:toBeCloseTo(case.at.X + case.pivot.X * shrink, 1)
					Verify.expect(materialize.position(panel).Y.Offset)
						:toBeCloseTo(case.at.Y + case.pivot.Y * shrink, 1)
					world.stop()
				end
			end,
		})

		verifyHarness:case("removes the travel under reduced motion for the panel and each submenu level", {
			id = "native_menu::native menu parity with main::removes the travel under reduced motion for the panel and each submenu level",
			run = function()
				local world = labelled({ items = NESTED, presentation = "menu" :: "menu" })
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 200))
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(materialize.of(panel).Scale):toBe(1)
				Verify.expect((fadeKit.of(world.get("MenuGroup", "Frame", panel)))):toBe(0)
				Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
				Verify.expect(materialize.of(panel).Scale):toBe(1)
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(materialize.of(panel).Scale):toBe(1)
				Verify.expect((fadeKit.of(world.get("MenuGroup", "Frame", panel)))):toBe(0)
				world.stop()
			end,
		})

		verifyHarness:case("follows a trigger that moves while the menu is open", {
			id = "native_menu::native menu parity with main::follows a trigger that moves while the menu is open",
			run = function()
				local world = labelled({ items = items(3) })
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 200))
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(100, 144))
				world.engine.environment.poke(
					world.get("Trigger", "TextButton"),
					"AbsolutePosition",
					Vector2.new(260, 180)
				)
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(260, 224))
				world.engine.environment.poke(
					world.get("Trigger", "TextButton"),
					"AbsolutePosition",
					Vector2.new(260, 500)
				)
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(260, 296))
				world.stop()
			end,
		})

		verifyHarness:case("keeps a tall centered calendar menu inside the viewport when neither anchor side fits", {
			id = "native_menu::native menu parity with main::keeps a tall centered calendar menu inside the viewport when neither anchor side fits",
			run = function()
				for _, align in { "center", "end" } do
					local world = labelled({ edge = "bottom", align = align, items = items(12) })
					local panel = Nodes.as(open(world), "Frame")
					lay(world, panel, Vector2.new(496, 187), Vector2.new(220, 40), Vector2.new(220, 536))
					world.engine.environment.poke(
						Nodes.as(modalOf(world, panel), "Frame"),
						"AbsoluteSize",
						Vector2.new(1914, 701)
					)
					local position = materialize.position(panel)
					Verify.expect(position.Y.Offset >= 8):toBe(true)
					Verify.expect(position.Y.Offset + 536 <= 701 - 8):toBe(true)
					Verify.expect(position.Y.Offset):toBe(157)
					world.stop()
				end
			end,
		})

		verifyHarness:case("clamps the panel inside the GuiService inset when its screen ignores the inset", {
			id = "native_menu::native menu parity with main::clamps the panel inside the GuiService inset when its screen ignores the inset",
			run = function()
				local world = labelled({ edge = "top" :: "top", items = items(3) })
				world.screen.IgnoreGuiInset = true
				world.engine.environment.fakeOn(world.gui, "GetGuiInset", function()
					return Vector2.new(40, 58), Vector2.new(24, 34)
				end)
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(10, 20), Vector2.new(60, 40), Vector2.new(220, 200))
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(48, 66))
				lay(world, panel, Vector2.new(700, 400), Vector2.new(60, 40), Vector2.new(220, 200))
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(800 - 24 - 8 - 220, 196))
				world.engine.environment.poke(
					world.get("Trigger", "TextButton"),
					"AbsolutePosition",
					Vector2.new(300, 560)
				)
				Verify.expect(materialize.position(panel).Y.Offset + 200 <= 600 - 34 - 8):toBe(true)
				world.stop()
				local plain = labelled({ edge = "top" :: "top", items = items(3) })
				plain.engine.environment.fakeOn(plain.gui, "GetGuiInset", function()
					return Vector2.new(40, 58), Vector2.new(24, 34)
				end)
				local inside = Nodes.as(open(plain), "Frame")
				lay(plain, inside, Vector2.new(10, 20), Vector2.new(60, 40), Vector2.new(220, 200))
				Verify.expect((materialize.position(inside))):toBe(UDim2.fromOffset(10, 64))
				plain.stop()
			end,
		})

		verifyHarness:case("a menu shown as a sheet slides up from below the layer and never scales", {
			id = "native_menu::native menu parity with main::a menu shown as a sheet slides up from below the layer and never scales",
			run = function()
				local world = labelled({ items = items(3), presentation = "sheet" :: "sheet" }, {})
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(776, 200))
				for _ = 1, 3 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local scale = materialize.of(panel)
				Verify.expect(scale.Scale):toBe(1)
				local early = materialize.position(panel).Y.Offset
				for _ = 1, 40 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local rest = materialize.position(panel).Y.Offset
				Verify.expect(early > rest):toBe(true)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect(rest):toBe(600 - 200 - 12)
				world.stop()
			end,
		})

		verifyHarness:case("a sheet menu level change cross-fades its rows while they slide", {
			id = "native_menu::native menu parity with main::a sheet menu level change cross-fades its rows while they slide",
			run = function()
				local world = labelled({ items = NESTED, presentation = "sheet" :: "sheet" }, {})
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(776, 200))
				for _ = 1, 40 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
				for _ = 1, 3 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local rows = world.get("MenuLevel", "Frame", panel)
				Verify.expect(fadeKit.of(rows) > 0):toBe(true)
				for _ = 1, 30 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect((fadeKit.of(rows))):toBe(0)
				world.stop()
			end,
		})

		verifyHarness:case("a pointer submenu and its parent keep their final anchor while fading", {
			id = "native_menu::native menu parity with main::a pointer submenu and its parent keep their final anchor while fading",
			run = function()
				local world = labelled({ items = NESTED, presentation = "menu" :: "menu" }, {})
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 132))
				for _ = 1, 40 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local adjust = world.get("adjust", "TextButton", panel)
				world.engine.environment.poke(
					adjust,
					"AbsolutePosition",
					Vector2.new(panel.AbsolutePosition.X, panel.AbsolutePosition.Y + 44)
				)
				Nodes.fire(adjust.Activated)
				for _ = 1, 3 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local scale = materialize.of(panel)
				Verify.expect(scale.Scale):toBe(1)
				local shrink = 1 - scale.Scale
				Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(100 + 288, 1)
				Verify.expect(materialize.position(panel).Y.Offset):toBeCloseTo(144 + 44 * shrink, 1)
				for _ = 1, 40 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Nodes.fire(world.action("MenuLeft").Pressed)
				Verify.expect(world.get("adjust", "TextButton", panel) ~= nil):toBe(true)
				for _ = 1, 3 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Verify.expect(scale.Scale):toBe(1)
				shrink = 1 - scale.Scale
				Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(100 + 220 * shrink, 2)
				Verify.expect(materialize.position(panel).X.Offset):toBeCloseTo(100, 1)
				world.stop()
			end,
		})

		verifyHarness:case("each level keeps its final anchor through Back and the root departure", {
			id = "native_menu::native menu parity with main::each level keeps its final anchor through Back and the root departure",
			run = function()
				type Item = Facet.MenuItem<string>
				local function leaf(id: string): Item
					return { id = id, label = id, onSelect = function() end }
				end
				local inner: Item = { id = "b", label = "B", children = { leaf("p"), leaf("q") } }
				local deep: { Item } = {
					leaf("plain"),
					{ divider = true },
					{
						id = "Divider",
						label = "More",
						children = {
							leaf("x"),
							leaf("y"),
							inner,
						},
					},
				}
				local world = labelled({ items = deep, presentation = "menu" :: "menu" }, {})
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 132))
				local function settle()
					for _ = 1, 40 do
						world.engine.heartbeat:Fire(FRAME)
					end
				end
				settle()
				local scale = materialize.of(panel)
				local more = world.get("Divider", "Frame", panel)
				for _, node in panel:GetDescendants() do
					if node.Name == "Divider" and node:IsA("GuiButton") then
						more = node
					end
				end
				world.engine.environment.poke(
					more,
					"AbsolutePosition",
					Vector2.new(panel.AbsolutePosition.X, panel.AbsolutePosition.Y + 10)
				)
				Nodes.fire(more.Activated)
				settle()
				local b = world.get("b", "TextButton", panel)
				world.engine.environment.poke(
					b,
					"AbsolutePosition",
					Vector2.new(panel.AbsolutePosition.X, panel.AbsolutePosition.Y + 120)
				)
				Nodes.fire(b.Activated)
				settle()
				Nodes.fire(world.action("MenuLeft").Pressed)
				for _ = 1, 2 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local shrink = 1 - scale.Scale
				Verify.expect(shrink):toBe(0)
				local top = materialize.position(panel).Y.Offset
				settle()
				Verify.expect(math.abs(top - (materialize.position(panel).Y.Offset + 120 * shrink)) < 1.5):toBe(true)
				Nodes.fire(world.action("MenuLeft").Pressed)
				for _ = 1, 3 do
					world.engine.heartbeat:Fire(FRAME)
				end
				shrink = 1 - scale.Scale
				Verify.expect(shrink):toBe(0)
				top = materialize.position(panel).Y.Offset
				settle()
				Verify.expect(math.abs(top - (materialize.position(panel).Y.Offset + 10 * shrink)) < 1.5):toBe(true)
				local rest = materialize.position(panel).X.Offset
				Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect(materialize.position(panel).X.Offset):toBe(rest)
				world.stop()
			end,
		})

		verifyHarness:case("a level change during the exit does not re-measure or restart the fade", {
			id = "native_menu::native menu parity with main::a level change during the exit does not re-measure or restart the fade",
			run = function()
				local list = Compose.cell(NESTED)
				local theme = themes.neutralPackage()
				theme.metrics.motion.menu = { enter = 0.15, exit = 0.1 }
				local world = labelled({ items = list, presentation = "menu" :: "menu" }, { theme = theme })
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(220, 132))
				for _ = 1, 40 do
					world.engine.heartbeat:Fire(FRAME)
				end
				Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
				for _ = 1, 40 do
					world.engine.heartbeat:Fire(FRAME)
				end
				local scale = materialize.of(panel)
				Nodes.fire(world.get("DismissTarget", "TextButton", world.screen.Parent).Activated)
				world.engine.heartbeat:Fire(FRAME)
				local group = world.get("MenuGroup", "Frame", panel)
				local leaving = fadeKit.of(group)
				local size, position = panel.Size, panel.Position
				Verify.expect(leaving > 0):toBe(true)
				list:set({ NESTED[1], NESTED[3] })
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(scale.Scale):toBe(1)
				Verify.expect(fadeKit.of(group) >= leaving and fadeKit.of(group) < 1):toBe(true)
				Verify.expect(panel.Size):toBe(size)
				Verify.expect(panel.Position):toBe(position)
				world.stop()
			end,
		})

		verifyHarness:case("bounds a sheet by the inset at the bottom and the sides", {
			id = "native_menu::native menu parity with main::bounds a sheet by the inset at the bottom and the sides",
			run = function()
				local world = labelled({ presentation = "sheet" :: "sheet", items = items(3) })
				world.screen.IgnoreGuiInset = true
				world.engine.environment.fakeOn(world.gui, "GetGuiInset", function()
					return Vector2.new(40, 58), Vector2.new(24, 34)
				end)
				local panel = Nodes.as(open(world), "Frame")
				lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(736, 200))
				world.engine.heartbeat:Fire(FRAME)
				world.engine.heartbeat:Fire(FRAME)
				Verify.expect(panel.Size.X.Offset):toBe(-24 - 40 - 24)
				Verify.expect((materialize.position(panel))):toBe(UDim2.fromOffset(52, 600 - 34 - 200 - 12))
				world.stop()
			end,
		})

		for _, reduced in { false, true } do
			verifyHarness:case(`slides sheet submenus forward on entry and backward on Back; reduced={reduced}`, {
				id = "native_menu::"
					.. "native menu parity with main"
					.. "::"
					.. `slides sheet submenus forward on entry and backward on Back; reduced={reduced}`,
				run = function()
					local world = labelled(
						{ presentation = "sheet" :: "sheet", items = NESTED },
						{ motionLevel = if reduced then "none" else "normal" }
					)
					local panel = Nodes.as(open(world), "Frame")
					lay(world, panel, Vector2.new(100, 100), Vector2.new(200, 40), Vector2.new(776, 200))
					for _ = 1, 30 do
						world.engine.heartbeat:Fire(FRAME)
					end
					local rows = Nodes.as(panel:FindFirstChild("MenuRows", true), "Frame")
					Verify.expect(rows.Position.X.Offset):toBe(0)
					Nodes.fire(world.get("adjust", "TextButton", panel).Activated)
					world.engine.heartbeat:Fire(FRAME)
					world.engine.heartbeat:Fire(FRAME)
					local forward = rows.Position.X.Offset
					Verify.expect(if reduced then forward == 0 else forward > 0):toBe(true)
					world.engine.heartbeat:Fire(FRAME)
					Verify.expect(if reduced then true else rows.Position.X.Offset < forward):toBe(true)
					for _ = 1, 30 do
						world.engine.heartbeat:Fire(FRAME)
					end
					Verify.expect(rows.Position.X.Offset):toBe(0)
					Nodes.fire(world.get("Back", "TextButton", panel).Activated)
					local backward = rows.Position.X.Offset
					Verify.expect(if reduced then backward == 0 else backward < 0):toBe(true)
					for _ = 1, 30 do
						world.engine.heartbeat:Fire(FRAME)
					end
					Verify.expect(rows.Position.X.Offset):toBe(0)
					Verify.expect(world.get("adjust", "TextButton", panel) ~= nil):toBe(true)
					world.stop()
				end,
			})
		end
	end)
end
