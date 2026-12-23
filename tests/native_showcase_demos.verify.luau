--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	type Screen = { read screen: () -> Instance }
	type Pack = typeof(require("../examples/gallery/examples/09_adventurers_pack").build(nil :: never))
	type Garage = typeof(require("../examples/gallery/examples/08_garage").build(nil :: never))
	type Outpost = typeof(require("../examples/gallery/examples/12_outpost").build(nil :: never))
	type Arcade = Screen & { read select: (string) -> boolean, read report: () -> { read active: unknown } }
	type Sipworks = typeof(require("../examples/gallery/examples/14_sipworks").build(nil :: never))
	type Cartwheel = typeof(require("../examples/gallery/examples/15_cartwheel").build(nil :: never))

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local gallery = require("../examples/gallery/client/screen")
	local C = Facet.Compose

	local function mount<G>(
		definition: { read build: (ExampleContext) -> G & Screen },
		run: (G, Instance, ExampleContext, engineLib.Engine) -> (),
		prepare: ((ExampleContext, engineLib.Engine) -> ())?
	)
		local engine = engineLib.new()
		local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
		local target = engine.new("ScreenGui")
		local viewport = C.cell({ width = 1280, height = 720 })
		local ctx = Nodes.context {
			Facet = Facet,
			Compose = C,
			runtime = runtime,
			Host = Facet.host(runtime),
			types = engine.types,
			viewport = viewport,
			inputTarget = target,
			worldTarget = engine.new("Folder"),
			runService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService"),
		}
		ctx.UI = Facet.controls(runtime, { types = ctx.types, viewport = viewport })
		if prepare then
			prepare(ctx, engine)
		end
		local build, built = Nodes.capture(definition.build)
		local function render(): Instance
			gallery.configure(ctx)
			return build(ctx).screen()
		end
		local stop, root = Nodes.mount(runtime, render, target, "GuiObject")
		run(built(), root, ctx, engine)
		stop()
		Verify.expect(#target:GetChildren()):toBe(0)
		Verify.expect(#assert(ctx.worldTarget):GetChildren()):toBe(0)
		runtime:dispose()
	end

	verifyHarness:suite("showcase demos", function()
		verifyHarness:case(
			"retains pack equipment and acknowledged hotbar assignments through navigation until reset",
			{
				id = "native_showcase_demos::showcase demos::retains pack equipment and acknowledged hotbar assignments through navigation until reset",
				run = function()
					mount(
						require("../examples/gallery/examples/09_adventurers_pack"),
						function(built: Pack, root: Instance, ctx: ExampleContext, engine: engineLib.Engine)
							local function settle()
								for _ = 1, 90 do
									engine.heartbeat:Fire(1 / 60)
								end
							end
							local navigation = Nodes.as(root:FindFirstChild("PackNavigation", true), "Frame")
							built.model.query:set("lantern")
							built.model.filter:set("tool")
							built.model.path:set({ { id = "item", value = "lantern" } })
							settle()
							Nodes.fire(Nodes.as(root:FindFirstChild("EquipItem", true), "TextButton").Activated)
							Nodes.fire(Nodes.as(root:FindFirstChild("Assign1", true), "TextButton").Activated)
							Verify.expect(built.report().equipped.tool):toBe("lantern")
							Verify.expect(built.report().warmth):toBe(4)
							Verify.expect(built.report().hotbar[1]):toBe("lantern")
							Verify.expect(built.report().hotbar[2]):toBe("sword")
							Verify.expect(Nodes.as(root:FindFirstChild("EquipmentNotice", true), "TextLabel").Text)
								:toBe("Assigned Sunstone lantern to slot 1.")
							Nodes.fire(
								Nodes.as(
									Nodes.as(navigation:FindFirstChild("item"), "Frame"):FindFirstChild("Back", true),
									"TextButton"
								).Activated
							)
							settle()
							Verify.expect(#built.report().path):toBe(0)
							Nodes.fire(Nodes.as(root:FindFirstChild("EquipmentFilters", true), "TextButton").Activated)
							settle()
							built.model.filter:set("boots")
							Nodes.fire(Nodes.as(root:FindFirstChild("ShowEquipment", true), "TextButton").Activated)
							settle()
							Verify.expect((built.model.query:peek())):toBe("lantern")
							Verify.expect((built.model.filter:peek())):toBe("boots")
							Verify.expect(#built.model.filtered:peek()):toBe(0)
							Verify.expect(Nodes.as(root:FindFirstChild("EquipmentFilters", true), "TextButton").Text)
								:toBe("Filters: Boots")
							Verify.expect(built.report().equipped.tool):toBe("lantern")
							Verify.expect(built.report().hotbar[1]):toBe("lantern")
							Nodes.fire(Nodes.as(root:FindFirstChild("EquipmentFilters", true), "TextButton").Activated)
							settle()
							Nodes.fire(Nodes.as(root:FindFirstChild("FilterReset", true), "TextButton").Activated)
							settle()
							Verify.expect(#built.report().path):toBe(0)
							Verify.expect((built.model.query:peek())):toBe("")
							Verify.expect((built.model.filter:peek())):toBe("all")
							Verify.expect(#built.model.filtered:peek()):toBe(8)
							Verify.expect(built.report().equipped.coat):toBe("traveler")
							Verify.expect(built.report().equipped.boots):toBe("boots")
							Verify.expect(built.report().equipped.tool):toBe("sword")
							Verify.expect(built.report().warmth):toBe(2)
							Verify.expect(built.report().hotbar[1]):toBe("sword")
							Verify.expect(built.report().hotbar[2]):toBe("lantern")
							Verify.expect(built.report().hotbar[3]):toBe("pick")
							local grid = Nodes.as(root:FindFirstChild("EquipmentGrid", true), "ScrollingFrame")
							engine.environment.poke(grid, "AbsoluteWindowSize", engine.types.Vector2.new(320, 120))
							grid.CanvasPosition = engine.types.Vector2.new(0, 160)
							settle()
							Verify.expect(grid.CanvasPosition.Y):toBe(160)
							built.reset()
							settle()
							Verify.expect(root:FindFirstChild("EquipmentGrid", true)):toBe(grid)
							Verify.expect(grid.CanvasPosition.Y):toBe(0)
						end
					)
				end,
			}
		)
		verifyHarness:case("keeps saved cars through page changes and restores their appearance", {
			id = "native_showcase_demos::showcase demos::keeps saved cars through page changes and restores their appearance",
			run = function()
				mount(
					require("../examples/gallery/examples/08_garage"),
					function(built: Garage, root: Instance, ctx: ExampleContext)
						built.model.vehicle:set("rover")
						built.model.wheel:set("rally")
						built.save()
						Verify.expect(built.report().presets):toBe(1)
						built.model.vehicle:set("sprint")
						built.model.savedOpen:set(true)
						Nodes.fire(
							Nodes.as(assert(ctx.inputTarget):FindFirstChild("LoadPreset1", true), "TextButton").Activated
						)
						Verify.expect(built.report().vehicle):toBe("rover")
						Verify.expect(built.report().wheels):toBe("rally")
						built.model.savedOpen:set(false)
						Verify.expect(built.report().presets):toBe(1)
						built.reset()
						Verify.expect(built.report().presets):toBe(0)
					end
				)
			end,
		})
		verifyHarness:case("names cars in an anchored popover and reveals saved cars inline", {
			id = "native_showcase_demos::showcase demos::names cars in an anchored popover and reveals saved cars inline",
			run = function()
				mount(
					require("../examples/gallery/examples/08_garage"),
					function(built: Garage, root: Instance, ctx: ExampleContext)
						Nodes.fire(Nodes.as(root:FindFirstChild("SavePreset", true), "TextButton").Activated)
						Verify.expect(assert(ctx.inputTarget):FindFirstChild("PresetName", true) ~= nil):toBe(true)
						Nodes.fire(
							Nodes.as(assert(ctx.inputTarget):FindFirstChild("ConfirmSave", true), "TextButton").Activated
						)
						Verify.expect(built.report().presets):toBe(1)
						built.model.savedOpen:set(true)
						Verify.expect(root:FindFirstChild("LoadPreset1", true) ~= nil):toBe(true)
					end
				)
			end,
		})

		verifyHarness:case(
			"fits the world terminal to its native page bounds through rotation and restores the camera",
			{
				id = "native_showcase_demos::showcase demos::fits the world terminal to its native page bounds through rotation and restores the camera",
				run = function()
					local camera: Camera
					local previous: {
						frame: CFrame,
						kind: Enum.CameraType,
						fov: number,
						mode: Enum.FieldOfViewMode,
						focus: CFrame,
					}
					mount(
						require("../examples/gallery/examples/12_outpost"),
						function(built: Outpost, root: Instance, ctx: ExampleContext, engine: engineLib.Engine)
							local V2, V3 = engine.types.Vector2, engine.types.Vector3
							built.model.worldMode:set(true)
							local bounds = Nodes.as(root:FindFirstChild("WorldTerminalBounds", true), "Frame")
							local console = Nodes.as(assert(ctx.worldTarget):FindFirstChild("ShowcaseConsole"), "Part")
							local surface =
								Nodes.as(assert(ctx.inputTarget):FindFirstChild("OutpostSurface"), "SurfaceGui")
							for _, size in { V2.new(390, 844), V2.new(844, 390), V2.new(1280, 720), V2.new(390, 844) } do
								engine.environment.poke(camera, "ViewportSize", size)
								engine.environment.poke(bounds, "AbsolutePosition", V2.new(16, 180))
								engine.environment.poke(bounds, "AbsoluteSize", V2.new(size.X - 32, size.Y - 250))
								Verify.expect(surface.CanvasSize.X):toBe(math.min(720, bounds.AbsoluteSize.X))
								Verify.expect(surface.CanvasSize.Y):toBe(math.min(520, bounds.AbsoluteSize.Y))
								for _, x in { -1, 1 } do
									for _, y in { -1, 1 } do
										local point = console.CFrame.Position
											+ V3.new(
												x * console.Size.X / 2,
												y * console.Size.Y / 2,
												-console.Size.Z / 2
											)
										local localPoint = camera.CFrame:PointToObjectSpace(point)
										local unit = size.Y
											/ (-2 * localPoint.Z * math.tan(math.rad(camera.FieldOfView / 2)))
										local projected =
											V2.new(size.X / 2 + localPoint.X * unit, size.Y / 2 - localPoint.Y * unit)
										local relative = projected - V2.new(0, 58) - bounds.AbsolutePosition
										Verify.expect(
											relative.X >= -0.001 and relative.X <= bounds.AbsoluteSize.X + 0.001
										)
											:toBe(true)
										Verify.expect(
											relative.Y >= -0.001 and relative.Y <= bounds.AbsoluteSize.Y + 0.001
										)
											:toBe(true)
									end
								end
								Verify.expect(
									(assert(surface:FindFirstChild("TerminalControls", true)):IsA("ScrollingFrame"))
								)
									:toBe(true)
							end
							built.model.worldMode:set(false)
							Verify.expect(camera.CFrame):toBe(previous.frame)
							Verify.expect(camera.CameraType):toBe(previous.kind)
							Verify.expect(camera.FieldOfView):toBe(previous.fov)
							Verify.expect(camera.FieldOfViewMode):toBe(previous.mode)
							Verify.expect(camera.Focus):toBe(previous.focus)
							Verify.expect(#assert(ctx.worldTarget):GetChildren()):toBe(1)
							camera:Destroy()
						end,
						function(ctx, engine)
							local workspace = engine.new("Workspace")
							ctx.worldTarget = workspace
							camera = engine.new("Camera")
							camera.Parent = ctx.worldTarget
							workspace.CurrentCamera = camera
							engine.environment.poke(camera, "ViewportSize", engine.types.Vector2.new(1280, 720))
							engine.environment.fakeOn(
								camera,
								"ScreenPointToRay",
								function(self: Camera, x: number, y: number)
									local size = self.ViewportSize
									local tangent = math.tan(math.rad(self.FieldOfView / 2))
									local direction = engine.types.Vector3.new(
										(x - size.X / 2) * 2 * tangent / size.Y,
										(size.Y / 2 - y - 58) * 2 * tangent / size.Y,
										-1
									)
									return { Direction = self.CFrame:VectorToWorldSpace(direction.Unit) }
								end
							)
							previous = {
								frame = camera.CFrame,
								kind = camera.CameraType,
								fov = camera.FieldOfView,
								mode = camera.FieldOfViewMode,
								focus = camera.Focus,
							}
						end
					)
				end,
			}
		)
		verifyHarness:case("opens every arcade game from the retained navigation", {
			id = "native_showcase_demos::showcase demos::opens every arcade game from the retained navigation",
			run = function()
				local arcade: { read build: (ExampleContext) -> Arcade } =
					require("../examples/gallery/examples/13_arcade")
				mount(arcade, function(built: Arcade, _root: Instance, _ctx: ExampleContext, _engine: engineLib.Engine)
					for _, page in { "word", "crossword", "match3", "outpost", "word" } do
						Verify.expect((built.select(page))):toBe(true)
						Verify.expect(built.report().active):toBe(page)
					end
				end)
			end,
		})
		verifyHarness:case("keeps recipe history and ingredient checks while following related blends", {
			id = "native_showcase_demos::showcase demos::keeps recipe history and ingredient checks while following related blends",
			run = function()
				local sipworks: { read build: (ExampleContext) -> Sipworks } =
					require("../examples/gallery/examples/14_sipworks")
				mount(
					sipworks,
					function(built: Sipworks, _root: Instance, _ctx: ExampleContext, _engine: engineLib.Engine)
						built.open("amber-harvest")
						built.model.servings:set(3)
						built.model.gathered["amber-harvest/cinnamon"]:set(true)
						built.push("ingredient", "cinnamon")
						built.push("recipe", "copper-chai")
						Verify.expect(#built.report().path):toBe(3)
						built.back()
						Verify.expect(built.report().path[2].value):toBe("cinnamon")
						built.back()
						Verify.expect(built.report().path[1].value):toBe("amber-harvest")
						Verify.expect(built.report().servings):toBe(3)
						Verify.expect((built.model.gathered["amber-harvest/cinnamon"]:peek())):toBe(true)
						Verify.expect((built.select("saved"))):toBe(true)
						Verify.expect((built.select("all"))):toBe(true)
					end
				)
			end,
		})
		verifyHarness:case("clears the recipe search and uses stack Back in the wide detail pane", {
			id = "native_showcase_demos::showcase demos::clears the recipe search and uses stack Back in the wide detail pane",
			run = function()
				mount(
					require("../examples/gallery/examples/14_sipworks"),
					function(built: Sipworks, root: Instance, ctx: ExampleContext, engine: engineLib.Engine)
						local navigation = Nodes.as(root:FindFirstChild("RecipeNavigation", true), "Frame")
						Verify.expect(navigation ~= nil):toBe(true)
						local back = Nodes.maybe(navigation:FindFirstChild("Back", true), "GuiObject")
						Verify.expect(back == nil or not back.Visible):toBe(true)
						built.model.query:set("cinnamon")
						Nodes.fire(
							Nodes.as(
								Nodes.as(root:FindFirstChild("FindRecipe", true), "Frame"):FindFirstChild("Clear", true),
								"TextButton"
							).Activated
						)
						Verify.expect((built.model.query:peek())):toBe("")
						built.open("amber-harvest")
						for _ = 1, 90 do
							engine.heartbeat:Fire(1 / 60)
						end
						built.push("ingredient", "cinnamon")
						for _ = 1, 90 do
							engine.heartbeat:Fire(1 / 60)
						end
						Nodes.fire(
							Nodes.as(
								Nodes.as(navigation:FindFirstChild("ingredient"), "Frame"):FindFirstChild("Back", true),
								"TextButton"
							).Activated
						)
						Verify.expect(#built.report().path):toBe(1)
						for _ = 1, 90 do
							engine.heartbeat:Fire(1 / 60)
						end
						Nodes.fire(
							Nodes.as(
								Nodes.as(navigation:FindFirstChild("recipe"), "Frame"):FindFirstChild("Back", true),
								"TextButton"
							).Activated
						)
						Verify.expect(#built.report().path):toBe(0)
					end
				)
			end,
		})
		verifyHarness:case("puts Cartwheel Close on the action ring and inspects the order inline", {
			id = "native_showcase_demos::showcase demos::puts Cartwheel Close on the action ring and inspects the order inline",
			run = function()
				mount(
					require("../examples/gallery/examples/15_cartwheel"),
					function(built: Cartwheel, root: Instance, ctx: ExampleContext)
						Nodes.fire(
							Nodes.as(
								Nodes.as(root:FindFirstChild("Actions_101", true), "Frame"):FindFirstChild("Launcher"),
								"TextButton"
							).Activated
						)
						local close =
							Nodes.as(assert(ctx.inputTarget):FindFirstChild("$navigation", true), "TextButton")
						Verify.expect(close ~= nil):toBe(true)
						Nodes.fire(close.Activated)
						built.inspect(101)
						Verify.expect(
							Nodes.as(root:FindFirstChild("Order_101", true), "Frame"):FindFirstChild("Potion", true)
								~= nil
						):toBe(true)
					end
				)
			end,
		})
	end)
end
