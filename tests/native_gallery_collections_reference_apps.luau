--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ExampleContext = typeof(require("@repo/examples/types").Context)
	local viewport = require("./native_gallery_collections_fixtures").viewport;
	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
		type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

		local ComposeCore = require("../src/vendor/compose/src/core")
		type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
		type Use = <T>(ReadOnlyValue<T>) -> T

		local Facet = require("../src")
		local engineLib = require("./lib/native_engine")
		local playlistExample = require("../examples/gallery/examples/02_playlist_table")
		local Compose: ComposeModule = Facet.Compose

		local find = Nodes.find

		local function within(node: Instance, ...: string): Instance?
			local at: Instance? = node
			for _, name in { ... } do
				at = find(at, name)
				if at == nil then
					return nil
				end
			end
			return at
		end

		local function press(node: ScreenGui, ...: string)
			local target = assert(within(node, ...), `no {table.concat({ ... }, "/")}`)
			Nodes.fire(Nodes.as(target, "TextButton").Activated)
		end

		describe("native parity reference applications", function()
			describe("Tables and radial menus", function()
				local function controlsFor(engine: engineLib.Engine, target: Folder, extra: ControlOptions?)
					local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
					local gui, input = engine.new("GuiService"), engine.new("UserInputService")
					engine.environment.fakeOn(input, "GetFocusedTextBox", function()
						return nil
					end)
					engine.environment.fakeOn(input, "IsKeyDown", function()
						return false
					end)
					local config: ControlOptions = {
						types = engine.types,
						guiService = gui,
						services = { GuiService = gui, UserInputService = input },
						inputParent = target,
						motionLevel = "none",
					}
					Nodes.merge(config, extra)
					return runtime, Facet.controls(runtime, config), gui, input
				end

				local function mountGallery()
					local engine = engineLib.new()
					local target = engine.new("Folder")
					local viewport = Compose.cell({ width = 1280, height = 720 })
					local runtime, UI, gui = controlsFor(engine, target, { viewport = viewport })
					local ctx: ExampleContext = {
						Facet = Facet,
						Compose = Compose,
						runtime = runtime,
						Host = Facet.host(runtime),
						types = engine.types,
						viewport = viewport,
						guiService = gui,
						UI = UI,
					}
					local built: typeof(playlistExample.build(ctx))? = nil
					local stop, node = Nodes.mount(runtime, function()
						local result = playlistExample.build(ctx)
						built = result
						Compose.cleanup(result.dispose)
						return ctx.Host.ScreenGui "DemoScreen" { result.screen() }
					end, target, "ScreenGui")
					return {
						built = assert(built),
						node = node,
						engine = engine,
						target = target,
						stop = function()
							stop()
							runtime:dispose()
						end,
					}
				end

				local function vector(engine: engineLib.Engine, x: number, y: number)
					return engine.types.Vector2.new(x, y)
				end

				type World = typeof(mountGallery())

				describe("Playlist example", function()
					local case = Cases.bdd(it, "native_gallery_collections::Playlist example::")
					local function prepare(world: World)
						local body = Nodes.as(find(world.node, "Body"), "ScrollingFrame")
						world.engine.environment.poke(body, "AbsoluteSize", vector(world.engine, 900, 288))
						world.engine.environment.poke(
							body,
							"AbsoluteWindowSize",
							vector(world.engine, 900 - body.ScrollBarThickness, 288)
						)
						return body
					end

					local function click(world: World, kind: string, count: number?)
						local E = world.engine.types.Enum
						return {
							UserInputType = if kind == "mouse"
								then E.UserInputType.MouseButton1
								elseif kind == "touch" then E.UserInputType.Touch
								else E.UserInputType.Keyboard,
							KeyCode = if kind == "key" then E.KeyCode.Return else E.KeyCode:FromValue(0),
							UserInputState = E.UserInputState.End,
						},
							count or 1
					end

					case("explains empty filter results and an empty playlist without losing Restore", function()
						local world = mountGallery()
						prepare(world)
						local message = Nodes.as(find(world.node, "EmptyResult"), "TextLabel")
						expect(message ~= nil):toBe(true)
						expect(message.Visible):toBe(false)
						world.built.filterText:set("zz-no-match")
						expect(#world.built.from:peek()):toBe(0)
						expect(message.Visible):toBe(true)
						expect(message.Text):toBe("No tracks match this filter. Clear the filter to show all tracks.")
						expect(message.TextWrapped):toBe(true)
						world.built.filterText:set("")
						expect(message.Visible):toBe(false)
						expect(#world.built.from:peek()):toBe(6)
						for _, id in { "neon", "drift", "turbo", "pit", "photo", "apex" } do
							world.built.removeTrack(id)
						end
						expect(message.Visible):toBe(true)
						expect(message.Text):toBe(
							"No tracks in this playlist. Restore the original playlist to add them again."
						)
						expect(Nodes.as(find(world.node, "Restore"), "TextButton").Visible):toBe(true)
						press(world.node, "Restore")
						expect(message.Visible):toBe(false)
						expect(#world.built.from:peek()):toBe(6)
						world.stop()
					end)

					case("aligns name artist and rating columns under their headers", function()
						local world = mountGallery()
						local body = Nodes.as(prepare(world), "ScrollingFrame")
						for _, label in body:GetDescendants() do
							if label:IsA("TextLabel") then
								world.engine.environment.poke(label, "TextFits", true)
							end
						end

						local header = Nodes.as(find(world.node, "Header"), "ScrollingFrame")
						local row = Nodes.as(find(body, "neon"), "Frame")
						local cells = Nodes.as(find(row, "Row"), "Frame")
						expect(header.Position.X.Offset):toBe(Nodes.as(find(row, "Cells"), "Frame").Position.X.Offset)
						expect(header.Size.X.Offset):toBe(
							body.AbsoluteWindowSize.X + Nodes.as(find(row, "Cells"), "Frame").Size.X.Offset
						)
						local E = world.engine.types.Enum
						local allocated = 0
						for _, id in { "name", "artist", "rating" } do
							local width = Nodes.as(header:FindFirstChild(id), "Frame").Size.X.Offset
							allocated += width
							expect(width >= (if id == "rating" then 144 elseif id == "name" then 90 else 72)):toBe(true)
							expect(Nodes.as(cells:FindFirstChild(id), "Frame").Size):toBe(
								Nodes.as(header:FindFirstChild(id), "Frame").Size
							)
							expect(
								assert(
									Nodes.as(header:FindFirstChild(id), "Frame"):FindFirstChildWhichIsA("UIFlexItem")
								).FlexMode
							):toBe(if id ~= "rating" then E.UIFlexMode.Fill else E.UIFlexMode.None)
						end
						expect(allocated):toBe(header.Size.X.Offset)
						world.built.columnWidths:set({ name = 290 })
						expect(Nodes.as(header:FindFirstChild("name"), "Frame").Size.X.Offset):toBe(290)
						expect(Nodes.as(cells:FindFirstChild("name"), "Frame").Size.X.Offset):toBe(290)
						expect(Nodes.as(cells:FindFirstChild("rating"), "Frame").Size.X.Offset):toBe(144)
						expect(world.built.widths()):toBe("Name 290px · Artist auto · Rating locked")
						world.stop()
					end)

					case(
						"plays on a double click Return or touch tap while a single or slow click only selects",
						function()
							local world = mountGallery()
							local body = Nodes.as(prepare(world), "ScrollingFrame")
							local label = Nodes.as(find(world.node, "NowPlaying"), "TextLabel")
							local function hit(id: string)
								return find(Nodes.as(find(body, id), "Frame"), "RowHit")
							end
							local function selected(id: string): boolean
								return Nodes.as(find(Nodes.as(find(body, id), "Frame"), "Row"), "Frame")
									:GetAttribute("FacetSelected") == true
							end
							expect(label.Text):toBe(
								"Nothing playing — double-click a row, or press Return on a focused one"
							)
							Nodes.fire(Nodes.as(hit("neon"), "TextButton").Activated, click(world, "mouse", 1))
							expect((selected("neon"))):toBe(true)
							expect((world.built.nowPlaying:peek())):toBeNil()
							expect(label.Text):toBe(
								"Nothing playing — double-click a row, or press Return on a focused one"
							)
							Nodes.fire(Nodes.as(hit("neon"), "TextButton").Activated, click(world, "mouse", 2))
							expect((world.built.nowPlaying:peek())):toBe("Neon Straightaway")
							expect(label.Text):toBe("Now playing — Neon Straightaway")
							expect((selected("neon"))):toBe(true)
							Nodes.fire(Nodes.as(hit("drift"), "TextButton").Activated, click(world, "mouse", 1))
							Nodes.fire(Nodes.as(hit("drift"), "TextButton").Activated, click(world, "mouse", 1))
							expect(label.Text):toBe("Now playing — Neon Straightaway")
							expect((selected("drift"))):toBe(true)
							expect((selected("neon"))):toBe(false)
							Nodes.fire(Nodes.as(hit("turbo"), "TextButton").Activated, click(world, "touch", 1))
							expect(label.Text):toBe("Now playing — Turbo Cascade")
							Nodes.fire(Nodes.as(hit("pit"), "TextButton").Activated, click(world, "key", 1))
							expect(label.Text):toBe("Now playing — Pit Lane Shuffle")
							press(world.node, "Restore")
							expect((world.built.nowPlaying:peek())):toBeNil()
							expect(label.Text):toBe(
								"Nothing playing — double-click a row, or press Return on a focused one"
							)
							world.stop()
						end
					)
				end)
			end)
		end)
	end)(verifyHarness)
end
