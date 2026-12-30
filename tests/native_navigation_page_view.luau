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
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	for _, initialScale in { 1, 4 / 3, 2 } do
		it(`keeps five pages inside the viewport from scale {initialScale} through mounted scale changes`, {
			id = `native_navigation::PageView scale::five pages from {initialScale}`,
			limitations = {
				"Computed layout and UDim rounding do not prove native Studio pixel rounding or physical input.",
				"The computed fixture starts on the first page before navigation; non-first initial selection uses supplied native geometry in separate cases.",
			},
			run = function(own)
				local roots: { VerifyRoblox.Instance } = {}
				local selection = Compose.cell("one")
				local scale = Compose.cell(initialScale)
				local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
					local pages: { Navigation.Tab } = {}
					for _, id in { "one", "two", "three", "four", "five" } do
						table.insert(pages, {
							id = id,
							content = Host.Frame(`Body-{id}`) {
								Size = engine.types.UDim2.fromScale(1, 1),
								UI.Button(`Focus-{id}`) {
									label = id,
									Size = engine.types.UDim2.fromOffset(80, 44),
									Position = engine.types.UDim2.fromScale(0.5, 0.5),
								},
							},
						})
					end
					return Host.Frame "Stage" {
						Size = function(use: Use): UDim2
							return engine.types.UDim2.fromScale(1 / use(scale), 1 / use(scale))
						end,
						Host.UIScale { Scale = scale },
						UI.PageView { selection = selection, pages = pages },
					}
				end, {
					motionLevel = "none",
					layout = {
						roots = function()
							return roots
						end,
						viewport = function()
							return { X = 1072, Y = 600 }
						end,
					},
				})
				own(world.stop)
				table.insert(roots, VerifyRoblox.assertInstance(world.screen))
				local pages: ScrollingFrame = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
				local function settleLayout()
					for _ = 1, 60 do
						world.engine.environment.step(1 / 60)
					end
				end
				settleLayout()
				selection:set("four")
				settleLayout()
				for _, nextScale in { initialScale, 1, 4 / 3, 2 } do
					local retained = selection:peek()
					scale:set(nextScale)
					settleLayout()
					expect(selection:peek()):toBe(retained)
					for _, id in { "four", "five", "three" } do
						selection:set(id)
						settleLayout()
						local body: Frame = Nodes.as(find(pages, `Body-{id}`), "Frame")
						local focus: GuiObject = Nodes.as(find(body, `Focus-{id}`), "TextButton")
						local left = pages.AbsolutePosition.X
						local right = left + pages.AbsoluteWindowSize.X
						local detail =
							`scale {nextScale}, page {id}, scroll {pages.CanvasPosition}, window {pages.AbsoluteWindowSize}, body {body.AbsolutePosition} {body.AbsoluteSize}, focus {focus.AbsolutePosition} {focus.AbsoluteSize}`
						expect(selection:peek()):toBe(id)
						expect(pages.CanvasPosition.X > 0):toBeTrueWith(detail)
						expect(math.abs(pages.AbsoluteWindowSize.X - 1072) < 0.01):toBeTrueWith(detail)
						for _, node in { body, focus } do
							expect(node.AbsolutePosition.X >= left - 0.01):toBeTrueWith(detail)
							expect(node.AbsolutePosition.X + node.AbsoluteSize.X <= right + 0.01):toBeTrueWith(detail)
							expect(node.AbsolutePosition.Y >= pages.AbsolutePosition.Y - 0.01):toBeTrueWith(detail)
							expect(
								node.AbsolutePosition.Y + node.AbsoluteSize.Y
									<= pages.AbsolutePosition.Y + pages.AbsoluteWindowSize.Y + 0.01
							):toBeTrueWith(detail)
						end
					end
				end
			end,
		})
	end

	for _, sample in { { scale = 1, canvas = 5360 }, { scale = 4 / 3, canvas = 5358 }, { scale = 2, canvas = 5360 } } do
		it(`accepts the five-page canvas at scale {sample.scale} and scrolls once per forward and back command`, {
			id = `native_navigation::PageView scale::rounded canvas and single navigation at {sample.scale}`,
			limitations = {
				"The fixture supplies the host's measured canvas; it does not calculate Studio rasterization.",
			},
			run = function(own)
				local selection = Compose.cell("four")
				local world = setup(function(UI: FacetControls, Host: RobloxHost)
					local pages: { Navigation.Tab } = {}
					for _, id in { "one", "two", "three", "four", "five" } do
						table.insert(pages, { id = id, content = Host.Frame {} })
					end
					return Host.Frame {
						Host.UIScale { Scale = sample.scale },
						UI.PageView { selection = selection, pages = pages },
					}
				end)
				own(world.stop)
				local pages: ScrollingFrame = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
				local V2 = world.engine.types.Vector2
				for _, node in pages:GetDescendants() do
					if node.Name == "LayoutUnit" and node:IsA("Frame") then
						world.engine.environment.poke(
							VerifyRoblox.assertInstance(node),
							"AbsoluteSize",
							V2.new(node.Size.X.Offset * sample.scale, sample.scale)
						)
					end
				end
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(pages),
					"AbsoluteWindowSize",
					V2.new(1072, 480)
				)
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(pages),
					"AbsoluteCanvasSize",
					V2.new(5300, 480)
				)
				expect(pages.CanvasPosition.X):toBe(0)
				expect(selection:peek()):toBe("four")
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(pages),
					"AbsoluteCanvasSize",
					V2.new(sample.canvas, 480)
				)
				expect(pages.CanvasPosition.X > 3200):toBe(true)
				expect(selection:peek()):toBe("four")
				local writes = 0
				local subscription = world.engine.onWrite(function(node: unknown, property: string)
					if node == pages and property == "CanvasPosition" then
						writes += 1
					end
				end)
				own(function()
					subscription:Disconnect()
				end)
				Nodes.fire(Nodes.as(find(world.screen, "Next"), "TextButton").Activated)
				expect(selection:peek()):toBe("five")
				expect(pages.CanvasPosition.X):toBe(sample.canvas - 1072)
				expect(writes):toBe(1)
				Nodes.fire(Nodes.as(find(world.screen, "Previous"), "TextButton").Activated)
				expect(selection:peek()):toBe("four")
				expect(pages.CanvasPosition.X > 3200):toBe(true)
				expect(writes):toBe(2)
				world.settle()
				expect(selection:peek()):toBe("four")
				expect(writes):toBe(2)
			end,
		})
	end

	it("recomputes layout-unit changes without animating a resize at the same physical width", {
		id = "native_navigation::PageView scale::layout-unit resize without animation",
		run = function(own)
			local animated = 0
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				local pages: { Navigation.Tab } = {}
				for _, id in { "one", "two", "three", "four", "five" } do
					table.insert(pages, { id = id, content = Host.Frame {} })
				end
				return UI.PageView { selection = Compose.cell("four"), pages = pages }
			end, {
				tweens = {
					Create = function(
						_self: unknown,
						node: ScrollingFrame,
						_info: TweenInfo,
						goal: { CanvasPosition: Vector2 }
					)
						animated += 1
						return {
							Play = function()
								node.CanvasPosition = goal.CanvasPosition
							end,
							Cancel = function() end,
						}
					end,
				},
			})
			own(world.stop)
			local pages: ScrollingFrame = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
			local V2 = world.engine.types.Vector2
			world.engine.environment.poke(VerifyRoblox.assertInstance(pages), "AbsoluteWindowSize", V2.new(1073, 480))
			world.engine.environment.poke(VerifyRoblox.assertInstance(pages), "AbsoluteCanvasSize", V2.new(5365, 480))
			expect(pages.CanvasPosition.X):toBe(3219)
			for _, scale in { 4 / 3, 2 } do
				for _, node in pages:GetDescendants() do
					if node.Name == "LayoutUnit" and node:IsA("Frame") then
						world.engine.environment.poke(
							VerifyRoblox.assertInstance(node),
							"AbsoluteSize",
							V2.new(node.Size.X.Offset * scale, scale)
						)
					end
				end
				world.engine.environment.poke(
					VerifyRoblox.assertInstance(pages),
					"AbsoluteCanvasSize",
					V2.new(5364, 480)
				)
				local row: Frame = Nodes.as(Nodes.as(find(pages, "Items"), "Frame"):FindFirstChild("four"), "Frame")
				expect(row.Size.X.Offset):toBe(math.floor(1073 / scale))
				expect(pages.CanvasPosition.X):toBeNear(row.Position.X.Offset * scale, 0.001)
				expect(animated):toBe(0)
			end
		end,
	})

	it("reserves the measured PageView footer as control heights change", function()
		local world = setup(function(UI: FacetControls)
			return UI.PageView {
				selection = Compose.cell("one"),
				summary = false,
				pages = {
					{ id = "one", content = UI.Text { text = "One" } },
					{ id = "two", content = UI.Text { text = "Two" } },
				},
			}
		end)
		local pages, footer =
			Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"), Nodes.as(find(world.screen, "Footer"), "Frame")
		local layout = assert(footer:FindFirstChildWhichIsA("UIListLayout"))
		for _, height in { 112, 132, 96 } do
			world.engine.environment.poke(layout, "AbsoluteContentSize", world.engine.types.Vector2.new(180, height))
			expect(footer.Size.Y.Offset):toBe(height)
			expect(footer.Position.Y.Offset):toBe(-height)
			expect(pages.Size.Y.Offset):toBe(-height)
		end
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	it("PageView measures pages while its ancestor blocks input for presentation", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "PreparingPage" {
				Interactable = false,
				UI.PageView {
					selection = Compose.cell("one"),
					pages = {
						{ id = "one", label = "One", content = Host.Frame "FirstBody" {} },
						{ id = "two", label = "Two", content = Host.Frame "SecondBody" {} },
					},
				},
			}
		end)
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		world.engine.environment.poke(pages, "AbsoluteWindowSize", world.engine.types.Vector2.new(320, 160))
		local row = Nodes.as(Nodes.as(find(pages, "Items"), "Frame"):FindFirstChild("one"), "Frame")
		expect(row.Size.X.Offset):toBe(320)
		expect(Nodes.as(find(world.screen, "PreparingPage"), "Frame").Interactable):toBe(false)
		world.engine.environment.poke(pages, "AbsoluteWindowSize", world.engine.types.Vector2.new(480, 160))
		expect(row.Size.X.Offset):toBe(480)
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	case("hugs its tallest page and centres the footer under it when its height is automatic", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			return UI.PageView {
				Size = engine.types.UDim2.new(1, 0, 0, 0),
				AutomaticSize = engine.types.Enum.AutomaticSize.Y,
				selection = selection,
				pages = {
					{ id = "one", title = "One", content = Host.Frame "BodyOne" {} },
					{ id = "two", title = "Two", content = Host.Frame "BodyTwo" {} },
				},
			}
		end)
		local V = world.engine.types.Vector2
		world.engine.environment.poke(assert(find(world.screen, "BodyOne")), "AbsoluteSize", V.new(300, 180))
		world.engine.environment.poke(assert(find(world.screen, "BodyTwo")), "AbsoluteSize", V.new(300, 212.5))
		local pages, footer =
			Nodes.as(find(world.screen, "Pages"), "ScrollingFrame"), Nodes.as(find(world.screen, "Footer"), "Frame")
		expect(pages.Size):toBe(world.engine.types.UDim2.new(1, 0, 0, 213))
		expect(footer.Position):toBe(world.engine.types.UDim2.fromOffset(0, 213))
		expect(assert(footer:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment):toBe(
			world.engine.types.Enum.HorizontalAlignment.Center
		)
		world.stop()
	end)

	case("keeps native drag position while card descendants hold contacts and snaps only after all release", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls)
			return UI.PageView {
				selection = selection,
				pages = {
					{ id = "one", title = "One", content = UI.Button "CardOne" { label = "One" } },
					{ id = "two", title = "Two", content = UI.Button "CardTwo" { label = "Two" } },
				},
			}
		end)
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		local V2, E = world.engine.types.Vector2, world.engine.types.Enum
		world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(640, 160))
		local first, second = world.engine.new("InputObject"), world.engine.new("InputObject")
		world.engine.environment.poke(first, "UserInputType", E.UserInputType.Touch)
		world.engine.environment.poke(second, "UserInputType", E.UserInputType.Touch)
		world.engine.environment.poke(first, "UserInputState", E.UserInputState.Begin)
		world.engine.environment.poke(second, "UserInputState", E.UserInputState.Begin)
		world.engine.environment.poke(first, "Position", world.engine.types.Vector3.zero)
		world.engine.environment.poke(second, "Position", world.engine.types.Vector3.zero)
		local artwork = world.engine.new("Frame")
		artwork.Name = "LateArtwork"
		artwork.Parent = find(world.screen, "CardOne")
		Nodes.fire(artwork.InputBegan, first)
		pages.CanvasPosition = V2.new(120, 0)
		world.engine.heartbeat:Fire(1)
		expect(pages.CanvasPosition.X):toBe(120)
		expect(selection:peek()):toBe("one")
		Nodes.fire(Nodes.as(find(world.screen, "CardOne"), "TextButton").InputBegan, second)
		first.UserInputState = E.UserInputState.End
		world.engine.heartbeat:Fire(1)
		expect(pages.CanvasPosition.X):toBe(120)
		second.UserInputState = E.UserInputState.End
		for _ = 1, 120 do
			world.engine.heartbeat:Fire(0.016)
		end
		expect(pages.CanvasPosition.X):toBe(0)
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)

	case("snaps the showing page into place without motion when the pages frame resizes", function()
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.PageView {
				selection = Compose.cell("two"),
				pages = {
					{ id = "one", title = "One", content = Host.Frame {} },
					{ id = "two", title = "Two", content = Host.Frame {} },
				},
			}
		end)
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		local V2 = world.engine.types.Vector2
		world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(640, 160))
		expect(pages.CanvasPosition.X):toBe(320)
		world.engine.environment.poke(pages, "AbsoluteWindowSize", V2.new(640, 240))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", V2.new(1280, 240))
		expect(pages.CanvasPosition.X):toBe(640)
		world.stop()
	end)

	case("pages by direction from a control inside the showing page", function()
		local selection = Compose.cell("one")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return UI.PageView {
				selection = selection,
				pages = {
					{
						id = "one",
						title = "One",
						content = Host.Frame { UI.Button "PlayOne" { label = "One" } },
					},
					{
						id = "two",
						title = "Two",
						content = Host.Frame { UI.Button "PlayTwo" { label = "Two" } },
					},
				},
			}
		end)
		local Enum = world.engine.types.Enum
		local play = Nodes.as(find(world.screen, "PlayOne"), "TextButton")
		local pages = Nodes.as(find(world.screen, "Pages"), "ScrollingFrame")
		world.engine.environment.poke(pages, "AbsoluteWindowSize", world.engine.types.Vector2.new(320, 160))
		world.engine.environment.poke(pages, "AbsoluteCanvasSize", world.engine.types.Vector2.new(640, 160))
		world.gui.SelectedObject = play
		expect(play.NextSelectionRight):toBe(play)
		world.engine.environment.fire(world.input, "InputBegan", {
			KeyCode = Enum.KeyCode.DPadRight,
			UserInputType = Enum.UserInputType.Gamepad1,
		})
		expect((selection:peek())):toBe("two")
		expect(world.gui.SelectedObject):toBe(find(world.screen, "PlayTwo"))
		world.engine.environment.fire(
			world.input,
			"InputBegan",
			{ KeyCode = Enum.KeyCode.Left, UserInputType = Enum.UserInputType.Keyboard }
		)
		expect((selection:peek())):toBe("one")
		world.gui.SelectedObject = Nodes.as(find(world.screen, "Next"), "TextButton")
		world.engine.environment.fire(world.input, "InputBegan", {
			KeyCode = Enum.KeyCode.Right,
			UserInputType = Enum.UserInputType.Keyboard,
		})
		expect((selection:peek())):toBe("one")
		world.stop()
	end)
end
