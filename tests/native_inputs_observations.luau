--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")
local InputProps = require("../src/ui/input_props")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local FixtureEngineTypes = require("../src/ui/engine_types")
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local fixtureTheme = require("./native_inputs_fixtures").fixtureTheme
	local engineLib = require("./lib/native_engine")
	local world = require("./native_inputs_fixtures").world
	local find = require("./native_inputs_fixtures").find
	local scenario = Cases.bdd(it, "native_inputs::native input controls::")

	scenario("shares styled observations without ending another owners subscription", function()
		local node, stop, engine, runtime, ctx = world(function(_UI: FacetControls, _engine, runtime)
			return Facet.host(runtime).TextLabel { Text = "Shared" }
		end)
		local size = 14
		engine.environment.fakeOn(node, "GetStyled", function(_object, property)
			assert(property == "TextSize")
			return size
		end)
		local firstOwner, secondOwner = Compose.createOwner(runtime.reactor), Compose.createOwner(runtime.reactor)
		local before = engine.census().connections
		local function observe()
			return ctx.observeStyled.TextSize(Nodes.as(node, "TextLabel"))
		end
		local first, second = Compose.withOwner(firstOwner, observe), Compose.withOwner(secondOwner, observe)
		expect(first):toBe(second)
		expect(engine.census().connections):toBe(before + 2)
		size = 20
		engine.environment.fire(node, "StyledPropertiesChanged")
		expect(first:peek()):toBe(20)
		Compose.owner.dispose(firstOwner)
		size = 24
		engine.environment.fire(node, "StyledPropertiesChanged")
		expect(second:peek()):toBe(24)
		expect(engine.census().connections):toBe(before + 2)
		Compose.owner.dispose(secondOwner)
		expect(engine.census().connections):toBe(before)
		size = 28
		engine.environment.fire(node, "StyledPropertiesChanged")
		expect(second:peek()):toBe(24)
		stop()
		runtime:dispose()
	end)

	for _, themed in { false, true } do
		verifyHarness:case(`busy dots keep a filled button's children in place (themed = {themed})`, {
			id = `native_inputs::Button::busy dots keep a filled button's children in place, themed = {themed}`,
			run = function(t)
				local roots: { VerifyRoblox.Instance } = {}
				local busy = Compose.cell(false)
				local theme = if themed
					then fixtureTheme({
						identity = { id = "busy-button" },
						chrome = { control = { kind = "native", contentInsets = { right = 13 } } },
					})
					else nil
				local w = require("./lib/content_world").new(function(UI, Host, engine, runtime)
					local T = engine.types
					local sheet = if theme then Facet.themes.createStyleSheet(runtime, theme, { types = T }) else nil
					return Host.Frame {
						Size = T.UDim2.fromScale(1, 1),
						UI.Button "Row" {
							name = "Choose",
							Size = T.UDim2.new(1, 0, 0, 48),
							busy = busy,
							Host.UIListLayout {
								FillDirection = T.Enum.FillDirection.Horizontal,
								HorizontalAlignment = T.Enum.HorizontalAlignment.Center,
								SortOrder = T.Enum.SortOrder.LayoutOrder,
							},
							Host.Frame "First" { Size = T.UDim2.fromOffset(64, 20), LayoutOrder = 1 },
							Host.Frame "Second" { Size = T.UDim2.fromOffset(32, 20), LayoutOrder = 2 },
						},
						UI.Button "Label" {
							label = "Save",
							Size = T.UDim2.new(1, 0, 0, 48),
							busy = busy,
							Host.UICorner {},
						},
						sheet,
						if sheet then Host.StyleLink { StyleSheet = Compose.static(sheet) } else nil,
					}
				end, { theme = theme }, {
					layout = {
						roots = function()
							return roots
						end,
						viewport = function()
							return { X = 320, Y = 160 }
						end,
					},
				})
				t:defer(w.stop)
				table.insert(roots, VerifyRoblox.assertInstance(w.screen))
				local layout = assert(w.layout)
				layout.step()
				local row, first, second = w.get("Row", "TextButton"), w.get("First", "Frame"), w.get("Second", "Frame")
				local label = w.get("Label", "TextButton")
				local labelPadding = assert(label:FindFirstChildWhichIsA("UIPadding"))
				local firstPosition, secondPosition = first.AbsolutePosition, second.AbsolutePosition
				local labelInset = if themed then 45 else 32
				t:expect(row.AbsoluteSize.X):toBe(320)
				t:expect(secondPosition.X - firstPosition.X):toBe(64)
				for _, active in { true, false } do
					busy:set(active)
					layout.step()
					t:expect(first.AbsolutePosition):toBe(firstPosition)
					t:expect(second.AbsolutePosition):toBe(secondPosition)
					t:expect(labelPadding.PaddingRight.Offset):toBe(if active then labelInset else 0)
					local dots = Nodes.maybe(w.find("Busy", row), "Frame")
					if active then
						t:expect(w.get("Busy", "Frame", label).AbsolutePosition.X):toBe(320 - labelInset + 5)
						local rightEdge = row.AbsolutePosition.X + row.AbsoluteSize.X
						t:expect(assert(dots).AbsolutePosition.X + assert(dots).AbsoluteSize.X):toBe(rightEdge - 5)
					else
						t:expect(dots):toBeNil()
					end
				end
			end,
		})
	end

	scenario("empty button captions never tighten custom content padding", function()
		local node, stop, engine = world(function(UI: FacetControls, engine)
			return UI.Button {
				Size = engine.types.UDim2.fromOffset(44, 44),
				AutomaticSize = engine.types.Enum.AutomaticSize.None,
			}
		end)
		engine.environment.poke(node, "AbsoluteSize", engine.types.Vector2.new(44, 44))
		engine.environment.poke(node, "TextFits", false)
		expect(node:HasTag("facet-button-tight")):toBe(false)
		Nodes.as(node, "TextButton").Text = "Saved"
		expect(node:HasTag("facet-button-tight")):toBe(true)
		Nodes.as(node, "TextButton").Text = ""
		expect(node:HasTag("facet-button-tight")):toBe(false)
		stop()
	end)

	scenario("owns font observations only when a bounded caption needs overflow measurement", function()
		local node, stop, engine, runtime = world(function(UI: FacetControls, engine)
			return UI.Button {
				Size = engine.types.UDim2.fromOffset(44, 44),
				AutomaticSize = engine.types.Enum.AutomaticSize.None,
			}
		end)
		local environment, V2 = engine.environment, engine.types.Vector2
		local function fontConnections(): number
			return environment.connectionsOf(Nodes.as(node, "TextButton"):GetPropertyChangedSignal("FontFace"))
				+ environment.connectionsOf(Nodes.as(node, "TextButton"):GetPropertyChangedSignal("TextSize"))
		end
		environment.poke(node, "TextFits", false)
		expect(fontConnections()):toBe(0)
		Nodes.as(node, "TextButton").Text = "Saved"
		expect(fontConnections()):toBe(0)
		expect(node:HasTag("facet-button-tight")):toBe(false)
		environment.poke(node, "AbsoluteSize", V2.new(44, 44))
		expect(node:HasTag("facet-button-tight")):toBe(true)
		expect(fontConnections()):toBe(2)
		local style = { size = Nodes.as(node, "TextButton").TextSize, face = Nodes.as(node, "TextButton").FontFace }
		local reads = 0
		environment.fakeOn(node, "GetStyled", function(object: Instance, property: string): unknown
			if property == "TextSize" then
				reads += 1
				return style.size
			elseif property == "FontFace" then
				reads += 1
				return style.face
			end
			return environment.propertyOf(object, property)
		end)
		style.size += 4
		style.face = engine.types.Font.new("rbxasset://fonts/families/GothamSSm.json")
		environment.fire(node, "StyledPropertiesChanged")
		expect(reads >= 2):toBe(true)
		expect(fontConnections()):toBe(2)
		expect(node:HasTag("facet-button-tight")):toBe(true)
		environment.poke(node, "TextBounds", V2.new(20, 14))
		environment.poke(node, "TextFits", true)
		environment.poke(node, "AbsoluteSize", V2.new(300, 44))
		expect(node:HasTag("facet-button-tight")):toBe(false)
		Nodes.as(node, "TextButton").Text = ""
		expect(fontConnections()):toBe(0)
		Nodes.as(node, "TextButton").Text = "Again"
		expect(fontConnections()):toBe(0)
		environment.poke(node, "TextFits", false)
		expect(node:HasTag("facet-button-tight")):toBe(true)
		expect(fontConnections()):toBe(2)
		stop()
		runtime:dispose()
		expect(fontConnections()):toBe(0)
	end)

	scenario("creates a subtitle when text arrives and reuses it after clearing", function()
		local subtitle = Compose.cell("")
		local node, stop = world(function(UI: FacetControls)
			return UI.Button "Action" { label = "Action", subtitle = subtitle }
		end)
		expect(find(node, "Description")):toBe(nil)
		subtitle:set("Details")
		local caption = Nodes.as(find(node, "Description"), "TextLabel")
		expect(caption.Text):toBe("Details")
		expect(caption.Visible):toBe(true)
		subtitle:set("")
		expect(find(node, "Description")):toBe(caption)
		expect(caption.Visible):toBe(false)
		subtitle:set("Updated")
		expect(caption.Text):toBe("Updated")
		expect(caption.Visible):toBe(true)
		stop()
	end)

	scenario("keeps the checkbox image asset through activation and theme changes", function()
		local StandardIcons = require("../examples/standard_icons")
		local value = Compose.cell(false)
		local theme = Compose.cell(StandardIcons.apply(Facet.themes.neutralPackage()))
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.ToggleCellProps = { label = "Club", presentation = "checkbox", value = value }
			return UI.Toggle(props)
		end, function()
			return { theme = theme }
		end)
		local mark = Nodes.as(find(node, "Check"), "ImageLabel")
		expect(mark.Image):toBe(Facet.themes.resolveIcon(theme:peek(), "checkmark"))
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(value:peek()):toBe(true)
		expect(mark.Visible):toBe(true)
		for _, themeModule in
			{
				require("../examples/themes/glossy_mobile"),
				require("../examples/themes/fantasy_parchment"),
				require("../examples/themes/scifi_hud"),
			}
		do
			local package = StandardIcons.apply(assert((themeModule.build(Facet.themes))))
			theme:set(package)
			expect(mark.Image):toBe(Facet.themes.resolveIcon(theme:peek(), "checkmark"))
			expect(mark.Image ~= ""):toBe(true)
			Nodes.fire(Nodes.as(node, "TextButton").Activated)
			Nodes.fire(Nodes.as(node, "TextButton").Activated)
			expect(mark.Visible):toBe(true)
		end
		stop()
	end)

	scenario("finishes an activation that removes its own Button without reading released state", function()
		local shown = Compose.cell(true)
		local presses = 0
		local node, stop = world(function(UI: FacetControls, _engine, runtime)
			return Facet.host(runtime).Frame({
				Compose.show(shown, function()
					local allowed = Compose.formula(function(use: Use)
						return use(shown)
					end)
					return UI.Button "Dismiss" {
						label = "Dismiss",
						enabled = allowed,
						onActivate = function()
							presses += 1
							shown:set(false)
						end,
					}
				end),
			})
		end)
		local button = Nodes.as(find(node, "Dismiss"), "TextButton")
		Nodes.fire(button.Activated)
		expect(presses):toBe(1)
		expect((find(node, "Dismiss"))):toBe(nil)
		stop()
	end)

	scenario("uses native properties and events and releases them with its Compose owner", function()
		local value, enabled = Compose.cell("Before"), Compose.cell(true)
		local activated, nativeEvent = 0, 0
		local node, stop = world(function(UI: FacetControls)
			return UI.Button "Continue" {
				label = value,
				enabled = enabled,
				Attributes = typed<<FixtureEngineTypes.Attributes>>({ task = "continue" }),
				onActivate = function()
					activated += 1
				end,
				MouseEnter = function()
					nativeEvent += 1
				end,
			}
		end)
		expect(Nodes.as(node, "TextButton").Text):toBe("Before")
		expect((node:GetAttribute("task"))):toBe("continue")
		value:set("After")
		expect(Nodes.as(node, "TextButton").Text):toBe("After")
		expect((find(node, "Label"))):toBe(nil)
		Nodes.as(node, "TextButton").Text = "Native text"
		expect(Nodes.as(node, "TextButton").Text):toBe("Native text")
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		Nodes.fire(node.MouseEnter)
		enabled:set(false)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(activated):toBe(1)
		expect(nativeEvent):toBe(1)
		expect(node.Interactable):toBe(false)
		stop()
		expect((engineLib.connections(Nodes.as(node, "TextButton").Activated))):toBe(0)
		expect((engineLib.connections(node.MouseEnter))):toBe(0)
	end)

	scenario("keeps Toggle requests controlled and clears a writable mixed state", function()
		local value, mixed = Compose.cell(false), Compose.cell(true)
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.ToggleCellProps = {
				value = value,
				mixed = mixed,
				presentation = "checkbox",
				label = "Enabled",
			}
			return UI.Toggle(props)
		end)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect((value:peek())):toBe(true)
		expect((mixed:peek())):toBe(false)
		stop()
		local request
		node, stop = world(function(UI: FacetControls)
			local props: InputProps.ToggleCellProps = {
				value = value,
				label = "Controlled",
				onChange = function(nextValue)
					request = nextValue
				end,
			}
			return UI.Toggle(props)
		end)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(request):toBe(false)
		expect((value:peek())):toBe(true)
		stop()
	end)

	scenario("keeps Toggle native eligibility semantics and theme tags synchronized with one ref delivery", function()
		local value, enabled, busy = Compose.cell(true), Compose.cell(true), Compose.cell(false)
		local role, appearance, size, name =
			Compose.cell<<"cancel" | "default" | "destructive" | "onIndicator">>("default"),
			Compose.cell("standard"),
			Compose.cell<<"compact" | "large" | "regular" | "xsmall">>("regular"),
			Compose.cell("Ready")
		local references, changes = 0, 0
		local node, stop, engine = world(function(UI: FacetControls)
			local props: InputProps.ToggleCellProps = {
				value = value,
				enabled = enabled,
				busy = busy,
				role = role,
				appearance = appearance,
				controlSize = size,
				name = name,
				ref = function()
					references += 1
				end,
				onChange = function(nextValue)
					changes += 1
					value:set(nextValue)
				end,
			}
			return UI.Toggle(props)
		end)
		expect(references):toBe(1)
		expect((node:GetAttribute("selected"))):toBe(true)
		expect((node:HasTag("facet-selected"))):toBe(true)
		role:set("destructive")
		appearance:set("emphasis")
		size:set("large")
		name:set("Confirm")
		expect((node:HasTag("facet-role-default"))):toBe(false)
		expect((node:HasTag("facet-role-destructive"))):toBe(true)
		expect((node:HasTag("facet-accent"))):toBe(true)
		expect((node:GetAttribute("role"))):toBe("destructive")
		expect((node:GetAttribute("appearance"))):toBe("emphasis")
		expect((node:GetAttribute("controlSize"))):toBe("large")
		expect((node:GetAttribute("label"))):toBe("Confirm")
		busy:set(true)
		expect(node.Interactable):toBe(false)
		expect((node:HasTag("facet-busy"))):toBe(true)
		expect((node:HasTag("facet-disabled"))):toBe(true)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(changes):toBe(0)
		busy:set(false)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(changes):toBe(1)
		expect((node:GetAttribute("selected"))):toBe(false)
		expect((node:HasTag("facet-selected"))):toBe(false)
		for _ = 1, 60 do
			engine.heartbeat:Fire(1 / 60)
		end
		expect(Nodes.as(find(node, "Mark"), "Frame").Position.X.Scale):toBeCloseTo(0.3, 1e-4)
		enabled:set(false)
		expect(node.Selectable):toBe(false)
		Nodes.fire(Nodes.as(node, "TextButton").Activated)
		expect(changes):toBe(1)
		stop()
	end)

	scenario("distinguishes edits from external model updates and disconnects observation", function()
		local value = Compose.cell("First")
		local edits: { string } = {}
		local commits: { { string } } = {}
		local node, stop = world(function(UI: FacetControls)
			local props: InputProps.TextInputCellProps = {
				value = value,
				onChange = function(text)
					value:set(text)
					table.insert(edits, text)
				end,
				onCommit = function(text: string, reason: "focusLost" | "submit")
					table.insert(commits, { text, reason })
				end,
			}
			return UI.TextInput(props)
		end)
		value:set("External")
		expect(Nodes.as(node, "TextBox").Text):toBe("External")
		expect(#edits):toBe(0)
		Nodes.as(node, "TextBox"):CaptureFocus()
		Nodes.as(node, "TextBox").Text = "User"
		expect((value:peek())):toBe("User")
		expect(#edits):toBe(1)
		value:set("Model while focused")
		expect(Nodes.as(node, "TextBox").Text):toBe("Model while focused")
		expect(#edits):toBe(1)
		Nodes.as(node, "TextBox"):ReleaseFocus(true)
		expect(commits[1][1]):toBe("Model while focused")
		expect(commits[1][2]):toBe("submit")
		stop()
		expect((engineLib.connections(Nodes.as(node, "TextBox"):GetPropertyChangedSignal("Text")))):toBe(0)
	end)
end
