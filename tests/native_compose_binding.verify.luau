--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local Core = require("./native_compose_binding_fixtures").Core
	local Roblox = require("./native_compose_binding_fixtures").Roblox
	local find = require("./native_compose_binding_fixtures").find
	local failure = require("./native_compose_binding_fixtures").failure
	verifyHarness:suite("Facet on the consumer's Compose instance", function()
		require("./native_compose_binding_inheritance")(verifyHarness)
		local case = Cases.harness(verifyHarness, "native_compose_binding::Facet on the consumer's Compose instance::")

		case("mounts a component through Facet.app with one theme install and releases it", function()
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
				local package = assert((Nodes.invoke(surface.themes.define, definition)))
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
					Nodes.as(assert(secondParent:GetChildren()[1]:FindFirstChildWhichIsA("StyleLink")), "StyleLink")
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
				local palette = (surface.Compose.cell)("Dark")
				local styled = (surface.app)({
					runtime = runtime,
					types = engine.types,
					parent = playerGui,
					theme = surface.themes.neutralPackage(),
					sheet = { theme = palette, transition = false },
					screen = { Name = "Desk", DisplayOrder = 7, ResetOnSpawn = true },
				})
				local stopStyled, desk = styled.mount(function()
					return styled.UI.Text { text = "Desk" }
				end)
				Verify.expect(desk.Name):toBe("Desk")
				Verify.expect(desk.DisplayOrder):toBe(7)
				Verify.expect(desk.ResetOnSpawn):toBe(true)
				local deskLink = Nodes.as(assert(desk:FindFirstChildWhichIsA("StyleLink")), "StyleLink")
				local deskSheet = deskLink.StyleSheet
				local referencePalette: StyleSheet? = nil
				local stopPalette = runtime.mount(function()
					referencePalette = surface.themes.createStyleSheet(
						runtime,
						surface.themes.neutralPackage(),
						{ types = engine.types, theme = palette, transition = false }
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
		end)
	end)
end
