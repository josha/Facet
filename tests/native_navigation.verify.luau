--!strict
local typed = require("./lib/typed")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureComposeTypes = require("../src/vendor/compose/src/core")
	type Use = FixtureComposeTypes.Use
	local NavigationProps = require("../src/ui/navigation_props")
	local Facet = require("../src")

	describe("native navigation controls", function()
		require("./native_navigation_drafts")(verifyHarness)
		require("./native_navigation_overlay_indicators")(verifyHarness)
		require("./native_navigation_page_chrome")(verifyHarness)
		require("./native_navigation_tab_tracks")(verifyHarness)
		require("./native_navigation_route_identity")(verifyHarness)
		require("./native_navigation_page_view")(verifyHarness)
		require("./native_navigation_combo_commits")(verifyHarness)
		require("./native_navigation_shortcuts")(verifyHarness)
		require("./native_navigation_bar_visibility")(verifyHarness)
		require("./native_navigation_alerts")(verifyHarness)
		require("./native_navigation_picker_style")(verifyHarness)
		require("./native_navigation_adaptive_pickers")(verifyHarness)
		require("./native_navigation_callouts")(verifyHarness)
		require("./native_navigation_disclosures")(verifyHarness)
		require("./native_navigation_full_screen")(verifyHarness)
		require("./native_navigation_replacements")(verifyHarness)
		require("./native_navigation_sheets")(verifyHarness)
	end);

	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
		type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
		type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)

		local FixtureComposeTypes = require("../src/vendor/compose/src/core")
		local FixtureNavigationTypes = require("../src/ui/navigation_types")
		type Use = FixtureComposeTypes.Use

		local engineLib = require("./lib/native_engine")
		local Compose: ComposeModule = Facet.Compose

		type World = {
			engine: engineLib.Engine,
			runtime: ComposeRuntime,
			gui: GuiService,
			input: UserInputService,
			screen: ScreenGui,
			stop: () -> (),
		}

		local function setup(
			build: (Facet.Controls, RobloxHost, engineLib.Engine) -> Facet.Child,
			options: Nodes.Fields?
		): World
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			gui.GuiNavigationEnabled = true
			gui.AutoSelectGuiEnabled = true
			gui.TouchControlsEnabled = true
			engine.environment.fakeOn(gui, "GetInsetArea", function()
				return engine.types.Rect.new(0, 0, 1280, 720)
			end)
			engine.environment.fakeOn(gui, "GetGuiInset", function()
				return engine.types.Vector2.zero, engine.types.Vector2.zero
			end)
			local input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetLastInputType", function()
				return engine.types.Enum.UserInputType.Keyboard
			end)
			for _, method in { "IsKeyDown", "IsGamepadButtonDown" } do
				engine.environment.fakeOn(input, method, function()
					return false
				end)
			end
			for _, method in { "GetNavigationGamepads", "GetKeysPressed", "GetMouseButtonsPressed", "GetGamepadState" } do
				engine.environment.fakeOn(input, method, function()
					return {}
				end)
			end
			engine.environment.fakeOn(input, "IsKeyDown", function()
				return false
			end)
			local config: ControlOptions = {
				types = engine.types,
				guiService = gui,
				services = {
					GuiService = gui,
					UserInputService = input,
				},
			}
			Nodes.merge(config, options)
			local UI = Facet.controls(runtime, config)
			local Host = Facet.host(runtime)
			local stop, screen = Nodes.mount(runtime, function()
				return Host.ScreenGui { build(UI, Host, engine) }
			end, engine.new("Folder"), "ScreenGui")
			return {
				engine = engine,
				runtime = runtime,
				gui = gui,
				input = input,
				screen = screen,
				stop = function()
					stop()
					runtime:dispose()
				end,
			}
		end

		local find = Nodes.find

		local function mountError(build: (Facet.Controls, RobloxHost) -> Facet.Child): string?
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			gui.GuiNavigationEnabled = true
			gui.AutoSelectGuiEnabled = true
			gui.TouchControlsEnabled = true
			engine.environment.fakeOn(gui, "GetInsetArea", function()
				return engine.types.Rect.new(0, 0, 1280, 720)
			end)
			engine.environment.fakeOn(gui, "GetGuiInset", function()
				return engine.types.Vector2.zero, engine.types.Vector2.zero
			end)
			local UI =
				Facet.controls(runtime, { types = engine.types, guiService = gui, services = { GuiService = gui } })
			local Host = Facet.host(runtime)
			local ok, message = pcall(function()
				local stop = runtime.mount(function()
					return Host.ScreenGui { build(UI, Host) }
				end, engine.new("Folder"))
				stop()
			end)
			runtime:dispose()
			return if ok then nil else tostring(message)
		end

		local function refuses(message: string, build: (Facet.Controls, RobloxHost) -> Facet.Child): boolean
			local failure = mountError(build)
			return failure ~= nil and string.find(failure, message, 1, true) ~= nil
		end

		local function V2(world: World, x: number, y: number): Vector2
			return world.engine.types.Vector2.new(x, y)
		end

		local function page(
			Host: RobloxHost,
			name: string,
			builds: { [string]: number }?,
			cleanups: { [string]: number }?
		): () -> Frame
			return function()
				if builds then
					builds[name] = (builds[name] or 0) + 1
				end
				if cleanups then
					local counts = cleanups
					Compose.cleanup(function()
						counts[name] = (counts[name] or 0) + 1
					end)
				end
				return Host.Frame(name .. "Body")({})
			end
		end

		describe("native parity navigation", function()
			it("sizes segments by fill or hug without replacing them and refuses unknown sizing", {
				id = "native_navigation::native parity navigation::sizes segments by fill or hug without replacing them and refuses unknown sizing",
				run = function()
					local sizing, selected =
						(function(value: "fill" | "hug"): FixtureComposeTypes.Value<"fill" | "hug">
							return Compose.cell(value)
						end)("fill"), Compose.cell("a")
					local world = setup(function(UI: FacetControls)
						local spec: NavigationProps.SinglePickerSpec<string> = {
							selected = selected,
							style = "segmented",
							sizing = sizing,
							options = {
								typed<<FixtureNavigationTypes.PickerOption<string>>>({ value = "a", label = "A" }),
								typed<<FixtureNavigationTypes.PickerOption<string>>>({
									value = "b",
									label = "Much longer",
								}),
							},
						}
						return UI.Picker(spec)
					end)
					local Enum = world.engine.types.Enum
					local picker = Nodes.as(find(world.screen, "Picker"), "ScrollingFrame")
					local layout = assert(picker:FindFirstChildWhichIsA("UIListLayout"))
					local a = Nodes.as(find(picker, "a"), "TextButton")
					expect(layout.HorizontalFlex):toBe(Enum.UIFlexAlignment.Fill)
					expect(a.AutomaticSize):toBe(Enum.AutomaticSize.X)
					expect(a.Size.Y.Scale):toBe(0)
					expect(a.Size.Y.Offset):toBe(44)
					sizing:set("hug")
					expect(layout.HorizontalFlex):toBe(Enum.UIFlexAlignment.None)
					expect((find(picker, "a"))):toBe(a)
					sizing:set("fill")
					expect(layout.HorizontalFlex):toBe(Enum.UIFlexAlignment.Fill)
					world.stop()
					expect((refuses("Picker.sizing must be fill or hug", function(UI: FacetControls)
						local controlProps = {
							selected = Compose.cell("a"),
							style = "segmented",
							sizing = "wide",
							options = { { value = "a", label = "A" } },
						}
						local build: (never) -> GuiObject = UI.Picker "Picker"
						return Nodes.invoke(build, controlProps)
					end))):toBe(true)
				end,
			})
		end)
	end)(verifyHarness);

	(function(verifyHarness: Verify.Harness)
		require("./native_navigation_menus")(verifyHarness)
		require("./native_navigation_picker_overflow")(verifyHarness)
	end)(verifyHarness)
end
