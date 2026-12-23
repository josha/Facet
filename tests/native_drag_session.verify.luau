--!strict
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local context = require("../src/ui/context")
	local sessionOf = require("../src/ui/drag_session")
	local engineLib = require("./lib/native_engine")
	local C = Facet.Compose

	local function fixture()
		local engine = engineLib.new()
		local runtime = Facet.Roblox.createRuntime(engine)
		local input, gui = engine.new("UserInputService"), engine.new("GuiService")
		local playerGui, screen = engine.new("PlayerGui"), engine.new("ScreenGui")
		screen.Parent = playerGui
		local world = engine.new("Workspace")
		local hits, rayHit, rays = {}, nil, {}
		engine.environment.fakeOn(playerGui, "GetGuiObjectsAtPosition", function()
			return hits
		end)
		world.CurrentCamera = engine.new("Camera")
		engine.environment.fakeOn(world.CurrentCamera, "ScreenPointToRay", function(_, x, y)
			table.insert(rays, { x, y })
			return { Origin = engine.types.Vector3.zero, Direction = engine.types.Vector3.new(0, 0, -1) }
		end)
		engine.environment.fakeOn(world, "Raycast", function()
			return rayHit
		end)
		local ctx = context(C, runtime, {
			types = engine.types,
			userInputService = input,
			guiService = gui,
			services = {
				Workspace = world,
				Players = Nodes.service({
					LocalPlayer = {
						FindFirstChildWhichIsA = function()
							return playerGui
						end,
					},
				}, "Players"),
			},
		})
		local session = sessionOf(ctx)
		local source, target = engine.new("TextButton"), engine.new("Frame")
		source.Parent, target.Parent = screen, screen
		local owner = C.createRootOwner(function() end, runtime.reactor)
		return {
			engine = engine,
			input = input,
			runtime = runtime,
			source = source,
			target = target,
			session = session,
			screen = screen,
			world = world,
			rays = rays,
			hits = function(value)
				hits = value
			end,
			ray = function(value)
				rayHit = value
			end,
			register = function(node, spec)
				C.withOwner(owner.owner, function()
					session.register(node, spec)
				end)
			end,
			begin = function(spec)
				session.begin(source, spec, "pointer", nil, false)
			end,
			move = function(x, y)
				session.update(engine.types.Vector2.new(x, y))
			end,
			stop = function()
				session.finish(false)
				owner.dispose()
				runtime:dispose()
			end,
		}
	end

	verifyHarness:suite("shared drop sessions", function()
		verifyHarness:case("a drag with only interface targets casts no world ray", function()
			local f = fixture()
			f.register(f.target, {
				onDrop = function(): boolean
					return true
				end,
			})
			f.begin({ payload = "item" })
			f.move(10, 10)
			Verify.expect(#f.rays):toBe(0)
			f.stop()
		end)
		verifyHarness:case("a separate carried visual keeps the logical pickup geometry", function()
			local w = fixture()
			local V2 = w.engine.types.Vector2
			w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsolutePosition", V2.new(20, 30))
			w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsoluteSize", V2.new(52, 52))
			local face = w.engine.new("TextLabel")
			face.Parent, face.Text = w.screen, "E"
			w.engine.environment.poke(FixtureRoblox.assertInstance(face), "AbsolutePosition", V2.new(400, 300))
			w.engine.environment.poke(FixtureRoblox.assertInstance(face), "AbsoluteSize", V2.new(52, 52))
			w.session.begin(w.source, { payload = "tile", preview = face, previewScale = 1.9 }, "pointer")
			local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextLabel")
			Verify.expect(ghost.Text):toBe("E")
			Verify.expect(ghost.AnchorPoint):toEqual(V2.new(0.5, 0.5))
			Verify.expect(ghost.Position):toEqual(w.engine.types.UDim2.fromOffset(46, 56))
			Verify.expect(face.Parent):toBe(w.screen)
			w.stop()
		end)
		verifyHarness:case("a magnified preview returns at the natural source scale", {
			id = "native_drag_session::shared drop sessions::a magnified preview returns at the natural source scale",
			run = function()
				local w = fixture()
				local V2 = w.engine.types.Vector2
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsolutePosition", V2.new(20, 30))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsoluteSize", V2.new(50, 60))
				w.session.begin(w.source, { payload = "A", previewScale = 1.3, returnTravel = true }, "pointer")
				local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
				local scaler = assert(ghost:FindFirstChildWhichIsA("UIScale"))
				local lastScale, samples = 1.3, 0
				local stop = w.engine.onWrite(function(node, key, value)
					if node == scaler and key == "Scale" and type(value) == "number" then
						lastScale = value
						samples += 1
					end
				end)
				w.session.update(V2.new(300, 300))
				w.session.finish(false)
				for _ = 1, 60 do
					w.engine.heartbeat:Fire(1 / 60)
				end
				Verify.expect(samples > 1):toBe(true)
				Verify.expect(math.abs(lastScale - 1) < 0.000001):toBe(true)
				Verify.expect(ghost.Parent):toBe(nil)
				stop:Disconnect()
				w.stop()
			end,
		})

		verifyHarness:case("a lifted preview keeps its magnification while it returns after a cancelled drag", {
			id = "native_drag_session::shared drop sessions::a lifted preview keeps its magnification while it returns after a cancelled drag",
			run = function()
				local w = fixture()
				local V2 = w.engine.types.Vector2
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsolutePosition", V2.new(20, 30))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsoluteSize", V2.new(50, 60))
				local lift = Facet.Compose.cell(1)
				w.session.begin(
					w.source,
					{ payload = "A", previewScale = 1.9, returnTravel = true, liftValue = lift },
					"pointer"
				)
				lift:set(1.9)
				w.engine.heartbeat:Fire(1 / 60)
				local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
				local scaler = assert(ghost:FindFirstChildWhichIsA("UIScale"))
				Verify.expect(scaler.Scale):toBe(1.9)
				w.session.update(V2.new(300, 300))
				w.session.finish(false)
				Verify.expect(ghost:FindFirstChildWhichIsA("UIScale")):toBe(scaler)
				w.engine.heartbeat:Fire(1 / 240)
				Verify.expect(ghost:FindFirstChildWhichIsA("UIScale")):toBe(scaler)
				Verify.expect(scaler.Scale > 1):toBe(true)
				for _ = 1, 60 do
					w.engine.heartbeat:Fire(1 / 60)
				end
				Verify.expect(ghost.Parent):toBe(nil)
				w.stop()
			end,
		})

		verifyHarness:case("a preview from a scaled source lands with its content in proportion to the destination", {
			id = "native_drag_session::shared drop sessions::a preview from a scaled source lands with its content in proportion to the destination",
			run = function()
				local w = fixture()
				local V2 = w.engine.types.Vector2
				local board = w.engine.new("Frame")
				board.Parent = w.screen
				local zoom = w.engine.new("UIScale")
				zoom.Scale, zoom.Parent = 0.5, board
				w.source.Parent = board
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsolutePosition", V2.new(20, 30))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsoluteSize", V2.new(30, 30))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.target), "AbsolutePosition", V2.new(200, 200))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.target), "AbsoluteSize", V2.new(40, 40))
				w.register(w.target, {
					travel = true,
					onDrop = function(): boolean
						return true
					end,
				})
				w.hits({ w.target })
				w.session.begin(w.source, { payload = "tile", previewScale = 1.9 }, "pointer")
				local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
				local scaler = assert(ghost:FindFirstChildWhichIsA("UIScale"))
				local landed = scaler.Scale
				local stop = w.engine.onWrite(function(node, key, value)
					if node == scaler and key == "Scale" and type(value) == "number" then
						landed = value
					end
				end)
				w.move(220, 220)
				w.session.commit(nil)
				for _ = 1, 60 do
					w.engine.heartbeat:Fire(1 / 60)
				end
				Verify.expect(math.abs(landed - 0.5 * 40 / 30) < 0.01):toBe(true)
				stop:Disconnect()
				w.stop()
			end,
		})

		verifyHarness:case("a raised pickup lands its preview at the destination size", {
			id = "native_drag_session::shared drop sessions::a raised pickup lands its preview at the destination size",
			run = function()
				local w = fixture()
				local V2 = w.engine.types.Vector2
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsolutePosition", V2.new(20, 30))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsoluteSize", V2.new(50, 50))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.target), "AbsolutePosition", V2.new(200, 200))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.target), "AbsoluteSize", V2.new(40, 40))
				w.register(w.target, {
					travel = true,
					onDrop = function(): boolean
						return true
					end,
				})
				w.hits({ w.target })
				w.session.begin(
					w.source,
					{ payload = "tile", previewScale = 1.6, liftValue = Facet.Compose.cell(1.1) },
					"pointer"
				)
				local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
				local scaler = assert(ghost:FindFirstChildWhichIsA("UIScale"))
				local width, height, landedScale = -1, -1, 1
				local stop = w.engine.onWrite(function(node, key, value)
					if node == ghost and key == "Size" and typeof(value) == "UDim2" then
						width, height, landedScale = value.X.Offset, value.Y.Offset, scaler.Scale
					end
				end)
				w.move(220, 220)
				w.session.commit(nil)
				for _ = 1, 60 do
					w.engine.heartbeat:Fire(1 / 60)
				end
				Verify.expect(math.abs(width * landedScale - 40) < 0.5 and math.abs(height * landedScale - 40) < 0.5)
					:toBe(true)
				stop:Disconnect()
				w.stop()
			end,
		})
		verifyHarness:case("magnifies a held preview around its captured contact", {
			id = "native_drag_session::shared drop sessions::magnifies a held preview around its captured contact",
			run = function()
				local w = fixture()
				local V2 = w.engine.types.Vector2
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsolutePosition", V2.new(20, 30))
				w.engine.environment.poke(FixtureRoblox.assertInstance(w.source), "AbsoluteSize", V2.new(50, 60))
				local pickup = V2.new(30, 75)
				w.session.begin(
					w.source,
					{ payload = "A", previewScale = 1.3 },
					"pointer",
					nil,
					nil,
					{ position = pickup, source = w.source }
				)
				local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
				Verify.expect(assert(ghost:FindFirstChildWhichIsA("UIScale")).Scale):toBe(1.3)
				Verify.expect(ghost.AnchorPoint):toBe(V2.new(0.2, 0.75))
				Verify.expect(V2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset)):toBe(pickup)
				Verify.expect(ghost.Size.X.Offset):toBe(50)
				Verify.expect(ghost.Size.Y.Offset):toBe(60)
				w.session.update(pickup + V2.new(25, 40))
				Verify.expect(V2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset)):toBe(pickup + V2.new(25, 40))
				w.stop()
			end,
		})

		verifyHarness:case("anchors stacked previews to the picked card rather than the whole collection or stack", {
			id = "native_drag_session::shared drop sessions::anchors stacked previews to the picked card rather than the whole collection or stack",
			run = function()
				for _, frontSize in { { 100, 80 }, { 700, 40 }, { 40, 700 } } do
					for _, scale in { 0.5, 1, 2 } do
						local w = fixture()
						local V2, D2 = w.engine.types.Vector2, w.engine.types.UDim2
						local row, body, image =
							w.engine.new("Frame"), w.engine.new("ScrollingFrame"), w.engine.new("Frame")
						body.Parent, row.Parent = w.screen, body
						local unit = w.engine.new("Frame")
						unit.Name = "LayoutUnit"
						unit.Parent = body
						w.engine.environment.poke(
							FixtureRoblox.assertInstance(unit),
							"AbsoluteSize",
							V2.new(scale, scale)
						)
						w.engine.environment.poke(FixtureRoblox.assertInstance(row), "AbsolutePosition", V2.new(20, 50))
						w.engine.environment.poke(
							FixtureRoblox.assertInstance(row),
							"AbsoluteSize",
							V2.new(frontSize[1], frontSize[2]) * scale
						)
						local pickup = row.AbsolutePosition + V2.new(frontSize[1] * 0.1, frontSize[2] * 0.75) * scale
						w.session.begin(
							body,
							{ payload = "files" },
							"pointer",
							nil,
							false,
							{ position = pickup, source = row }
						)
						image.Size = D2.fromOffset(frontSize[1] + 12, frontSize[2] + 12)
						w.session.preview(image, body, D2.fromOffset(frontSize[1], frontSize[2]))
						local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "Frame")
						local function topLeft()
							return V2.new(ghost.Position.X.Offset, ghost.Position.Y.Offset)
								- ghost.AnchorPoint * V2.new(ghost.Size.X.Offset, ghost.Size.Y.Offset) * scale
						end
						Verify.expect((topLeft() - row.AbsolutePosition).Magnitude < 1):toBe(true)
						w.session.update(pickup + V2.new(75, 90))
						Verify.expect((topLeft() - row.AbsolutePosition - V2.new(75, 90)).Magnitude < 1):toBe(true)
						w.stop()
					end
				end
			end,
		})

		verifyHarness:case(
			"keeps an armed preview visible and updates controller hints from owned native input observations",
			{
				id = "native_drag_session::shared drop sessions::keeps an armed preview visible and updates controller hints from owned native input observations",
				run = function()
					local w = fixture()
					w.engine.environment.poke(w.input, "PreferredInput", w.engine.types.Enum.PreferredInput.Gamepad)
					w.engine.environment.poke(w.source, "AbsoluteSize", w.engine.types.Vector2.new(120, 80))
					w.session.begin(w.source, { payload = "card" }, "armed", nil, nil)
					local ghost = Nodes.as(w.screen:FindFirstChild("DragGhost"), "TextButton")
					local text = Nodes.as(w.screen:FindFirstChild("DragStatusText", true), "TextLabel")
					Verify.expect(ghost ~= nil):toBe(true)
					Verify.expect(ghost.Interactable):toBe(false)
					Verify.expect(string.find(text.Text, "A: drop", 1, true) ~= nil):toBe(true)
					Verify.expect(Nodes.as(text.Parent, "Frame").Visible):toBe(true)
					w.engine.environment.poke(
						w.input,
						"PreferredInput",
						w.engine.types.Enum.PreferredInput.KeyboardAndMouse
					)
					w.engine.heartbeat:Fire(1 / 60)
					Verify.expect(string.find(text.Text, "Enter: drop", 1, true) ~= nil):toBe(true)
					w.session.finish(false)
					Verify.expect(w.session.state:peek()):toBeNil()
					for _ = 1, 60 do
						w.engine.heartbeat:Fire(1 / 120)
					end
					Verify.expect((w.screen:FindFirstChild("DragGhost"))):toBeNil()
					Verify.expect((w.source:GetAttribute("FacetDragHeld"))):toBeNil()
					w.stop()
				end,
			}
		)

		verifyHarness:case("reuses one hidden status panel for the next drag on the same screen", {
			id = "native_drag_session::shared drop sessions::reuses one hidden status panel for the next drag on the same screen",
			run = function()
				local w = fixture()
				w.engine.environment.poke(w.source, "AbsoluteSize", w.engine.types.Vector2.new(120, 80))
				w.session.begin(w.source, { payload = "card" }, "armed", nil, nil)
				local panel = Nodes.as(w.screen:FindFirstChild("DragStatus", true), "Frame")
				local text = Nodes.as(w.screen:FindFirstChild("DragStatusText", true), "TextLabel")
				Verify.expect(panel.Visible):toBe(true)
				w.session.finish(false)
				Verify.expect(panel.Visible):toBe(false)
				for _ = 1, 60 do
					w.engine.heartbeat:Fire(1 / 120)
				end
				w.session.begin(w.source, { payload = "card" }, "armed", nil, nil)
				Verify.expect(w.screen:FindFirstChild("DragStatus", true)):toBe(panel)
				Verify.expect(panel.Visible):toBe(true)
				Verify.expect(string.find(text.Text, "Choose a destination", 1, true) ~= nil):toBe(true)
				local panels = 0
				for _, node in w.screen:GetDescendants() do
					if node.Name == "DragStatus" then
						panels += 1
					end
				end
				Verify.expect(panels):toBe(1)
				w.session.finish(false)
				w.stop()
			end,
		})

		verifyHarness:case("a drag that enters a scroller across its edge scrolls only after it reaches the interior", {
			id = "native_drag_session::shared drop sessions::a drag that enters a scroller across its edge scrolls only after it reaches the interior",
			run = function()
				local w = fixture()
				local V2 = w.engine.types.Vector2
				local scroller = w.engine.new("ScrollingFrame")
				scroller.Parent = w.screen
				w.target.Parent = scroller
				local node = FixtureRoblox.assertInstance(scroller)
				w.engine.environment.poke(node, "AbsolutePosition", V2.new(0, 0))
				w.engine.environment.poke(node, "AbsoluteWindowSize", V2.new(200, 200))
				w.engine.environment.poke(node, "AbsoluteCanvasSize", V2.new(200, 600))
				w.register(w.target, {
					onDrop = function(): boolean
						return true
					end,
				})
				w.hits({ w.target })
				w.begin({ payload = "tile" })
				local function frames()
					for _ = 1, 10 do
						w.engine.heartbeat:Fire(1 / 60)
					end
				end
				w.move(100, 195)
				frames()
				Verify.expect(scroller.CanvasPosition.Y):toBe(0)
				w.move(100, 100)
				frames()
				Verify.expect(scroller.CanvasPosition.Y):toBe(0)
				w.move(100, 195)
				frames()
				Verify.expect(scroller.CanvasPosition.Y > 0):toBe(true)
				w.stop()
			end,
		})
		verifyHarness:case("validates on hover and again at release without mutating on a rejected proposal", {
			id = "native_drag_session::shared drop sessions::validates on hover and again at release without mutating on a rejected proposal",
			run = function()
				local w = fixture()
				local legal, commits, reason = true, 0, nil
				w.register(w.target, {
					accepts = function()
						return legal, "Locked"
					end,
					onDrop = function()
						commits += 1
					end,
					onReject = function(_, why)
						reason = why
					end,
				})
				w.hits({ w.target })
				w.begin({ payload = { kind = "file" } })
				w.move(20, 30)
				Verify.expect((w.target:GetAttribute("FacetDropState"))):toBe("accepted")
				legal = false
				w.session.commit(nil)
				Verify.expect(commits):toBe(0)
				Verify.expect(reason):toBe("Locked")
				Verify.expect((w.session.state:peek())):toBeNil()
				w.stop()
			end,
		})

		verifyHarness:case("rejects late async replies after source invalidation or target removal", {
			id = "native_drag_session::shared drop sessions::rejects late async replies after source invalidation or target removal",
			run = function()
				for _, removeTarget in { false, true } do
					local w = fixture()
					local completion: ((boolean, string?) -> boolean)? = nil
					local valid = true
					w.register(w.target, {
						onDrop = function(_, info): "pending"
							completion = info.complete
							return "pending"
						end,
					})
					w.hits({ w.target })
					w.begin({
						payload = 7,
						valid = function()
							return valid
						end,
					})
					w.move(1, 2)
					w.session.commit(nil)
					if removeTarget then
						w.target:Destroy()
					else
						valid = false
					end
					w.engine.heartbeat:Fire(1 / 60)
					Verify.expect((assert(completion)(true))):toBe(false)
					Verify.expect((w.session.state:peek())):toBeNil()
					w.stop()
				end
			end,
		})

		verifyHarness:case(
			"refreshes world ray hits while the camera moves and never looks through an unregistered occluder",
			{
				id = "native_drag_session::shared drop sessions::refreshes world ray hits while the camera moves and never looks through an unregistered occluder",
				run = function()
					local w = fixture()
					local first, second, wall = w.engine.new("Part"), w.engine.new("Part"), w.engine.new("Part")
					first.Parent, second.Parent, wall.Parent = w.world, w.world, w.world
					local dropped
					for _, part in { first, second } do
						w.register(part, {
							onDrop = function(_, info)
								dropped = info.target
							end,
						})
					end
					w.ray({ Instance = first })
					w.begin({ payload = 1 })
					w.move(40, 50)
					Verify.expect((first:GetAttribute("FacetDropState"))):toBe("accepted")
					w.ray({ Instance = wall })
					w.engine.heartbeat:Fire(1 / 60)
					Verify.expect((first:GetAttribute("FacetDropState"))):toBeNil()
					w.ray({ Instance = second })
					w.engine.heartbeat:Fire(1 / 60)
					w.session.commit(nil)
					Verify.expect(dropped):toBe(second)
					w.stop()
				end,
			}
		)
	end)
end
