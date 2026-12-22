--!strict
local Verify = require("@verify/src/core")
local FixtureRoblox = require("@verify/src/roblox")

return function(harness: Verify.Harness)
	type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local nameplates = require("../examples/blocks/nameplates")
	local floatingText = require("../examples/blocks/floating_text")
	local Compose = Facet.Compose

	type World = {
		parent: Instance,
		engine: engineLib.Engine,
		runtime: Facet.Runtime,
		gui: any,
		step: (seconds: number) -> (),
	}

	local function mount(
		t: Verify.Context,
		component: (FacetModule, FacetControls, Facet.Runtime, engineLib.Engine) -> Instance,
		scene: unknown?
	): World
		local engine = engineLib.new()
		local now = 0
		engine.clock = function(): number
			return now
		end
		local parent = engine.new("Folder")
		local gui = engine.new("GuiService")
		engine.environment.fakeOn(gui, "GetGuiInset", function()
			return engine.types.Vector2.new(44, 58), engine.types.Vector2.zero
		end)
		local runtime = Facet.Roblox.createRuntime(engine)
		local app = Facet.app({
			runtime = runtime,
			types = engine.types,
			parent = parent,
			services = {
				GuiService = gui,
				Workspace = scene,
				RunService = { Heartbeat = engine.heartbeat },
			} :: any,
		})
		t:defer(function()
			app.dispose()
			runtime:dispose()
		end)
		app.mount(function()
			return component(Facet, app.UI, runtime, engine)
		end)
		return {
			parent = parent,
			engine = engine,
			runtime = runtime,
			gui = gui,
			step = function(seconds: number)
				now += seconds
				engine.stepPhase("RenderStep", seconds)
				engine.heartbeat:Fire(seconds)
			end,
		}
	end

	local function find(root: Instance, name: string): Instance
		return assert(root:FindFirstChild(name, true), `Missing {name}`)
	end

	harness:suite("world blocks", function()
		harness:case("nameplates keep one native layer for each subject and release it", {
			id = "world_blocks::nameplates layers",
			run = function(t: Verify.Context)
				local layers: Instance
				local first: BasePart, second: BasePart
				local subjects: Facet.Value<{ nameplates.Subject }>
				local w = mount(t, function(F, UI, runtime, engine)
					layers = engine.new("Folder")
					first, second = engine.new("Part"), engine.new("Part")
					subjects = Compose.cell({
						{ id = "a", adornee = first, name = "Scout", health = 0.5 },
						{ id = "b", adornee = second, name = "Vendor" },
					} :: { nameplates.Subject })
					return nameplates(F, UI, {
						runtime = runtime,
						layers = layers,
						subjects = subjects,
						prompt = Compose.cell(nil :: nameplates.Prompt?),
						size = engine.types.UDim2.fromOffset(200, 56),
						offset = engine.types.Vector3.new(0, 3, 0),
					})
				end)
				local plates = layers:GetChildren()
				t:expect(#plates):toBe(2)
				local byAdornee: { [Instance]: BillboardGui } = {}
				for _, plate in plates do
					assert(plate:IsA("BillboardGui"))
					byAdornee[assert(plate.Adornee)] = plate
					t:expect(plate.MaxDistance):toBe(60)
				end
				t:expect((find(byAdornee[first], "Name") :: TextLabel).Text):toBe("Scout")
				t:expect(byAdornee[first]:FindFirstChild("Health", true) ~= nil):toBe(true)
				t:expect((find(byAdornee[second], "Name") :: TextLabel).Text):toBe("Vendor")
				t:expect(byAdornee[second]:FindFirstChild("Health", true)):toBe(nil)
				local kept = byAdornee[first]
				subjects:set({ { id = "a", adornee = first, name = "Scout Captain" } })
				t:expect(#layers:GetChildren()):toBe(1)
				t:expect(layers:GetChildren()[1]):toBe(kept)
				t:expect((find(kept, "Name") :: TextLabel).Text):toBe("Scout Captain")
				t:expect(kept:FindFirstChild("Health", true)):toBe(nil)
				t:expect((find(w.parent, "Prompt") :: Frame).Visible):toBe(false)
				subjects:set({})
				t:expect(#layers:GetChildren()):toBe(0)
			end,
		})

		harness:case("the world prompt follows the prompt target on the frame signal", {
			id = "world_blocks::nameplates prompt",
			run = function(t: Verify.Context)
				local types = engineLib.types
				local scene: any = {}
				local camera: any = { NearPlaneZ = -0.5, ViewportSize = types.Vector2.new(800, 600) }
				function camera.WorldToViewportPoint(_: unknown, p: Vector3)
					return { X = 400 + p.X * 100 / -p.Z, Y = 300 - p.Y * 100 / -p.Z, Z = -p.Z }
				end
				function camera.IsA(): boolean
					return false
				end
				scene.CurrentCamera = camera
				local crate: any = { CFrame = types.CFrame.new(0, 0, -10), Size = types.Vector3.new(4, 2, 2) }
				function crate.IsA(_: unknown, name: string): boolean
					return name == "BasePart"
				end
				function crate.IsDescendantOf(_: unknown, root: unknown): boolean
					return root == scene
				end
				local prompt = Compose.cell(nil :: nameplates.Prompt?)
				local w = mount(t, function(F, UI, runtime, engine)
					return nameplates(F, UI, {
						runtime = runtime,
						layers = engine.new("Folder"),
						subjects = Compose.cell({} :: { nameplates.Subject }),
						prompt = prompt,
						size = engine.types.UDim2.fromOffset(200, 56),
						offset = engine.types.Vector3.new(0, 3, 0),
					})
				end, scene)
				local marker = find(w.parent, "Prompt") :: Frame
				t:expect(marker.Visible):toBe(false)
				prompt:set({ target = crate, label = "Open crate" })
				t:expect(marker.Visible):toBe(false)
				w.step(1 / 60)
				t:expect(marker.Visible):toBe(true)
				local badge = find(marker, "PromptLabel")
				local label = if badge:IsA("TextLabel") then badge else badge:FindFirstChildWhichIsA("TextLabel", true)
				t:expect(assert(label).Text):toBe("Open crate")
				prompt:set(nil)
				w.step(1 / 60)
				t:expect(marker.Visible):toBe(false)
			end,
		})

		harness:case("floating text reuses a fixed pool and hides each label after its life", {
			id = "world_blocks::floating text pool",
			run = function(t: Verify.Context)
				local controls: floatingText.Controls = {}
				local w = mount(t, function(F, UI, runtime, engine)
					return floatingText(F, UI, {
						runtime = runtime,
						controls = controls,
						position = engine.types.UDim2.fromOffset,
						capacity = 2,
						life = 1,
						rise = 40,
					})
				end)
				local root = find(w.parent, "FloatingText") :: Frame
				local one, two = find(root, "Float1") :: TextLabel, find(root, "Float2") :: TextLabel
				t:expect(root:FindFirstChild("Float3")):toBe(nil)
				t:expect(one.Visible):toBe(false)
				t:expect(root.Visible):toBe(false)
				local show = assert(controls.show)
				show("-25", 144, 258)
				t:expect(root.Visible):toBe(true)
				t:expect(one.Visible):toBe(true)
				t:expect(one.Text):toBe("-25")
				t:expect(one.Position.Y.Offset):toBe(200)
				w.step(0.25)
				t:expect(one.Position.Y.Offset):toBe(190)
				t:expect(one.TextTransparency):toBe(0)
				show("-7", 344, 178)
				t:expect(two.Visible):toBe(true)
				w.step(0.5)
				t:expect(one.Position.Y.Offset):toBe(170)
				t:expect(one.TextTransparency):toBe(0.5)
				show("+12", 94, 118)
				t:expect(one.Text):toBe("+12")
				t:expect(one.Position.Y.Offset):toBe(60)
				t:expect(one.TextTransparency):toBe(0)
				w.step(0.6)
				t:expect(two.Visible):toBe(false)
				t:expect(one.Visible):toBe(true)
				t:expect(root.Visible):toBe(true)
				w.step(0.5)
				t:expect(one.Visible):toBe(false)
				t:expect(root.Visible):toBe(false)
				show("a", 0, 0)
				show("b", 0, 0)
				show("c", 0, 0)
				t:expect(root.Visible):toBe(true)
				w.step(1.5)
				t:expect(one.Visible):toBe(false)
				t:expect(two.Visible):toBe(false)
				t:expect(root.Visible):toBe(false)
				show("d", 0, 0)
				t:expect(root.Visible):toBe(true)
				w.step(0.5)
				t:expect(one.Visible):toBe(true)
				w.step(0.6)
				t:expect(root.Visible):toBe(false)
			end,
		})

		harness:case("floating text lands on the viewport pixel under a top-bar inset, a notch and a moved container", {
			id = "world_blocks::floating text insets",
			run = function(t: Verify.Context)
				local controls: floatingText.Controls = {}
				local w = mount(t, function(F, UI, runtime, engine)
					return floatingText(F, UI, {
						runtime = runtime,
						controls = controls,
						position = engine.types.UDim2.fromOffset,
						capacity = 3,
						life = 1,
					})
				end)
				local root = find(w.parent, "FloatingText") :: Frame
				local show = assert(controls.show)
				show("-25", 300, 400)
				local one = find(root, "Float1") :: TextLabel
				t:expect(one.Position.X.Offset):toBe(300 - 44)
				t:expect(one.Position.Y.Offset):toBe(400 - 58)
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(root),
					"AbsolutePosition",
					w.engine.types.Vector2.new(10, -58)
				)
				show("-7", 300, 400)
				local two = find(root, "Float2") :: TextLabel
				t:expect(two.Position.X.Offset):toBe(300 - 44 - 10)
				t:expect(two.Position.Y.Offset):toBe(400)
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(find(root, "ViewportUnit")),
					"AbsoluteSize",
					w.engine.types.Vector2.new(200, 2)
				)
				show("+3", 300, 400)
				local three = find(root, "Float3") :: TextLabel
				t:expect(three.Position.X.Offset):toBe((300 - 44 - 10) / 2)
				t:expect(three.Position.Y.Offset):toBe(400 / 2)
			end,
		})

		harness:case("viewportPoint removes the inset only inside a ScreenGui and refuses a wrong container", {
			id = "world_blocks::viewportPoint",
			run = function(t: Verify.Context)
				local inScreen: (x: number, y: number) -> (number, number)
				local onSurface: (x: number, y: number) -> (number, number)
				local surfaceHolder: Frame
				local refused = ""
				local w = mount(t, function(_F, UI, _runtime, engine)
					local surface = engine.new("SurfaceGui")
					surfaceHolder = engine.new("Frame")
					surfaceHolder.Parent = surface
					local holder = UI.ZStack "Holder" { UI.fill() }
					inScreen = UI.viewportPoint(holder)
					onSurface = UI.viewportPoint(surfaceHolder)
					local ok, failure = pcall(UI.viewportPoint, (surface :: unknown) :: GuiObject)
					refused = if ok then "accepted" else tostring(failure)
					return holder
				end)
				local holder = find(w.parent, "Holder") :: Frame
				local x, y = inScreen(300, 400)
				t:expect(x):toBe(300 - 44)
				t:expect(y):toBe(400 - 58)
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(holder),
					"AbsolutePosition",
					w.engine.types.Vector2.new(6, 2)
				)
				x, y = inScreen(300, 400)
				t:expect(x):toBe(300 - 44 - 6)
				t:expect(y):toBe(400 - 58 - 2)
				w.engine.environment.poke(
					FixtureRoblox.assertInstance(surfaceHolder),
					"AbsolutePosition",
					w.engine.types.Vector2.new(10, 20)
				)
				x, y = onSurface(300, 400)
				t:expect(x):toBe(290)
				t:expect(y):toBe(380)
				t:expect(string.find(refused, "Facet UI.viewportPoint: give the GuiObject", 1, true) ~= nil)
					:toBeTrueWith(refused)
			end,
		})

		harness:case("floating text holds still for its life under reduced motion", {
			id = "world_blocks::floating text reduced motion",
			run = function(t: Verify.Context)
				local controls: floatingText.Controls = {}
				local w = mount(t, function(F, UI, runtime, engine)
					return floatingText(F, UI, {
						runtime = runtime,
						controls = controls,
						position = engine.types.UDim2.fromOffset,
						life = 1,
					})
				end)
				w.engine.environment.poke(w.gui, "ReducedMotionEnabled", true)
				local one = find(w.parent, "Float1") :: TextLabel
				assert(controls.show)("-25", 144, 258)
				w.step(0.75)
				t:expect(one.Visible):toBe(true)
				t:expect(one.Position.Y.Offset):toBe(200)
				t:expect(one.TextTransparency):toBe(0)
				w.step(0.5)
				t:expect(one.Visible):toBe(false)
			end,
		})

		harness:case("floating text clears its show function with its owner", {
			id = "world_blocks::floating text cleanup",
			run = function(t: Verify.Context)
				local controls: floatingText.Controls = {}
				local shown = Compose.cell(true)
				mount(t, function(F, UI, runtime, engine)
					return UI.ZStack {
						Compose.show(shown, function(): Instance
							return floatingText(F, UI, {
								runtime = runtime,
								controls = controls,
								position = engine.types.UDim2.fromOffset,
							})
						end),
					}
				end)
				t:expect(controls.show ~= nil):toBe(true)
				shown:set(false)
				t:expect(controls.show):toBe(nil)
			end,
		})

		harness:case("a block that ends does not clear the show function of the block that replaced it", {
			id = "world_blocks::floating text replacement",
			run = function(t: Verify.Context)
				local controls: floatingText.Controls = {}
				local first, second = Compose.cell(true), Compose.cell(false)
				local w = mount(t, function(F, UI, runtime, engine)
					local function block(): Instance
						return floatingText(F, UI, {
							runtime = runtime,
							controls = controls,
							position = engine.types.UDim2.fromOffset,
							capacity = 1,
						})
					end
					return UI.ZStack {
						Compose.show(first, block),
						Compose.show(second, block),
					}
				end)
				local old = assert(controls.show)
				second:set(true)
				local current = assert(controls.show)
				t:expect(current ~= old):toBe(true)
				first:set(false)
				t:expect(controls.show):toBe(current)
				current("+1", 50, 60)
				t:expect((find(w.parent, "Float1") :: TextLabel).Text):toBe("+1")
				second:set(false)
				t:expect(controls.show):toBe(nil)
			end,
		})
	end)
end
