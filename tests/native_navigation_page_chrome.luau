--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	type Use = FixtureComposeTypes.Use
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local Compose = require("../src/vendor/compose/src/core")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("omits owned-page chrome without removing Back or selection restoration", function()
		local path = Compose.cell<<{ Navigation.NavigationEntry<number> }>>({})
		local chrome = Compose.cell<<"automatic" | "hidden">>("hidden")
		local world = setup(function(UI: FacetControls)
			local spec: NavigationProps.NavigationStackSpec<number> = {
				path = path,
				chrome = "hidden",
				transition = false,
				root = typed<<Navigation.NavigationDestination<number>>>({
					title = "Home",
					content = function()
						return UI.Button "HomeAction" { label = "Open" }
					end,
				}),
				destinations = {
					owned = typed<<Navigation.NavigationDestination<number>>>({
						title = "",
						chrome = chrome,
						content = function()
							return UI.Button "OwnedHeader" { label = "My own header" }
						end,
					}),
					inherited = typed<<Navigation.NavigationDestination<number>>>({
						title = "Inherited",
						content = function()
							return UI.Button "InheritedAction" { label = "Page" }
						end,
					}),
				},
			}
			return UI.NavigationStack "Stack"(spec)
		end, { motionLevel = "none" })
		local stack = Nodes.as(find(world.screen, "Stack"), "Frame")
		local Vector2, UDim2 = world.engine.types.Vector2, world.engine.types.UDim2
		expect(find(stack, "Back")):toBeNil()
		world.gui.SelectedObject = Nodes.as(find(stack, "HomeAction"), "TextButton")
		for _, size in { Vector2.new(320, 640), Vector2.new(390, 844), Vector2.new(844, 390) } do
			world.engine.environment.poke(VerifyRoblox.assertInstance(stack), "AbsoluteSize", size)
			path:set({ { id = "owned", value = 1 } })
			world.settle()
			local page = Nodes.as(find(stack, "owned"), "Frame")
			local destination = Nodes.as(find(page, "Destination"), "Frame")
			expect(destination.Position.Y.Offset):toBe(0)
			expect(destination.Size):toBe(UDim2.fromScale(1, 1))
			expect(Nodes.as(find(page, "NavigationBar"), "Frame").Visible):toBe(false)
			expect(find(page, "Back")):toBeNil()
			local action = Nodes.as(find(world.screen, "NavigationBack"), "InputAction")
			expect(Nodes.as(action.Parent, "InputContext").Enabled):toBe(true)
			Nodes.fire(action.Pressed)
			world.settle()
			expect(#path:peek()):toBe(0)
			expect(world.gui.SelectedObject):toBe(find(stack, "HomeAction"))
		end
		path:set({ { id = "inherited" } })
		expect(Nodes.as(find(find(stack, "inherited"), "Destination"), "Frame").Position.Y.Offset):toBe(0)
		path:set({ { id = "owned" } })
		chrome:set("automatic")
		expect(Nodes.as(find(find(stack, "owned"), "NavigationBar"), "Frame").Visible):toBe(true)
		expect(Nodes.as(find(find(stack, "owned"), "Destination"), "Frame").Position.Y.Offset > 0):toBe(true)
		chrome:set("hidden")
		for _, origin in { 25, 200 } do
			Nodes.fire(Nodes.as(find(world.screen, "Stack"), "Frame").InputBegan, {
				UserInputType = world.engine.types.Enum.UserInputType.Touch,
				Position = world.engine.types.Vector3.new(origin, 0, 0),
			})
			Nodes.fire(
				Nodes.as(find(world.screen, "Stack"), "Frame").TouchSwipe,
				world.engine.types.Enum.SwipeDirection.Right,
				1
			)
			expect(#path:peek()):toBe(1)
		end
		Nodes.fire(Nodes.as(find(world.screen, "Stack"), "Frame").InputBegan, {
			UserInputType = world.engine.types.Enum.UserInputType.Touch,
			Position = world.engine.types.Vector3.new(0, 0, 0),
		})
		Nodes.fire(
			Nodes.as(find(world.screen, "Stack"), "Frame").TouchSwipe,
			world.engine.types.Enum.SwipeDirection.Right,
			1
		)
		expect(#path:peek()):toBe(0)
		world.stop()
	end)

	case("hides the root page's top bar strip while a destination covers the page", function()
		local path = Compose.cell<<{ Navigation.NavigationEntry<number> }>>({})
		local wallet: Frame? = nil
		local world = setup(function(UI: FacetControls, _, engine, gui)
			engine.environment.poke(
				VerifyRoblox.assertInstance(gui),
				"TopbarInset",
				engine.types.Rect.new(164, 0, 844, 58)
			)
			local spec: NavigationProps.NavigationStackSpec<number> = {
				path = path,
				transition = false,
				root = typed<<Navigation.NavigationDestination<number>>>({
					title = "Home",
					content = function()
						local region = UI.Region "Wallet" {
							zone = "topbar",
							rank = 1,
							UI.Text { text = "12.4K Credits" },
						}
						wallet = region
						return UI.Composition "Hud" { region }
					end,
				}),
				destinations = {
					shop = typed<<Navigation.NavigationDestination<number>>>({
						title = "Shop",
						content = function()
							return UI.Button "Buy" { label = "Buy" }
						end,
					}),
				},
			}
			return UI.NavigationStack "Stack"(spec)
		end, { motionLevel = "none" })
		local strip = Nodes.as(assert(wallet):FindFirstAncestorWhichIsA("ScreenGui"), "ScreenGui")
		expect(strip.Name):toBe("CompositionTopbar")
		expect(strip.Enabled):toBe(true)
		path:set({ { id = "shop", value = 1 } })
		world.settle()
		expect(Nodes.as(find(world.screen, "@root"), "Frame").Visible):toBe(false)
		expect(strip.Enabled):toBe(false)
		path:set({})
		world.settle()
		expect(strip.Enabled):toBe(true)
		world.stop()
	end)

	case("moves the whole owned-header page and retains it through departure", function()
		local path = Compose.cell<<{ Navigation.NavigationEntry<unknown> }>>({})
		local world = setup(function(UI: FacetControls)
			local spec: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				chrome = "hidden",
				root = typed<<Navigation.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Button "RootAction" { label = "Root" }
					end,
				}),
				destinations = {
					detail = typed<<Navigation.NavigationDestination<unknown>>>({
						content = function(): Instance
							return UI.Button "OwnedHeader" { label = "Own header" }
						end,
					}),
				},
			}
			return UI.NavigationStack "OwnedMotion"(spec)
		end)
		local stack = Nodes.as(find(world.screen, "OwnedMotion"), "Frame")
		world.gui.SelectedObject = Nodes.as(find(stack, "RootAction"), "TextButton")
		path:set({ { id = "detail" } })
		local page = Nodes.as(find(stack, "detail"), "Frame")
		expect(page.Position.X.Scale):toBe(1)
		local last = 1
		for _ = 1, 12 do
			world.engine.heartbeat:Fire(1 / 60)
			expect(page.Position.X.Scale < last):toBe(true)
			expect(Nodes.as(find(page, "Destination"), "Frame").Size):toBe(world.engine.types.UDim2.fromScale(1, 1))
			expect(Nodes.as(find(page, "NavigationBar"), "Frame").Visible):toBe(false)
			expect(find(page, "Back")):toBeNil()
			last = page.Position.X.Scale
		end
		world.settle()
		path:set({})
		expect(not world.engine.environment.isAlive(page)):toBe(false)
		expect(page.Interactable):toBe(false)
		world.engine.heartbeat:Fire(1 / 60)
		expect(page.Position.X.Scale > 0):toBe(true)
		world.settle()
		expect(not world.engine.environment.isAlive(page)):toBe(true)
		expect(world.gui.SelectedObject):toBe(find(stack, "RootAction"))
		world.stop()
	end)

	case("leaves a sibling's selection alone when the stack pops to an empty root", function()
		local path = Compose.cell<<{ Navigation.NavigationEntry<unknown> }>>({})
		local world = setup(function(UI: FacetControls)
			local spec: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				chrome = "hidden",
				root = typed<<Navigation.NavigationDestination<unknown>>>({
					content = function(): Instance
						return UI.Text "Empty" { text = "Nothing here" }
					end,
				}),
				destinations = {
					detail = typed<<Navigation.NavigationDestination<unknown>>>({
						content = function(): Instance
							return UI.Button "DetailAction" { label = "Detail" }
						end,
					}),
				},
			}
			return UI.VStack "Room" {
				UI.Button "Sibling" { label = "Sibling" },
				UI.NavigationStack "App"(spec),
			}
		end)
		local stack = Nodes.as(find(world.screen, "App"), "Frame")
		local sibling = Nodes.as(find(world.screen, "Sibling"), "TextButton")
		path:set({ { id = "detail" } })
		world.settle()
		expect(world.gui.SelectedObject):toBe(nil)
		world.gui.SelectedObject = Nodes.as(find(stack, "DetailAction"), "TextButton")
		world.settle()
		world.gui.SelectedObject = sibling
		path:set({})
		world.settle()
		expect(world.gui.SelectedObject):toBe(sibling)
		path:set({ { id = "detail" } })
		world.settle()
		expect(world.gui.SelectedObject):toBe(find(stack, "DetailAction"))
		world.stop()
	end)

	it("owns gameplay suspension across destination replacement and restores prior input", function()
		for _, inKart in { true, false } do
			local path = Compose.cell<<{ Navigation.NavigationEntry<unknown> }>>({})
			local driving = Compose.cell(inKart)
			local disposed: { [string]: boolean } = {}
			local writes = 0
			local gameplay: InputContext
			local suspended: Compose.ReadOnlyValue<boolean>
			local world = setup(function(UI: FacetControls, _Host: RobloxHost, engine)
				gameplay = engine.new("InputContext")
				suspended = UI.environment().gameplaySuspended
				Compose.watch(function(use: Compose.Use)
					gameplay.Enabled = use(driving) and not use(suspended)
					writes += 1
				end)
				local function destination(name: string): Navigation.NavigationDestination<unknown>
					return {
						content = function(): Instance
							Compose.cleanup(function()
								disposed[name] = true
							end)
							return UI.Button { label = name }
						end,
					}
				end
				local controlProps: NavigationProps.NavigationStackSpec<unknown> = {
					path = path,
					chrome = "hidden",
					root = {
						content = function(): Instance
							return UI.Button { label = "Gameplay" }
						end,
					},
					destinations = { first = destination("first"), second = destination("second") },
				}
				return UI.NavigationStack(controlProps)
			end, { suspendGameplay = true })
			expect(gameplay.Enabled):toBe(inKart)
			path:set({ { id = "first" } })
			world.settle()
			expect(gameplay.Enabled):toBe(false)
			expect(world.gui.TouchControlsEnabled):toBe(false)
			local before = writes
			path:set({ { id = "first" }, { id = "second" } })
			path:set({ { id = "second" } })
			expect(writes):toBe(before)
			world.settle()
			expect(disposed.first):toBe(true)
			driving:set(not inKart)
			expect(gameplay.Enabled):toBe(false)
			path:set({})
			expect(gameplay.Enabled):toBe(not inKart)
			expect(world.gui.TouchControlsEnabled):toBe(true)
			world.settle()
			expect(disposed.second):toBe(true)
			path:set({ { id = "first" } })
			expect(suspended:peek()):toBe(true)
			world.stop()
			expect(gameplay.Enabled):toBe(not inKart)
			expect(world.gui.TouchControlsEnabled):toBe(true)
		end
	end)

	case("a stack that is off the screen does not hold play", function()
		local path = Compose.cell<<{ Navigation.NavigationEntry<unknown> }>>({ { id = "shop" } })
		local visible = Compose.cell(true)
		local suspended: Compose.ReadOnlyValue<boolean>
		local stack: Instance
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			suspended = UI.environment().gameplaySuspended
			local stackProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = path,
				chrome = "hidden",
				root = {
					content = function(): Instance
						return UI.Button { label = "Gameplay" }
					end,
				},
				destinations = {
					shop = {
						content = function(): Instance
							return UI.Button { label = "Shop" }
						end,
					},
				},
			}
			stack = UI.NavigationStack(stackProps)
			return Host.Frame "Shell" { Visible = visible, stack }
		end, { suspendGameplay = true })
		world.settle()
		expect(suspended:peek()):toBe(true)
		expect(world.gui.TouchControlsEnabled):toBe(false)
		visible:set(false)
		expect(suspended:peek()):toBe(false)
		expect(world.gui.TouchControlsEnabled):toBe(true)
		visible:set(true)
		expect(suspended:peek()):toBe(true)
		local shell = stack.Parent
		stack.Parent = nil
		expect(suspended:peek()):toBe(false)
		expect(world.gui.TouchControlsEnabled):toBe(true)
		stack.Parent = shell
		expect(suspended:peek()):toBe(true)
		world.stop()

		local opened = Compose.cell(false)
		local kept = Compose.cell<<{ Navigation.NavigationEntry<unknown> }>>({})
		local held: Compose.ReadOnlyValue<boolean>
		local sheetWorld = setup(function(UI: FacetControls, Host: RobloxHost)
			held = UI.environment().gameplaySuspended
			local pagesProps: NavigationProps.NavigationStackSpec<unknown> = {
				path = kept,
				chrome = "hidden",
				root = {
					content = function(): Instance
						return UI.Button { label = "Paddock" }
					end,
				},
				destinations = {
					garage = {
						content = function(): Instance
							return UI.Button { label = "Garage" }
						end,
					},
				},
			}
			local pages = UI.NavigationStack(pagesProps)
			return Host.Frame {
				UI.Sheet {
					isPresented = opened,
					content = function(): Instance
						return pages
					end,
				},
			}
		end, { suspendGameplay = true })
		opened:set(true)
		kept:set({ { id = "garage" } })
		sheetWorld.settle()
		expect(held:peek()):toBe(true)
		opened:set(false)
		sheetWorld.settle()
		expect(#kept:peek()):toBe(1)
		expect(held:peek()):toBe(false)
		expect(sheetWorld.gui.TouchControlsEnabled):toBe(true)
		sheetWorld.stop()
	end)

	it("keeps gameplay suspended until both a page and a Sheet over it close", function()
		for _, pageFirst in { true, false } do
			local path = Compose.cell<<{ Navigation.NavigationEntry<unknown> }>>({})
			local opened = Compose.cell(false)
			local suspended: Compose.ReadOnlyValue<boolean>
			local world = setup(function(UI: FacetControls, Host: RobloxHost)
				suspended = UI.environment().gameplaySuspended
				local navigationstackProps1: NavigationProps.NavigationStackSpec<unknown> = {
					path = path,
					chrome = "hidden",
					root = {
						content = function(): Instance
							return UI.Button { label = "Gameplay" }
						end,
					},
					destinations = {
						shop = {
							content = function(): Instance
								return UI.Button { label = "Shop" }
							end,
						},
					},
				}
				return Host.Frame {
					UI.NavigationStack(navigationstackProps1),
					UI.Sheet {
						isPresented = opened,
						content = function(): Instance
							return Host.Frame {}
						end,
					},
				}
			end, { suspendGameplay = true })
			expect(suspended:peek()):toBe(false)
			world.gui.TouchControlsEnabled = false
			path:set({ { id = "shop" } })
			world.gui.TouchControlsEnabled = true
			expect(world.gui.TouchControlsEnabled):toBe(false)
			opened:set(true)
			world.settle()
			expect(suspended:peek()):toBe(true)
			expect(world.gui.TouchControlsEnabled):toBe(false)
			if pageFirst then
				path:set({})
			else
				opened:set(false)
			end
			world.settle()
			expect(suspended:peek()):toBe(true)
			expect(world.gui.TouchControlsEnabled):toBe(false)
			if pageFirst then
				opened:set(false)
			else
				path:set({})
			end
			world.settle()
			expect(suspended:peek()):toBe(false)
			expect(world.gui.TouchControlsEnabled):toBe(true)
			world.stop()
		end
	end)
end
