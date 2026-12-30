--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	type Use = FixtureComposeTypes.Use
	local Navigation = require("../src/ui/navigation_types")
	local Compose = require("../src/vendor/compose/src/core")
	local pointerInput = require("./lib/pointer_input")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")
	type ReleaseSample = { name: string, distance: number, seconds: number, idle: number, expected: string }
	local samples: { ReleaseSample } = {
		{ name = "short flick", distance = 30, seconds = 0.02, idle = 0, expected = "four" },
		{ name = "slow long drag", distance = 180, seconds = 1, idle = 0, expected = "four" },
		{ name = "slow short drag", distance = 120, seconds = 1, idle = 0, expected = "three" },
		{ name = "stopped flick", distance = 30, seconds = 0.02, idle = 0.2, expected = "three" },
		{ name = "long flick cannot skip", distance = 600, seconds = 0.02, idle = 0, expected = "four" },
		{ name = "reverse flick", distance = -30, seconds = 0.02, idle = 0, expected = "two" },
		{ name = "native reverse velocity", distance = 180, seconds = 1, idle = 0, expected = "two" },
	}

	for _, initialFill in { false, true } do
		it(`retains Sheet content through hug and fill changes from {initialFill}`, {
			id = `native_navigation::Sheet reactive content::{initialFill}`,
			run = function(own)
				local roots: { VerifyRoblox.Instance } = {}
				local viewport = { X = 390, Y = 844 }
				local filled = Compose.cell(initialFill)
				local detent = Compose.cell(if initialFill then "window" else "hug")
				local world = setup(function(UI: FacetControls, Host: RobloxHost, engine, gui)
					local D2, E = engine.types.UDim2, engine.types.Enum
					engine.environment.fakeOn(gui, "GetInsetArea", function()
						return engine.types.Rect.new(0, 0, viewport.X, viewport.Y)
					end)
					return UI.Sheet {
						isPresented = Compose.cell(true),
						detent = detent,
						detents = { "hug", { id = "window", fraction = 0.9 } },
						placement = "center",
						title = "Details",
						content = function(): Instance
							return Host.Frame "RetainedBody" {
								BackgroundTransparency = 1,
								Size = function(use: Use): UDim2
									return D2.fromScale(1, if use(filled) then 1 else 0)
								end,
								AutomaticSize = function(use: Use): Enum.AutomaticSize
									return if use(filled) then E.AutomaticSize.None else E.AutomaticSize.Y
								end,
								Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder },
								Host.TextBox "Draft" { Size = D2.new(1, 0, 0, 160), Text = "Saved draft" },
								Host.TextButton "Action" {
									Size = D2.new(1, 0, 0, 48),
									Text = "Done",
									LayoutOrder = 1,
								},
							}
						end,
					}
				end, {
					motionLevel = "none",
					layout = {
						roots = function()
							return roots
						end,
						viewport = function()
							return viewport
						end,
					},
				})
				own(world.stop)
				table.insert(roots, VerifyRoblox.assertInstance(world.screen))
				local body: Frame = Nodes.as(find(world.screen, "RetainedBody"), "Frame")
				local draft: TextBox = Nodes.as(find(body, "Draft"), "TextBox")
				local action: TextButton = Nodes.as(find(body, "Action"), "TextButton")
				for _, nextFill in { initialFill, true, false, true, false } do
					viewport = if nextFill then { X = 844, Y = 390 } else { X = 390, Y = 844 }
					filled:set(nextFill)
					detent:set(if nextFill then "window" else "hug")
					for _ = 1, 90 do
						world.engine.environment.step(1 / 60)
					end
					local panel: Frame = Nodes.as(find(world.screen, "SheetPanel"), "Frame")
					local window: ScrollingFrame = Nodes.as(find(world.screen, "SheetContent"), "ScrollingFrame")
					local detail =
						`initialFill={initialFill} fill={nextFill} body={body.AbsoluteSize} window={window.AbsoluteWindowSize} panel={panel.AbsoluteSize}`
					expect(find(world.screen, "RetainedBody")):toBe(body)
					expect(find(body, "Draft")):toBe(draft)
					expect(find(body, "Action")):toBe(action)
					expect(draft.Text):toBe("Saved draft")
					if nextFill then
						expect(math.abs(body.AbsoluteSize.Y - (window.AbsoluteWindowSize.Y - 16)) <= 1):toBeTrueWith(
							detail
						)
					else
						expect(math.abs(body.AbsoluteSize.Y - 208) <= 1):toBeTrueWith(detail)
					end
					expect(
						action.AbsolutePosition.Y + action.AbsoluteSize.Y
							<= panel.AbsolutePosition.Y + panel.AbsoluteSize.Y + 1
					):toBeTrueWith(detail)
				end
			end,
		})
	end

	case("samples tab badge bounds after the layout property signal", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.TabView {
				selection = Compose.cell("one"),
				tabs = {
					{
						id = "one",
						label = "One",
						glyph = function()
							return Host.Frame {}
						end,
						badge = "9",
						content = UI.Text { text = "Body" },
					},
				},
			}
		end)
		local holder = Nodes.as(find(find(world.screen, "Seal"), "Corner"), "Frame")
		local badge = assert(holder:FindFirstChildWhichIsA("GuiObject"))
		local anchor = Nodes.as(assert(holder.Parent).Parent, "Frame")
		local before = anchor.Size
		world.engine.environment.poke(badge, "AbsoluteSize", world.engine.types.Vector2.new(120, 40))
		expect(anchor.Size):toBe(before)
		world.engine.heartbeat:Fire(0)
		expect(anchor.Size == before):toBe(false)
		world.stop()
	end)

	for _, sample in samples do
		it("PageView release " .. sample.name, {
			id = "native_navigation::page release::" .. sample.name,
			run = function()
				local chosen = Compose.cell("three")
				local world = setup(function(UI: FacetControls)
					local pages: { Navigation.Tab } = {}
					for _, id in { "one", "two", "three", "four", "five" } do
						table.insert(pages, { id = id, content = UI.Text { text = id } })
					end
					return UI.PageView {
						selection = chosen,
						pages = pages,
						indicatorPlacement = "overlay",
						scrollWheel = true,
					}
				end)
				local pages, V2, E =
					Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"),
					world.engine.types.Vector2,
					world.engine.types.Enum
				world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
				world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(1600, 160))
				local touch = world.engine.new("InputObject")
				world.engine.environment.poke(touch, "UserInputType", E.UserInputType.Touch)
				world.engine.environment.poke(touch, "UserInputState", E.UserInputState.Begin)
				world.engine.environment.poke(touch, "Position", world.engine.types.Vector3.zero)
				Nodes.fire(pages.InputBegan, touch)
				world.engine.environment.step(sample.seconds)
				pages.CanvasPosition = V2.new(640 + sample.distance, 0)
				if sample.name == "native reverse velocity" then
					world.engine.environment.fakeOn(pages, "GetScrollVelocity", function()
						return V2.new(-1200, 0)
					end)
				end
				world.engine.environment.step(sample.idle)
				touch.UserInputState = E.UserInputState.End
				expect(chosen:peek()):toBe("three")
				expect(Nodes.as(find(find(world.screen, "Indicators"), "three"), "TextButton"):HasTag("facet-selected")):toBe(
					true
				)
				expect(pages.CanvasPosition.X):toBe(640 + sample.distance)
				world.settle()
				expect(chosen:peek()):toBe(sample.expected)
				expect(
					Nodes.as(find(find(world.screen, "Indicators"), sample.expected), "TextButton")
						:HasTag("facet-selected")
				):toBe(true)
				expect(pages.CanvasPosition.X):toBe(
					if sample.expected == "four" then 960 elseif sample.expected == "two" then 320 else 640
				)
				world.stop()
				expect(world.engine.census().connections):toBe(0)
			end,
		})
	end

	it("PageView measures a release from the page in view when a contact stops a selection animation", {
		id = "native_navigation::page release::contact during selection animation",
		run = function()
			local chosen = Compose.cell("one")
			local created: { { goal: { CanvasPosition: Vector2 }, cancelled: number } } = {}
			local tweens = {
				Create = function(_, _instance: ScrollingFrame, _info: TweenInfo, goal: { CanvasPosition: Vector2 })
					local record = { goal = goal, cancelled = 0 }
					table.insert(created, record)
					return {
						Play = function() end,
						Cancel = function()
							record.cancelled += 1
						end,
					}
				end,
			}
			local world = setup(function(UI: FacetControls)
				local pages: { Navigation.Tab } = {}
				for _, id in { "one", "two", "three", "four" } do
					table.insert(pages, { id = id, content = UI.Text { text = id } })
				end
				return UI.PageView {
					selection = chosen,
					pages = pages,
					scrollWheel = true,
				}
			end, { tweens = tweens })
			local pages, V2, E =
				Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"),
				world.engine.types.Vector2,
				world.engine.types.Enum
			world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
			world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(1280, 160))
			expect(pages.CanvasPosition.X):toBe(0)
			chosen:set("two")
			expect(#created):toBe(1)
			expect(created[1].goal.CanvasPosition.X):toBe(320)
			pages.CanvasPosition = V2.new(100, 0)
			local touch = world.engine.new("InputObject")
			world.engine.environment.poke(touch, "UserInputType", E.UserInputType.Touch)
			world.engine.environment.poke(touch, "UserInputState", E.UserInputState.Begin)
			world.engine.environment.poke(touch, "Position", world.engine.types.Vector3.zero)
			Nodes.fire(pages.InputBegan, touch)
			expect(created[1].cancelled):toBe(1)
			expect(pages.CanvasPosition.X):toBe(100)
			world.engine.environment.step(0.02)
			pages.CanvasPosition = V2.new(130, 0)
			touch.UserInputState = E.UserInputState.End
			world.settle()
			expect(pages.CanvasPosition.X):toBe(320)
			expect(chosen:peek()):toBe("two")
			expect(Nodes.as(find(find(world.screen, "Indicators"), "two"), "TextButton"):HasTag("facet-selected")):toBe(
				true
			)
			world.stop()
			expect(world.engine.census().connections):toBe(0)
		end,
	})

	it("PageView interrupts a release snap and keeps the current contact position", {
		id = "native_navigation::page release::interruption",
		run = function()
			local chosen = Compose.cell("one")
			local world = setup(function(UI: FacetControls)
				return UI.PageView {
					selection = chosen,
					pages = {
						{ id = "one", content = UI.Text { text = "One" } },
						{ id = "two", content = UI.Text { text = "Two" } },
					},
				}
			end)
			local pages, V2, E =
				Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"),
				world.engine.types.Vector2,
				world.engine.types.Enum
			world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
			world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(640, 160))
			local touch = world.engine.new("InputObject")
			world.engine.environment.poke(touch, "UserInputType", E.UserInputType.Touch)
			world.engine.environment.poke(touch, "UserInputState", E.UserInputState.Begin)
			world.engine.environment.poke(touch, "Position", world.engine.types.Vector3.zero)
			Nodes.fire(pages.InputBegan, touch)
			world.engine.environment.step(0.02)
			pages.CanvasPosition = V2.new(40, 0)
			touch.UserInputState = E.UserInputState.End
			world.engine.environment.step(0.04)
			local interrupted = pages.CanvasPosition.X
			expect(interrupted > 40 and interrupted < 320):toBe(true)
			touch.UserInputState = E.UserInputState.Begin
			Nodes.fire(pages.InputBegan, touch)
			world.settle()
			expect(pages.CanvasPosition.X):toBe(interrupted)
			pages.CanvasPosition = V2.new(20, 0)
			world.engine.environment.step(0.2)
			touch.UserInputState = E.UserInputState.End
			world.settle()
			expect(pages.CanvasPosition.X):toBe(0)
			expect(chosen:peek()):toBe("one")
			world.stop()
		end,
	})

	it("PageView release stops horizontal mouse inertia at one page", {
		id = "native_navigation::page release::mouse inertia",
		run = function()
			local chosen = Compose.cell("one")
			local world = setup(function(UI: FacetControls)
				return UI.PageView {
					selection = chosen,
					scrollWheel = true,
					pages = {
						{ id = "one", content = UI.Text { text = "One" } },
						{ id = "two", content = UI.Text { text = "Two" } },
						{ id = "three", content = UI.Text { text = "Three" } },
					},
				}
			end, { pointer = true })
			local pages, V2, V3, E =
				Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"),
				world.engine.types.Vector2,
				world.engine.types.Vector3,
				world.engine.types.Enum
			world.engine.environment.poke(pages, "AbsoluteSize", V2.new(320, 160))
			world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
			world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(960, 160))
			local mouse = world.engine.new("InputObject")
			world.engine.environment.poke(mouse, "UserInputType", E.UserInputType.MouseButton1)
			world.engine.environment.poke(mouse, "UserInputState", E.UserInputState.Begin)
			world.engine.environment.poke(mouse, "Position", V3.new(200, 80, 0))
			pointerInput.mouse(assert(world.pointerHost), V2.new(200, 80))
			Nodes.fire(pages.InputBegan, mouse)
			world.engine.environment.step(0.02)
			pointerInput.mouse(assert(world.pointerHost), V2.new(50, 80))
			expect(pages.CanvasPosition.X):toBe(150)
			mouse.UserInputState = E.UserInputState.End
			world.settle()
			expect(pages.CanvasPosition.X):toBe(320)
			expect(chosen:peek()):toBe("two")
			world.settle()
			expect(pages.CanvasPosition.X):toBe(320)
			pages.CanvasPosition = V2.new(450, 0)
			world.engine.environment.step(0.25)
			world.settle()
			expect(pages.CanvasPosition.X):toBe(320)
			pages.CanvasPosition = V2.new(520, 0)
			world.engine.environment.step(0.25)
			world.settle()
			expect(pages.CanvasPosition.X):toBe(640)
			expect(chosen:peek()):toBe("three")
			world.stop()
		end,
	})

	it("PageView reduced motion settles on release and touch pauses automatic advance", {
		id = "native_navigation::page release::reduced motion and automatic advance",
		run = function()
			local chosen = Compose.cell("one")
			local world = setup(function(UI: FacetControls)
				return UI.PageView {
					selection = chosen,
					autoAdvanceSeconds = 0.1,
					pages = {
						{ id = "one", content = UI.Button "TouchCard" { label = "One" } },
						{ id = "two", content = UI.Text { text = "Two" } },
					},
				}
			end, { motionLevel = "none" })
			local pages, V2, E =
				Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"),
				world.engine.types.Vector2,
				world.engine.types.Enum
			world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
			world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(640, 160))
			local touch = world.engine.new("InputObject")
			world.engine.environment.poke(touch, "UserInputType", E.UserInputType.Touch)
			world.engine.environment.poke(touch, "UserInputState", E.UserInputState.Begin)
			world.engine.environment.poke(touch, "Position", world.engine.types.Vector3.zero)
			Nodes.fire(Nodes.as(find(world.screen, "TouchCard"), "TextButton").InputBegan, touch)
			world.engine.heartbeat:Fire(3)
			expect(chosen:peek()):toBe("one")
			pages.CanvasPosition = V2.new(200, 0)
			touch.UserInputState = E.UserInputState.End
			expect(chosen:peek()):toBe("two")
			expect(pages.CanvasPosition.X):toBe(320)
			world.engine.heartbeat:Fire(0.2)
			Nodes.fire(pages.MouseLeave, 0, 0)
			expect(chosen:peek()):toBe("two")
			world.engine.heartbeat:Fire(0.05)
			world.engine.heartbeat:Fire(0.1)
			expect(chosen:peek()):toBe("one")
			world.stop()
		end,
	})

	it("overlay indicators stay over the page and leave the footer empty", function()
		local chosen = Compose.cell("one")
		local world = setup(function(UI: FacetControls)
			return UI.PageView {
				selection = chosen,
				pages = {
					{ id = "one", content = UI.Text { text = "One" } },
					{ id = "two", content = UI.Text { text = "Two" } },
				},
				indicatorPlacement = "overlay",
				controls = false,
				summary = false,
			}
		end)
		local pages, dots, footer =
			Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"),
			Nodes.as(find(world.screen, "Indicators"), "Frame"),
			Nodes.as(find(world.screen, "Footer"), "Frame")
		expect(pages.Size.Y.Scale):toBe(1)
		expect(pages.Size.Y.Offset):toBe(0)
		expect(dots.Parent):toBe(pages.Parent)
		expect(dots.AnchorPoint.Y):toBe(1)
		expect(dots.Position.Y.Scale):toBe(1)
		expect(footer.Size.Y.Offset):toBe(0)
		world.engine.environment.poke(world.input, "TouchEnabled", true)
		for _, id in { "one", "two" } do
			local button = Nodes.as(find(dots, id), "TextButton")
			expect(button.Size.X.Offset):toBe(24)
			world.engine.environment.poke(button, "AbsoluteSize", world.engine.types.Vector2.new(24, 44))
			expect(button:FindFirstChild("TargetFloor")):toBe(nil)
			expect(find(button, "HitTop")):toBe(nil)
		end
		Nodes.fire(Nodes.as(find(dots, "two"), "TextButton").Activated)
		expect(chosen:peek()):toBe("two")
		world.stop()
	end)
end
