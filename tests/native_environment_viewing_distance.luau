--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local Facet = require("../src")
	local Roblox = require("./lib/native_engine").types
	local Compose = require("./native_environment_fixtures").Compose
	local world = require("./native_environment_fixtures").world
	local owned = require("./native_environment_fixtures").owned
	local renderStep = require("./native_environment_fixtures").renderStep
	local fixture = require("./native_environment_fixtures").fixture

	verifyHarness:suite("environment: viewing distance, metric scale and overscan", function()
		local case = Cases.harness(
			verifyHarness,
			"native_environment::environment: viewing distance, metric scale and overscan::"
		)
		local function console(options: Nodes.Fields?, touch: boolean?)
			local w = world(nil, options)
			local E = w.Enum
			w.engine.environment.poke(w.gui, "ViewportDisplaySize", E.DisplaySize.Large)
			w.engine.environment.poke(w.input, "MouseEnabled", false)
			w.engine.environment.poke(w.input, "TouchEnabled", touch == true)
			w.engine.environment.poke(w.input, "GamepadEnabled", true)
			w.engine.environment.poke(w.input, "PreferredInput", E.PreferredInput.Gamepad)
			local screen = w.engine.new("ScreenGui")
			w.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1920, 1080))
			local env: Facet.Environment
			local stop = owned(w.runtime, function()
				env = w.UI.environment(screen)
			end)
			return w, env, function()
				stop()
				w.stop()
			end, screen
		end
		case(
			"a console-shaped display is ten-foot at 1.5x with the console overscan; a touch handheld is near",
			function()
				local _, env, stop = console()
				Verify.expect((env.isTenFoot:peek())):toBe(true)
				Verify.expect((env.metricScale:peek())):toBe(1.5)
				Verify.expect((env.overscanInsets:peek())):toEqual({ top = 60, left = 90, bottom = 60, right = 90 })
				Verify.expect((env.viewingDistanceSource:peek())):toBe("inferred")
				Verify.expect((env.sizeClass:peek())):toBe("regular")
				stop()
				local _, handheld, stopHandheld = console(nil, true)
				Verify.expect((handheld.isTenFoot:peek())):toBe(false)
				Verify.expect((handheld.metricScale:peek())):toBe(1)
				Verify.expect((handheld.overscanInsets:peek())):toEqual({ top = 0, left = 0, bottom = 0, right = 0 })
				Verify.expect((handheld.sizeClass:peek())):toBe("wide")
				stopHandheld()
			end
		)
		case("overscan is a proportion of the viewport; authored margins win and none opts out", function()
			local authored = Compose.cell<<(Facet.SafeInsets | "none")?>>(nil)
			local _, env, stop, screen = console({ environment = { overscanInsets = authored } })
			_.engine.environment.poke(screen, "AbsoluteSize", Roblox.Vector2.new(1280, 720))
			Verify.expect((env.overscanInsets:peek())):toEqual({ top = 40, left = 60, bottom = 40, right = 60 })
			authored:set({ top = 10, left = 20, bottom = 10, right = 20 })
			Verify.expect((env.overscanInsets:peek())):toEqual({ top = 10, left = 20, bottom = 10, right = 20 })
			authored:set("none")
			Verify.expect((env.overscanInsets:peek())):toEqual({ top = 0, left = 0, bottom = 0, right = 0 })
			stop()
		end)
		case("scaled follows the metric scale for a number and the effective theme for a metric path", function()
			local distance = Compose.cell("near")
			local w, env, stop = console({ environment = { viewingDistance = distance } })
			local made: { typeof(env.scaled(0)) } = {}
			local stopScaled = owned(w.runtime, function()
				table.insert(made, (env.scaled(64)))
				table.insert(made, (env.scaled("space.m")))
			end)
			local portrait, gap = made[1], made[2]
			Verify.expect((portrait:peek())):toBe(64)
			local near = gap:peek()
			distance:set("ten-foot")
			Verify.expect((portrait:peek())):toBe(96)
			Verify.expect((gap:peek()) > near):toBe(true)
			Verify.expect((pcall(function()
				return env.scaled(math.huge)
			end))):toBe(false)
			stopScaled()
			stop()
		end)
		case("native pointer changes keep metric paths aligned with viewing distance", function()
			for _, options in { {}, { theme = Facet.themes.neutralPackage() } } do
				local w, env, stop = console(options)
				local made: { typeof(env.scaled(0)) } = {}
				local stopScaled = owned(w.runtime, function()
					table.insert(made, (env.scaled("controlSizes.regular.height")))
				end)
				local height = made[1]
				Verify.expect((env.metricScale:peek())):toBe(1.5)
				local distant = height:peek()
				local connections = w.engine.census().connections
				w.engine.environment.poke(w.input, "MouseEnabled", true)
				Verify.expect((env.metricScale:peek())):toBe(1.5)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
				Verify.expect((env.metricScale:peek())):toBe(1)
				Verify.expect((height:peek())):toBe(distant / 1.5)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
				w.engine.environment.poke(w.input, "MouseEnabled", false)
				Verify.expect((env.metricScale:peek())):toBe(1.5)
				Verify.expect((height:peek())):toBe(distant)
				Verify.expect(w.engine.census().connections):toBe(connections)
				stopScaled()
				stop()
				Verify.expect(w.engine.census().connections):toBe(0)
			end
		end)
		case("scaled relative to a type role follows the player's text size like that role", function()
			local boost = 1
			local textService = {
				GetTextSize = function(_, _text: string, size: number): Vector2
					return Roblox.Vector2.new(size, size * boost)
				end,
			}
			local w = world({ TextService = textService })
			local made: { typeof(w.UI.environment().scaled(0)) } = {}
			local refused = false
			local stop = owned(w.runtime, function()
				local env = w.UI.environment()
				table.insert(made, (env.scaled(64, "body")))
				table.insert(made, (env.scaled(64)))
				refused = not pcall(env.scaled, 64, "shout")
			end)
			local face, plain = made[1], made[2]
			Verify.expect((face:peek())):toBe(64)
			boost = 1.5
			w.engine.environment.poke(w.gui, "PreferredTextSize", w.Enum.PreferredTextSize.Largest)
			Verify.expect((face:peek())):toBe(96)
			Verify.expect((plain:peek())):toBe(64)
			Verify.expect(refused):toBe(true)
			stop()
			w.stop()
		end)
		case("scaled relative to a type role follows a text size preview", function()
			local preview = Compose.cell("Medium")
			local w = world(nil, { environment = { preferredTextSize = preview } })
			local made: { typeof(w.UI.environment().scaled(0)) } = {}
			local stop = owned(w.runtime, function()
				table.insert(made, (w.UI.environment().scaled(64, "body")))
			end)
			local face = made[1]
			Verify.expect((face:peek())):toBe(64)
			preview:set("Largest")
			Verify.expect((face:peek()) > 64):toBe(true)
			stop()
			w.stop()
		end)
		case("an authored viewingDistance outranks the inference and says so", function()
			local distance = Compose.cell("automatic")
			local w, env, stop = console({ environment = { viewingDistance = distance } })
			distance:set("near")
			Verify.expect((env.isTenFoot:peek())):toBe(false)
			Verify.expect((env.metricScale:peek())):toBe(1)
			Verify.expect((env.viewingDistanceSource:peek())):toBe("authored")
			Verify.expect(env.overscanInsets:peek().left):toBe(0)
			distance:set("ten-foot")
			w.engine.environment.poke(w.input, "MouseEnabled", true)
			w.engine.environment.poke(w.gui, "ViewportDisplaySize", w.Enum.DisplaySize.Medium)
			Verify.expect((env.isTenFoot:peek())):toBe(true)
			Verify.expect((env.metricScale:peek())):toBe(1.5)
			Verify.expect((env.navPlacement:peek())):toBe("topBar")
			distance:set("automatic")
			Verify.expect((env.isTenFoot:peek())):toBe(false)
			Verify.expect((env.viewingDistanceSource:peek())):toBe("inferred")
			distance:set("far")
			Verify.expect((pcall(function()
				return env.isTenFoot:peek()
			end))):toBe(false)
			stop()
			Verify.expect(
				(
					pcall(
						Nodes.invoke,
						Facet.controls,
						w.runtime,
						{ types = w.engine.types, environment = { distance = "near" } }
					)
				)
			):toBe(false)
		end)
	end)

	verifyHarness:suite("worldAnchor: proximity anchors around world objects", function()
		local case =
			Cases.harness(verifyHarness, "native_environment::worldAnchor: proximity anchors around world objects::")
		case("samples in the render step after the camera, on one shared binding", function()
			local w, scene, part = fixture()
			local step = renderStep(w)
			Verify.expect((w.engine.environment.connectionsOf(step))):toBe(0)
			local first = w.UI.worldAnchor({ target = part })
			local second = w.UI.worldAnchor({ target = part, offscreen = "retain" })
			Verify.expect((w.engine.environment.connectionsOf(step))):toBe(1)
			Verify.expect((w.engine.environment.connectionsOf(w.frames.Heartbeat))):toBe(0)
			local before = assert(first.anchor:peek().x)
			Nodes.merge(scene.CurrentCamera, {
				WorldToViewportPoint = function(_: unknown, p: Vector3)
					return { X = 500 + p.X * 100 / -p.Z, Y = 300 - p.Y * 100 / -p.Z, Z = -p.Z }
				end,
			})
			w.frames.Heartbeat:Fire()
			w.engine.heartbeat:Fire(1 / 60)
			w.engine.stepPhase("PreRender", 1 / 60)
			Verify.expect(first.anchor:peek().x):toBe(before)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(first.anchor:peek().x):toBe(before + 100)
			Verify.expect(second.anchor:peek().x):toBe(before + 100)
			first.dispose()
			Verify.expect((w.engine.environment.connectionsOf(step))):toBe(1)
			second.dispose()
			Verify.expect((w.engine.environment.connectionsOf(step))):toBe(0)
			local third = w.UI.worldAnchor({ target = part })
			Verify.expect((w.engine.environment.connectionsOf(step))):toBe(1)
			third.dispose()
			Verify.expect((w.engine.environment.connectionsOf(step))):toBe(0)
			w.stop()
		end)
		case("follows the shared frame clock on a host without frame phases", function()
			local w, _, part = fixture({ phases = false })
			local binding = w.UI.worldAnchor({ target = part })
			local before = assert(binding.anchor:peek().x)
			part.CFrame = Roblox.CFrame.new(2, 0, -10)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().x):toBe(before)
			w.engine.heartbeat:Fire(1 / 60)
			Verify.expect(assert(binding.anchor:peek().x) > before):toBe(true)
			local connected = w.engine.environment.connectionsOf(w.engine.heartbeat)
			binding.dispose()
			Verify.expect((w.engine.environment.connectionsOf(w.engine.heartbeat))):toBe(connected - 1)
			w.stop()
		end)
		case("retains offscreen directions for markers and can suppress occluded targets", function()
			local w, scene, part = fixture()
			local hit: { Instance: unknown }? = nil
			assert(scene.CurrentCamera).CFrame = Roblox.CFrame.new()
			Nodes.merge(scene, {
				Raycast = function()
					return hit
				end,
			})
			part.CFrame = Roblox.CFrame.new(100, 0, -10)
			local binding = w.UI.worldAnchor({ target = part, offscreen = "retain", occlusion = true })
			Verify.expect(binding.anchor:peek().visible):toBe(true)
			Verify.expect(binding.anchor:peek().onscreen):toBe(false)
			Verify.expect(assert(binding.anchor:peek().x) > 800):toBe(true)
			part.CFrame = Roblox.CFrame.new(100, 0, 10)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(assert(binding.anchor:peek().x) > 400):toBe(true)
			hit = {
				Instance = {
					IsDescendantOf = function()
						return false
					end,
				},
			}
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(false)
			Verify.expect(binding.anchor:peek().occluded):toBe(true)
			hit = { Instance = part }
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(true)
			binding.dispose()
			w.stop()
		end)
		case("encloses projected corners with padding and updates on the frame", function()
			local w, _, part = fixture()
			local binding = w.UI.worldAnchor({ target = part, padding = 0.15 })
			local a = binding.anchor:peek()
			Verify.expect(a.visible):toBe(true)
			Verify.expect(a.x):toBe(400)
			Verify.expect(a.y):toBe(300)
			Verify.expect(math.abs(assert(a.clearance) - (math.sqrt(20 * 20 + 10 * 10) / 0.9 * 1.15)) < 0.001)
				:toBe(true)
			part.CFrame = Roblox.CFrame.new(2, 0, -5) * Roblox.CFrame.Angles(0, 0.5, 0.3)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(assert(binding.anchor:peek().x) > assert(a.x)):toBe(true)
			Verify.expect(assert(binding.anchor:peek().clearance) > assert(a.clearance)):toBe(true)
			binding.dispose()
			w.stop()
		end)
		case("uses relative padding at every distance and defaults to fifteen percent", function()
			for _, padding in typed<<{ false | number }>>({ false, 0, 0.15, 0.5, 1 }) do
				local w, _, part = fixture()
				local binding = w.UI.worldAnchor({
					target = part,
					padding = if padding ~= false then padding else nil,
				})
				for _, distance in { 5, 10, 20 } do
					part.CFrame = Roblox.CFrame.new(0, 0, -distance)
					w.engine.stepPhase("RenderStep", 1 / 60)
					local radius = math.sqrt(200 ^ 2 + 100 ^ 2) / (distance - 1)
					local fraction = if type(padding) == "number" then padding else 0.15
					Verify.expect(math.abs(assert(binding.anchor:peek().clearance) / radius - (1 + fraction)) < 0.00001)
						:toBe(true)
				end
				binding.dispose()
				w.stop()
			end
		end)
		case("tracks models, avatar respawns, camera replacement and unavailable targets", function()
			local w, scene, part = fixture()
			local model = Nodes.service({
				IsA = function(_: unknown, name: string)
					return name == "Model"
				end,
				IsDescendantOf = function(_: unknown, root: Instance)
					return root == scene
				end,
				FindFirstChildWhichIsA = function()
					return part
				end,
				GetBoundingBox = function()
					return part.CFrame, part.Size
				end,
			}, "Model")
			local player = Nodes.service({
				Character = model,
				IsA = function(_: unknown, name: string)
					return name == "Player"
				end,
			}, "Player")
			local target = Compose.cell<<Player?>>(player)
			local binding = w.UI.worldAnchor({ target = target })
			Verify.expect(assert(binding.anchor:peek().clearance) > 0):toBe(true)
			player.Character = nil
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(false)
			player.Character = model
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(true)
			target:set(nil)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(false)
			target:set(player)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(true)
			Nodes.double(scene).CurrentCamera = nil
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(false)
			binding.dispose()
			binding.dispose()
			Verify.expect((w.engine.environment.connectionsOf(renderStep(w)))):toBe(0)
			w.stop()
		end)
		case("rejects near-plane intersections and offscreen or removed objects", function()
			local w, _, part, state = fixture()
			local binding = w.UI.worldAnchor({ target = part })
			for _, frame in { Roblox.CFrame.new(0, 0, -1), Roblox.CFrame.new(0, 0, 10), Roblox.CFrame.new(100, 0, -10) } do
				part.CFrame = frame
				w.engine.stepPhase("RenderStep", 1 / 60)
				Verify.expect(binding.anchor:peek().visible):toBe(false)
			end
			part.CFrame = Roblox.CFrame.new(0, 0, -10)
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(true)
			state.live = false
			w.engine.stepPhase("RenderStep", 1 / 60)
			Verify.expect(binding.anchor:peek().visible):toBe(false)
			binding.dispose()
			w.stop()
		end)

		case("feeds a RadialMenu anchor and releases with its owner", function()
			local w, _, part = fixture()
			local binding: Facet.WorldAnchor
			local stop = owned(w.runtime, function()
				binding = w.UI.worldAnchor({ target = part })
			end)
			Verify.expect((w.engine.environment.connectionsOf(renderStep(w)))):toBe(1)
			Verify.expect(binding.anchor:peek().visible):toBe(true)
			stop()
			Verify.expect((w.engine.environment.connectionsOf(renderStep(w)))):toBe(0)
			Verify.expect(binding.anchor:peek().visible):toBe(false)
			w.stop()
		end)
	end)

	verifyHarness:suite("scrollTo and scrollToVisible over native ScrollingFrame", function()
		verifyHarness:case("scrolls a mounted ScrollView and animates with the view", {
			id = "native_environment::scrollTo and scrollToVisible over native ScrollingFrame::scrolls a mounted ScrollView and animates with the view",
			run = function()
				local w = world(nil, { motionLevel = "none" })
				local UI = w.UI
				local node: ScrollingFrame
				local stop, root = Nodes.mount(w.runtime, function()
					node = UI.ScrollView "Feed" { UI.VStack "Rows" {} }
					return node
				end, w.engine.new("Folder"), "ScrollingFrame")
				w.engine.environment.poke(root, "AbsoluteWindowSize", Roblox.Vector2.new(100, 100))
				w.engine.environment.poke(root, "AbsoluteCanvasSize", Roblox.Vector2.new(100, 500))
				Verify.expect((UI.scrollTo(node, "bottom"))):toBe(true)
				Verify.expect(root.CanvasPosition.Y):toBe(400)
				stop()
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("focusSection", function()
		verifyHarness:case(
			"returns the selection to the item last selected in the section when it enters from outside",
			{
				id = "native_environment::focusSection::returns the selection to the item last selected in the section when it enters from outside",
				run = function()
					local w = world()
					local screen = w.engine.new("ScreenGui")
					local function button(name: string, parent: Frame)
						local node = w.engine.new("TextButton")
						node.Name = name
						node.Selectable = true
						node.Parent = parent
						return node
					end
					local outline, detail = w.engine.new("Frame"), w.engine.new("Frame")
					outline.Parent, detail.Parent = screen, screen
					local rows = { button("Row1", outline), button("Row2", outline), button("Row3", outline) }
					local field = Nodes.as(button("Field", detail), "TextButton")
					local stop = owned(w.runtime, function()
						w.UI.focusSection(outline)
					end)
					w.gui.SelectedObject = rows[1]
					w.gui.SelectedObject = rows[3]
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					w.gui.SelectedObject = rows[2]
					Verify.expect(w.gui.SelectedObject):toBe(rows[2])
					rows[2].Parent = nil
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[1]
					Verify.expect(w.gui.SelectedObject):toBe(rows[1])
					stop()
					w.gui.SelectedObject = field
					w.gui.SelectedObject = rows[3]
					Verify.expect(w.gui.SelectedObject):toBe(rows[3])
					w.stop()
				end,
			}
		)
	end)
end
