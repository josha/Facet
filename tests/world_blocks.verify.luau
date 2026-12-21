--!strict
local Verify = require("@verify/src/core")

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
				local root = find(w.parent, "FloatingText")
				local one, two = find(root, "Float1") :: TextLabel, find(root, "Float2") :: TextLabel
				t:expect(root:FindFirstChild("Float3")):toBe(nil)
				t:expect(one.Visible):toBe(false)
				local show = assert(controls.show)
				show("-25", 100, 200)
				t:expect(one.Visible):toBe(true)
				t:expect(one.Text):toBe("-25")
				t:expect(one.Position.Y.Offset):toBe(200)
				w.step(0.25)
				t:expect(one.Position.Y.Offset):toBe(190)
				t:expect(one.TextTransparency):toBe(0)
				show("-7", 300, 120)
				t:expect(two.Visible):toBe(true)
				w.step(0.5)
				t:expect(one.Position.Y.Offset):toBe(170)
				t:expect(one.TextTransparency):toBe(0.5)
				show("+12", 50, 60)
				t:expect(one.Text):toBe("+12")
				t:expect(one.Position.Y.Offset):toBe(60)
				t:expect(one.TextTransparency):toBe(0)
				w.step(0.6)
				t:expect(two.Visible):toBe(false)
				t:expect(one.Visible):toBe(true)
				w.step(0.5)
				t:expect(one.Visible):toBe(false)
				t:expect(#root:GetChildren() >= 2):toBe(true)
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
				assert(controls.show)("-25", 100, 200)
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
	end)
end
