--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	local ComposeTypes = require("../src/vendor/compose/src/core")
	type Use = ComposeTypes.Use
	local SharedTypes = require("../src/ui/control_types")
	local Compose = require("../src/vendor/compose/src/core")
	local readSource = require("../src/ui/source_read")

	it("source reads track bodies only when a reader is supplied", function()
		local source = Compose.cell(2)
		local root = Compose.createRootOwner(function()
			local function body(use: Compose.Use): number
				return use(source) * 3
			end
			local tracked = Compose.formula(function(use: Compose.Use): number
				return readSource(body, use)
			end)
			local sampled = Compose.formula(function(): number
				return readSource(body)
			end)
			expect(readSource(source)):toBe(2)
			expect(tracked:peek()):toBe(6)
			expect(sampled:peek()):toBe(6)
			source:set(4)
			expect(readSource(source)):toBe(4)
			expect(tracked:peek()):toBe(12)
			expect(sampled:peek()):toBe(6)
		end)
		root.dispose()
		source:dispose()
	end)

	describe("native input controls", function()
		local InputProps = require("../src/ui/input_props")
		require("./native_inputs_actions")(verifyHarness, function(value): InputProps.TextInputCellProps
			return { value = value }
		end)
		require("./native_inputs_observations")(verifyHarness)
		require("./native_inputs_editing")(verifyHarness)
		require("./native_inputs_busy_state")(verifyHarness)
		require("./native_inputs_shortcuts")(verifyHarness)
		require("./native_inputs_validation")(verifyHarness)
		require("./native_inputs_button_bounds")(verifyHarness)
		require("./native_inputs_captions")(verifyHarness)
		require("./native_inputs_ratings")(verifyHarness)
	end);

	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
		type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

		local Facet = require("../src")
		local engineLib = require("./lib/native_engine")
		local Compose: ComposeModule = Facet.Compose
		local themes = Facet.themes

		type Harness = {
			engine: engineLib.Engine,
			runtime: ComposeRuntime,
			UI: FacetControls,
			Host: RobloxHost,
			gui: GuiService,
			input: UserInputService,
			dispose: () -> (),
		}

		local function harness(options: Nodes.Fields?): Harness
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			local input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetLastInputType", function()
				return engine.types.Enum.UserInputType.MouseMovement
			end)
			local config: ControlOptions =
				{ types = engine.types, guiService = gui, services = { GuiService = gui, UserInputService = input } }
			Nodes.merge(config, options)
			local UI: FacetControls = Facet.controls(runtime, config)
			return {
				engine = engine,
				runtime = runtime,
				UI = UI,
				Host = Facet.host(runtime),
				gui = gui,
				input = input,
				dispose = function()
					runtime:dispose()
				end,
			}
		end

		local function mount(h: Harness, build: () -> Instance): (Frame, () -> ())
			local stop, root = Nodes.mount(h.runtime, function()
				return h.Host.Frame { build() }
			end, h.engine.new("ScreenGui"), "Frame")
			return root, stop
		end

		local find = Nodes.find

		it("keeps a thumb-target Button at the thumb size of the screen's short edge on touch", {
			id = "native_inputs::native input controls::keeps a thumb-target Button at the thumb size of the screen's short edge on touch",
			run = function()
				local viewport = Compose.cell(engineLib.new().types.Vector2.new(359, 718))
				local h = harness({ environment = { viewportSize = viewport } })
				h.engine.environment.poke(h.input, "TouchEnabled", true)
				h.engine.environment.poke(h.input, "KeyboardEnabled", false)
				local root, stop = mount(h, function()
					return h.UI.Button "Drift" {
						label = "DRIFT",
						target = "thumb",
						onActivate = function() end,
					}
				end)
				local V2 = h.engine.types.Vector2
				local floor = Nodes.as(
					Nodes.as(find(root, "Drift"), "TextButton"):FindFirstChild("TargetFloor"),
					"UISizeConstraint"
				)
				expect(floor.MinSize):toBe(V2.new(70, 70))
				viewport:set(V2.new(718, 359))
				expect(floor.MinSize):toBe(V2.new(70, 70))
				viewport:set(V2.new(1024, 768))
				expect(floor.MinSize):toBe(V2.new(120, 120))
				h.engine.environment.poke(h.input, "TouchEnabled", false)
				h.engine.environment.poke(h.input, "KeyboardEnabled", true)
				expect(Nodes.as(find(root, "Drift"), "TextButton"):FindFirstChild("TargetFloor")):toBe(nil)
				stop()
				h.dispose()
			end,
		})

		type Compound = { class: string?, name: string?, tags: { string }, state: string? }
		type Selector = { parts: { Compound }, combinators: { string }, pseudo: string? }

		local function compound(text: string): Compound
			local tags = {}
			for tag in string.gmatch(text, "%.([%w%-]+)") do
				table.insert(tags, tag)
			end
			return {
				class = string.match(text, "^(%a%w*)"),
				name = string.match(text, "#([%w_]+)"),
				tags = tags,
				state = string.match(text, ":(%a+)$"),
			}
		end

		local parsed: { [string]: Selector } = {}

		local function parse(selector: string): Selector
			local cached = parsed[selector]
			if cached then
				return cached
			end
			local pseudo = string.match(selector, "::(%a+)$")
			local rest = if pseudo then string.sub(selector, 1, -(#pseudo + 3)) else selector
			local parts, combinators = {}, {}
			while true do
				local first, last, combinator = string.find(rest, " (>>?) ")
				if not first then
					table.insert(parts, compound(rest))
					break
				end
				table.insert(parts, compound(string.sub(rest, 1, first - 1)))
				table.insert(combinators, assert(combinator))
				rest = string.sub(rest, (assert(last)) + 1)
			end
			local result = { parts = parts, combinators = combinators, pseudo = pseudo }
			parsed[selector] = result
			return result
		end

		local function skinPackage(slots: { [string]: string })
			local package = themes.neutralPackage()
			package.assets = package.assets or {}
			for slot, asset in slots do
				assert(package.assets)[slot .. "Art"] = { content = asset }
				assert(package.chrome)[slot] = { kind = "nineSlice", asset = slot .. "Art" }
			end
			return package
		end

		describe("native paint strength: skins", function()
			it("keeps full-bleed art on the plate's own box when the padding changes after mount", {
				id = "native_inputs::native paint strength: skins::keeps full-bleed art on the plate's own box when the padding changes after mount",
				run = function()
					local package = skinPackage({ control = "rbxassetid://123" })
					local h = harness({ theme = package })
					local root, stop = mount(h, function()
						return h.UI.Button { Name = "Plate", label = "Mark read" }
					end)
					local plate = Nodes.as(find(root, "Plate"), "TextButton")
					local skin, label =
						Nodes.as(find(plate, "SkinBounds"), "Frame"), Nodes.as(find(plate, "LabelBounds"), "Frame")
					local UDim = h.engine.types.UDim
					local hostX, hostWidth = 10, 83
					h.engine.environment.poke(plate, "AbsoluteSize", h.engine.types.Vector2.new(hostWidth, 28))
					h.engine.environment.poke(plate, "AbsolutePosition", h.engine.types.Vector2.new(hostX, 0))
					local boundsList: { GuiObject } = { skin, label }
					for _, bounds in boundsList do
						h.engine.environment.poke(
							assert(bounds.Parent),
							"AbsoluteSize",
							h.engine.types.Vector2.new(1, 1)
						)
					end
					local padding = assert(plate:FindFirstChildWhichIsA("UIPadding"))
					local function painted(bounds: Frame): (number, number)
						local right = padding.PaddingRight.Offset
						local boundaryLeft = hostX + hostWidth - right - 1
						h.engine.environment.poke(
							assert(bounds.Parent),
							"AbsolutePosition",
							h.engine.types.Vector2.new(boundaryLeft, 28 - padding.PaddingBottom.Offset - 1)
						)
						local rightEdge = boundaryLeft + bounds.Position.X.Offset
						return rightEdge - bounds.Size.X.Offset, rightEdge
					end
					for _, inset in { 12, 8, 0, 8 } do
						padding.PaddingLeft = UDim.new(0, inset)
						padding.PaddingRight = UDim.new(0, inset)
						local left, right = painted(skin)
						expect(`{left}..{right}`):toBe("10..93")
						local textLeft, textRight = painted(label)
						expect(`{textLeft}..{textRight}`):toBe(`{10 + inset}..{93 - inset}`)
					end
					padding.PaddingLeft = UDim.new(0, 12)
					padding.PaddingRight = UDim.new(0, 8)
					local left, right = painted(skin)
					expect(`{left}..{right}`):toBe("10..93")
					local textLeft, textRight = painted(label)
					expect(`{textLeft}..{textRight}`):toBe("22..85")
					stop()
					h.dispose()
				end,
			})
		end)
	end)(verifyHarness);

	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
		type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
		type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)

		local Facet = require("../src")
		local engineLib = require("./lib/native_engine")
		local Compose: ComposeModule = Facet.Compose

		type World = {
			engine: engineLib.Engine,
			runtime: ComposeRuntime,
			UI: FacetControls,
			Host: RobloxHost,
			gui: GuiService,
			input: UserInputService,
			root: ScreenGui,
			node: Frame,
			stop: () -> (),
		}

		local function setup(
			build: (
				FacetControls,
				RobloxHost,
				engineLib.Engine,
				ComposeTypes.Runtime
			) -> Instance,
			options: SharedTypes.Config?
		): World
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			local input = engine.new("UserInputService")
			engine.environment.fakeOn(input, "GetLastInputType", function()
				return engine.types.Enum.UserInputType.MouseMovement
			end)
			engine.environment.fakeOn(input, "IsKeyDown", function()
				return false
			end)
			local root = engine.new("ScreenGui")
			local config: SharedTypes.Config = if options then table.clone(options) else {}
			config.types = engine.types
			config.guiService = gui
			config.services = { GuiService = gui, UserInputService = input }
			config.inputParent = root
			config.motionLevel = config.motionLevel or "none"
			local UI: FacetControls = Facet.controls(runtime, config)
			local Host = Facet.host(runtime)
			local stop, node = Nodes.mount(runtime, function()
				return build(UI, Host, engine, runtime)
			end, root, "Frame")
			return {
				engine = engine,
				runtime = runtime,
				UI = UI,
				Host = Host,
				gui = gui,
				input = input,
				root = root,
				node = node,
				stop = function()
					stop()
					runtime:dispose()
				end,
			}
		end

		local find = Nodes.find

		describe("native parity weaker actions", function()
			local scenario = Cases.bdd(it, "native_inputs::native parity weaker actions::")
			scenario("returns a pressed pop to its rest under an authored scale and keeps the native shadow", function()
				local package = Facet.themes.neutralPackage()
				assert(package.chrome).control = { kind = "native", shadow = "raised" }
				local world = setup(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame "Card" {
						Host.UIScale "Authored" { Scale = 0.8 },
						UI.Button "Pop" { label = "Pop", pop = true, onActivate = function() end },
					}
				end, { motionLevel = "normal", theme = package })
				local E = world.engine.types.Enum
				local node = Nodes.as(find(world.node, "Pop"), "TextButton")
				local authored = Nodes.as(find(world.node, "Authored"), "UIScale")
				local pop = assert(node:FindFirstChildWhichIsA("UIScale", true))
				local shadow = Nodes.as(find(node, "ChromeShadow"), "UIShadow")
				expect(shadow.ClassName):toBe("UIShadow")
				expect(shadow.Enabled):toBe(true)
				expect(pop.Scale):toBe(1)
				world.engine.environment.poke(node, "GuiState", E.GuiState.Press)
				Nodes.fire(node.Activated)
				world.engine.heartbeat:Fire(0.1)
				expect(pop.Scale > 1):toBe(true)
				expect((find(node, "ChromeShadow"))):toBe(shadow)
				expect(shadow.Enabled):toBe(true)
				world.engine.environment.poke(node, "GuiState", E.GuiState.Idle)
				world.engine.heartbeat:Fire(1)
				expect(pop.Scale):toBe(1)
				expect(authored.Scale):toBe(0.8)
				expect((find(node, "ChromeShadow"))):toBe(shadow)
				expect(shadow.Enabled):toBe(true)
				expect(world.engine.environment.isAlive(shadow)):toBe(true)
				world.stop()
				expect(world.engine.environment.isAlive(shadow)):toBe(false)
			end)
			scenario("gives native chrome no box that holds the control's automatic size", function()
				for _, live in { false, true } do
					local package = Facet.themes.neutralPackage()
					assert(package.chrome).control = { kind = "native", shadow = "raised" }
					local world = setup(function(UI: FacetControls, Host: RobloxHost)
						return Host.Frame "Card" {
							UI.Button "Plain" { label = "Plain", onActivate = function() end },
						}
					end, { theme = if live then Facet.Compose.cell(package) else package })
					local node = Nodes.as(find(world.node, "Plain"), "TextButton")
					expect(Nodes.as(find(node, "ChromeShadow"), "UIShadow").ClassName):toBe("UIShadow")
					local boundary = Nodes.maybe(node:FindFirstChild("SkinBoundary", true), "Frame")
					if boundary then
						expect(boundary.Visible):toBe(false)
					end
					world.stop()
				end
			end)
			scenario("keeps a native shadow at the opacity of the fill that casts it", function()
				local package = Facet.themes.neutralPackage()
				assert(package.chrome).control = { kind = "native", shadow = "raised" }
				local world = setup(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame "Card" {
						UI.Button "Tint" { label = "Tint", onActivate = function() end },
					}
				end, { theme = package })
				local node = Nodes.as(find(world.node, "Tint"), "TextButton")
				local shadow = Nodes.as(find(node, "ChromeShadow"), "UIShadow")
				node.BackgroundTransparency = 0
				expect(shadow.Transparency):toBeCloseTo(0.35, 5)
				node.BackgroundTransparency = 0.8
				expect(shadow.Transparency):toBeCloseTo(1 - 0.65 * 0.2, 5)
				node.BackgroundTransparency = 1
				expect(shadow.Transparency):toBe(1)
				node.BackgroundTransparency = 0
				expect(shadow.Transparency):toBeCloseTo(0.35, 5)
				world.stop()
			end)
		end)
	end)(verifyHarness)
end
