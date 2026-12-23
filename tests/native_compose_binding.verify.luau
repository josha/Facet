--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local function record(value: unknown): { [string]: unknown }
	assert(type(value) == "table")
	local result: { [string]: unknown } = {}
	for key, item in value do
		if type(key) == "string" then
			result[key] = item
		end
	end
	return result
end

local function slider(
	UI: typeof(require("@repo/tools/typecheck/aliases").FacetControls),
	value: typeof(require("@repo/tools/typecheck/aliases").NumberCell)
): Frame
	local props: typeof(require("@repo/tools/typecheck/aliases").SliderCellProps) = { value = value, min = 0, max = 10 }
	return UI.Slider(props)
end

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
	type Use = <T>(ReadOnlyValue<T>) -> T

	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")

	local twin = require("./lib/compose_twin")
	local Core = twin.core
	local Roblox = twin.roblox

	local function find(node: Instance, name: string): Instance?
		for _, child in node:GetChildren() do
			if child.Name == name then
				return child
			end
			local found = find(child, name)
			if found then
				return found
			end
		end
		return nil
	end

	local function failure(body: () -> ()): string
		local ok, err = pcall(function(): boolean
			body()
			return true
		end)
		assert(not ok, "expected an error")
		return tostring(err)
	end

	verifyHarness:suite("Facet on the consumer's Compose instance", function()
		verifyHarness:case("inherits app controls and the 60 pixel Button height", function(context)
			local surfaces: { Facet.Facet } = { Facet, Facet.bind(Core, Roblox) }
			for _, surface in surfaces do
				local engine = engineLib.new()
				local runtime: ComposeRuntime = surface.Roblox.createRuntime(engine)
				context:defer(function()
					runtime:dispose()
				end)
				local theme = surface.themes.neutralPackage()
				theme.metrics.controlSizes.regular.height = 60
				local app: Facet.App = surface.app({
					runtime = runtime,
					types = engine.types,
					parent = engine.new("Folder"),
					theme = theme,
					motionLevel = "none",
					guiService = engine.new("GuiService"),
					environment = { preferredTextSize = "Largest" },
				})
				context:defer(app.dispose)
				local function PortableButton(props: Facet.ButtonProps): TextButton
					local UI = surface.controls(runtime)
					Verify.expect(UI):toBe(app.UI)
					Verify.expect(UI.environment().preferredTextSize:peek()):toBe("Largest")
					return UI.Button(props)
				end
				app.mount(function()
					local button = PortableButton { label = "Continue" }
					local reference = app.UI.Button { label = "Continue" }
					Verify.expect(button.Size.Y.Offset):toBe(60)
					Verify.expect(button.Size):toBe(reference.Size)
					return app.UI.VStack { button, reference }
				end)
			end
		end)

		verifyHarness:case("inherits app controls in presented content", function(context)
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			context:defer(function()
				runtime:dispose()
			end)
			local app: Facet.App = Facet.app({
				runtime = runtime,
				types = engine.types,
				parent = engine.new("Folder"),
				motionLevel = "none",
			})
			context:defer(app.dispose)
			local rendered = 0
			local function PortableContent(_UI: Facet.Controls): Instance
				rendered += 1
				local UI = Facet.controls(runtime)
				Verify.expect(UI):toBe(app.UI)
				return UI.Button { label = "Continue" }
			end
			local anchored: Facet.AnchoredOptions = {
				source = { rect = { x = 100, y = 100, w = 40, h = 40 } },
				modal = false,
			}
			local component: (Facet.Controls) -> Instance = PortableContent
			local close = app.presentAnchored(component, anchored)
			Verify.expect(rendered):toBe(1)
			close()
			local toast = app.presentToast(component, nil)
			Verify.expect(rendered):toBe(2)
			toast.dismiss()
		end)

		verifyHarness:case("explicit options build fresh controls under a provider", function(context)
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			context:defer(function()
				runtime:dispose()
			end)
			local Bound = Facet.bind(Core, Roblox)
			local theme = Bound.themes.neutralPackage()
			theme.metrics.controlSizes.regular.height = 60
			local UI = Bound.controls(runtime, { types = engine.types, theme = theme })
			runtime.mount(function()
				return UI.provide(function()
					local first = Bound.controls(runtime, { types = engine.types })
					local second = Bound.controls(runtime, { types = engine.types })
					Verify.expect(first == UI):toBe(false)
					Verify.expect(second == first):toBe(false)
					Verify.expect(Bound.controls(runtime)):toBe(UI)
					local button = first.Button { label = "Standalone" }
					Verify.expect(button.Size.Y.Offset):toBe(44)
					return button
				end)
			end, engine.new("Folder"))
		end)

		verifyHarness:case("no provider and empty options build fresh controls", function(context)
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			context:defer(function()
				runtime:dispose()
			end)
			local environment = getfenv(require("../src/ui/roblox_types"))
			local previous: { [string]: unknown } = {}
			for key, value in record(engine.types) do
				if type(key) == "string" then
					previous[key] = environment[key]
					environment[key] = value
				end
			end
			context:defer(function()
				for key in record(engine.types) do
					if type(key) == "string" then
						environment[key] = previous[key]
					end
				end
			end)
			local first = Facet.controls(runtime)
			Verify.expect(Facet.controls(runtime) == first):toBe(false)
			runtime.mount(function()
				local second = Facet.controls(runtime)
				Verify.expect(second == first):toBe(false)
				return first.provide(function()
					local explicit = Facet.controls(runtime, {})
					Verify.expect(explicit == first):toBe(false)
					Verify.expect(Facet.controls(runtime, {}) == explicit):toBe(false)
					return explicit.Button { label = "Default" }
				end)
			end, engine.new("Folder"))
			Verify.expect(Facet.controls(runtime) == first):toBe(false)
		end)

		verifyHarness:case(
			"an app mount takes its own name and screen, and app.sheet is the shared sheet",
			function(context)
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				context:defer(function()
					runtime:dispose()
				end)
				local home = engine.new("Folder")
				local app = Facet.app({
					runtime = runtime,
					types = engine.types,
					parent = home,
					screen = { DisplayOrder = 2 },
				})
				context:defer(app.dispose)
				local function body()
					return app.UI.Text { text = "Layer" }
				end
				local _, overlay = app.mount(body, { name = "Overlays", screen = { DisplayOrder = 5 } })
				local _, main = app.mount(body)
				local elsewhere = engine.new("Folder")
				local _, moved = app.mount(body, { parent = elsewhere })
				Verify.expect(overlay.Name):toBe("Overlays")
				Verify.expect(overlay.DisplayOrder):toBe(5)
				Verify.expect(overlay.ResetOnSpawn):toBe(false)
				Verify.expect(main.Name):toBe("Facet")
				Verify.expect(main.DisplayOrder):toBe(2)
				Verify.expect(moved.Parent):toBe(elsewhere)
				local link = assert(overlay:FindFirstChildWhichIsA("StyleLink")) :: StyleLink
				Verify.expect(app.sheet()):toBe(link.StyleSheet)
				Verify.expect(app.sheet().Parent):toBe(home)
			end
		)

		verifyHarness:case(
			"an app mount provides its controls to content that a directive builds later",
			function(context)
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
				context:defer(function()
					runtime:dispose()
				end)
				local app = Facet.app({ runtime = runtime, types = engine.types, parent = engine.new("Folder") })
				context:defer(app.dispose)
				local seen: unknown = nil
				app.mount(function()
					return Facet.Compose.show(Facet.Compose.cell(true), function()
						local controls = Facet.controls(runtime)
						seen = controls
						return controls.Text { text = "Later" }
					end)
				end)
				Verify.expect(rawequal(seen, app.UI)):toBe(true)
			end
		)

		verifyHarness:case(
			"default engine types are one shared table, so theme caches keyed by them hit",
			function(context)
				local engine = engineLib.new()
				local robloxTypes = require("../src/ui/roblox_types")
				local environment = getfenv(robloxTypes)
				local previous: { [string]: unknown } = {}
				for key, value in record(engine.types) do
					if type(key) == "string" then
						previous[key] = environment[key]
						environment[key] = value
					end
				end
				context:defer(function()
					for key in record(engine.types) do
						if type(key) == "string" then
							environment[key] = previous[key]
						end
					end
				end)
				local first = robloxTypes()
				Verify.expect(rawequal(robloxTypes(), first)):toBe(true)
				Verify.expect(table.isfrozen(Facet.themes.neutralPackage())):toBe(false)
			end
		)

		verifyHarness:case("nested providers override controls and retain descendant owners", function(context)
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			context:defer(function()
				runtime:dispose()
			end)
			local Bound = Facet.bind(Core, Roblox)
			local outer = Bound.controls(runtime, { types = engine.types })
			local theme = Bound.themes.neutralPackage()
			theme.metrics.controlSizes.regular.height = 60
			local inner = Bound.controls(runtime, { types = engine.types, theme = theme })
			local shown = Core.cell(false)
			local renders, cleanups = 0, 0
			local stop = runtime.mount(function()
				return outer.provide(function()
					Verify.expect(Bound.controls(runtime)):toBe(outer)
					local result = inner.provide(function()
						Verify.expect(Bound.controls(runtime)):toBe(inner)
						Verify.expect(Facet.bind(Core, Roblox).controls(runtime)):toBe(inner)
						return inner.VStack {
							Core.show(shown, function()
								renders += 1
								Core.cleanup(function()
									cleanups += 1
								end)
								local UI = Bound.controls(runtime)
								Verify.expect(UI):toBe(inner)
								local button = UI.Button { label = "Nested" }
								Verify.expect(button.Size.Y.Offset):toBe(60)
								return button
							end),
						}
					end)
					Verify.expect(Bound.controls(runtime)):toBe(outer)
					return result
				end)
			end, engine.new("Folder"))
			shown:set(true)
			shown:set(false)
			shown:set(true)
			Verify.expect(renders):toBe(2)
			Verify.expect(cleanups):toBe(1)
			stop()
			Verify.expect(cleanups):toBe(2)
		end)

		verifyHarness:case("providers keep controls separate for each runtime", function(context)
			local engine = engineLib.new()
			local first: ComposeRuntime = Roblox.createRuntime(engine)
			local second: ComposeRuntime = Roblox.createRuntime(engine)
			context:defer(function()
				second:dispose()
				first:dispose()
			end)
			local Bound = Facet.bind(Core, Roblox)
			local outer = Bound.controls(first, { types = engine.types })
			local inner = Bound.controls(second, { types = engine.types })
			first.mount(function()
				return outer.provide(function()
					return inner.provide(function()
						Verify.expect(Bound.controls(first)):toBe(outer)
						Verify.expect(Bound.controls(second)):toBe(inner)
						return outer.Button { label = "First runtime" }
					end)
				end)
			end, engine.new("Folder"))
		end)

		verifyHarness:case("drives bound controls from consumer cells and nests their disposal under consumer owners", {
			id = "native_compose_binding::Facet on the consumer's Compose instance::drives bound controls from consumer cells and nests their disposal under consumer owners",
			run = function()
				local Bound = Facet.bind(Core, Roblox)
				Verify.expect(Bound.Compose):toBe(Core)
				Verify.expect(Bound.Roblox):toBe(Roblox)
				Verify.expect(Bound.VERSION):toBe(Facet.VERSION)
				Verify.expect(Facet.Compose ~= Core):toBe(true)
				local engine = engineLib.new()
				local runtime: ComposeRuntime = Roblox.createRuntime(engine)
				local Host = Facet.host(runtime)
				local UI = Bound.controls(runtime, { types = engine.types })
				local root = engine.new("ScreenGui")
				local baseline = engine.census()
				local shown: Facet.Value<boolean> = Core.cell(true)
				local checked: Facet.Value<boolean> = Core.cell(false)
				local caption: Facet.Value<string> = Core.cell("One")
				local amount: Facet.Value<number> = Core.cell(2)
				local total = Core.cell(1)
				local cleanups = 0
				local toggle: TextButton
				local label: TextLabel? = nil
				local button: TextButton? = nil
				local sheet: StyleSheet? = nil
				local stop = runtime.mount(function()
					Core.cleanup(function()
						cleanups += 1
					end)
					local doubled = Core.formula(function(use: Use)
						return use(total) * 2
					end)
					sheet = Bound.themes.createStyleSheet(runtime, nil, { types = engine.types })
					return Host.Frame {
						sheet,
						Core.show(shown, function()
							local props: typeof(require("@repo/tools/typecheck/aliases").ToggleCellProps) = {
								value = checked,
								presentation = "checkbox" :: "checkbox",
								label = "Enabled",
							}
							toggle = UI.Toggle(props)
							return toggle
						end),
						UI.Text {
							text = function(use: Use)
								return `{use(caption)} {use(doubled)}`
							end,
							ref = function(node)
								label = node
							end,
						},
						UI.Button {
							label = caption,
							ref = function(node)
								button = node
							end,
						},
						slider(UI, amount),
					}
				end, root)
				Verify.expect(assert(label).Text):toBe("One 2")
				Verify.expect(assert(button).Text):toBe("One")
				Verify.expect(Nodes.as(find(toggle, "Check"), "ImageLabel").Visible):toBe(false)
				checked:set(true)
				Verify.expect(Nodes.as(find(toggle, "Check"), "ImageLabel").Visible):toBe(true)
				Nodes.fire(toggle.Activated)
				Verify.expect((checked:peek())):toBe(false)
				caption:set("Two")
				Verify.expect(assert(label).Text):toBe("Two 2")
				Verify.expect(assert(button).Text):toBe("Two")
				runtime:batch(function()
					caption:set("Three")
					total:set(5)
				end)
				Verify.expect(assert(label).Text):toBe("Three 10")
				total:set(6)
				Verify.expect(assert(label).Text):toBe("Three 12")
				local hidden = toggle
				shown:set(false)
				Verify.expect((Nodes.isDestroyed(hidden))):toBe(true)
				checked:set(true)
				stop()
				Verify.expect(cleanups):toBe(1)
				Verify.expect(#root:GetChildren()):toBe(0)
				caption:set("Four")
				Verify.expect(assert(label).Text):toBe("Three 12")
				local after = engine.census()
				Verify.expect(after.live):toBe(baseline.live)
				Verify.expect(after.connections):toBe(baseline.connections)
				runtime:dispose()
			end,
		})

		verifyHarness:case("mounts a component through Facet.app with one theme install and releases it", {
			id = "native_compose_binding::Facet on the consumer's Compose instance::mounts a component through Facet.app with one theme install and releases it",
			run = function()
				local function rules(sheet: StyleSheet): { string }
					local out = {}
					for _, rule in sheet:GetChildren() do
						local properties = {}
						for key, value in Nodes.as(rule, "StyleRule"):GetProperties() do
							table.insert(properties, `{key}={tostring(value)}`)
						end
						table.sort(properties)
						table.insert(out, `{Nodes.as(rule, "StyleRule").Selector} {table.concat(properties, ",")}`)
					end
					table.sort(out)
					return out
				end
				local surfaces: { Facet.Facet } = { Facet, Facet.bind(Core, Roblox) }
				for _, surface in surfaces do
					local engine = engineLib.new()
					local runtime: ComposeRuntime = surface.Roblox.createRuntime(engine)
					local definition: Facet.ThemeDefinition = {
						identity = { id = "app-wide" },
						metrics = { space = { xs = 6, s = 12, m = 20, l = 30, xl = 48 } },
					}
					local package = assert((surface.themes.define(definition)))
					local playerGui = engine.new("Folder")
					local app =
						surface.app({ runtime = runtime, theme = package, types = engine.types, parent = playerGui })
					Verify.expect(app.runtime):toBe(runtime)
					local UI = app.UI
					local count = surface.Compose.cell(0)
					local cleaned = 0
					local stop, gui = app.mount(function()
						surface.Compose.cleanup(function()
							cleaned += 1
						end)
						return UI.Screen "Counter" {
							gap = "s",
							UI.Text "Count" {
								text = function(use: Use)
									return `Count {use(count)}`
								end,
							},
							UI.Button "Add" {
								label = "Add one",
								onActivate = function()
									count:update(function(value: number): number
										return value + 1
									end)
								end,
							},
						}
					end)
					Verify.expect(gui.ClassName):toBe("ScreenGui")
					Verify.expect(gui.ZIndexBehavior):toBe(engine.types.Enum.ZIndexBehavior.Sibling)
					Verify.expect(gui.Parent):toBe(playerGui)
					Verify.expect(gui.ResetOnSpawn):toBe(false)
					local link = assert(gui:FindFirstChildWhichIsA("StyleLink"))
					local sheet = link.StyleSheet
					Verify.expect(gui:FindFirstChildWhichIsA("StyleSheet")):toBe(nil)
					Verify.expect(sheet.ClassName):toBe("StyleSheet")
					Verify.expect(sheet.Parent):toBe(playerGui)
					local reference: StyleSheet? = nil
					local stopReference = runtime.mount(function()
						reference = surface.themes.createStyleSheet(runtime, package, { types = engine.types })
						return reference
					end, engine.new("Folder"))
					Verify.expect(#rules(sheet) > 0):toBe(true)
					Verify.expect((rules(sheet))):toEqual(rules(assert(reference)))
					stopReference()
					local screen = Nodes.as(find(gui, "Counter"), "Frame")
					Verify.expect(assert(screen:FindFirstChildWhichIsA("UIListLayout")).Padding)
						:toBe(engine.types.UDim.new(0, 12))
					Verify.expect(assert(screen:FindFirstChildWhichIsA("UIPadding")).PaddingLeft)
						:toBe(engine.types.UDim.new(0, 20))
					Nodes.fire(Nodes.as(find(gui, "Add"), "TextButton").Activated)
					Verify.expect(Nodes.as(find(gui, "Count"), "TextLabel").Text):toBe("Count 1")
					local secondParent = engine.new("Folder")
					local second = app.mount(function()
						return UI.Text { text = "Second" }
					end, secondParent)
					Verify.expect(#secondParent:GetChildren()):toBe(1)
					local secondLink =
						assert(secondParent:GetChildren()[1]:FindFirstChildWhichIsA("StyleLink")) :: StyleLink
					Verify.expect(secondLink.StyleSheet):toBe(sheet)
					stop()
					stop()
					Verify.expect(cleaned):toBe(1)
					Verify.expect(#playerGui:GetChildren()):toBe(1)
					Verify.expect(sheet.Parent):toBe(playerGui)
					app.dispose()
					app.dispose()
					Verify.expect(#secondParent:GetChildren()):toBe(0)
					Verify.expect(#playerGui:GetChildren()):toBe(0)
					local stopLate, late = Nodes.mount(runtime, function()
						return UI.Text { text = "Late" }
					end, engine.new("Folder"), "TextLabel")
					Verify.expect(late.Text):toBe("Late")
					stopLate()
					second()
					Verify.expect(string.find(
						failure(function()
							app.mount(function()
								return UI.Text { text = "Late" }
							end)
						end),
						"Facet app.mount: the app is disposed",
						1,
						true
					) ~= nil):toBe(true)
					local palette = ((surface.Compose.cell) :: (string) -> Facet.Value<string>)("Dark")
					local styled = (surface.app :: (Facet.AppOptions) -> Facet.App)({
						runtime = (runtime) :: Facet.Runtime,
						types = engine.types,
						parent = playerGui,
						theme = surface.themes.neutralPackage(),
						sheet = { theme = palette, transition = false :: false },
						screen = { Name = "Desk", DisplayOrder = 7, ResetOnSpawn = true },
					})
					local stopStyled, desk = styled.mount(function()
						return styled.UI.Text { text = "Desk" }
					end)
					Verify.expect(desk.Name):toBe("Desk")
					Verify.expect(desk.DisplayOrder):toBe(7)
					Verify.expect(desk.ResetOnSpawn):toBe(true)
					local deskLink = assert(desk:FindFirstChildWhichIsA("StyleLink")) :: StyleLink
					local deskSheet = deskLink.StyleSheet
					local referencePalette: StyleSheet? = nil
					local stopPalette = runtime.mount(function()
						referencePalette = surface.themes.createStyleSheet(
							runtime,
							surface.themes.neutralPackage(),
							{ types = engine.types, theme = palette, transition = false :: false }
						)
						return referencePalette
					end, engine.new("Folder"))
					Verify.expect((rules(assert(deskSheet)))):toEqual(rules(assert(referencePalette)))
					local dark = table.concat(rules(assert(deskSheet)), "\n")
					palette:set("Light")
					Verify.expect((rules(assert(deskSheet)))):toEqual(rules(assert(referencePalette)))
					Verify.expect(table.concat(rules(assert(deskSheet)), "\n") ~= dark):toBe(true)
					stopPalette()
					stopStyled()
					styled.dispose()
					runtime:dispose()
				end
			end,
		})
	end)
end
