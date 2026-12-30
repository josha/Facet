--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local VerifyRoblox = require("@verify/src/roblox")

return function(verifyHarness: Verify.Harness, controls: typeof(require("../src/design").controls))
	local Facet = require("../src")
	local Kit = require("./facet_compose_library_fixtures").Kit
	local Design = require("./facet_compose_library_fixtures").Design
	local engines = require("./lib/native_engine")
	type Context = { UI: Facet.Controls, types: typeof(engines.new().types), runtime: Facet.Runtime }
	type Engine = typeof(engines.new())
	local mount = require("./facet_compose_library_fixtures").mount
	local designEnvironment = require("./facet_compose_library_fixtures").designEnvironment
	local names = require("./facet_compose_library_fixtures").names
	local offline = require("./facet_compose_library_fixtures").offline
	local case = Cases.harness(verifyHarness, "facet_compose_library::")

	case("round trips and renders native room scene kinds", function(test: Verify.Context)
		local initial: Facet.DesignLiteral? = 2
		local brightness = Facet.Compose.cell(initial)
		local light: PointLight? = nil
		test:defer(mount(function(ctx: Context): unknown
			local Host = ctx.runtime.constructors
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				space = "3d",
				host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
					return Host[className](props, name)
				end,
			})
			Verify.expect(library.space):toBe("3d")
			Verify.expect(library.containerKind):toBe("Model")
			Verify.expect(library.kinds.PointLight.children):toBe("none")
			local value = Design.document.new("RoomScene", library, "Model")
			value = Design.document.setContract(value, library, {
				inputs = { { id = "brightness", kind = "readable", type = "number" } },
				outputs = {},
			})
			local part, lamp
			value, part = Design.document.insert(value, library, "n1", "Part")
			local properties: { [string]: Facet.DesignLiteral } = {
				CFrame = { 2, 3, 4, 0, 0, -1, 0, 1, 0, 1, 0, 0 },
				Size = { 12, 1, 10 },
				Color = "#334455",
				Material = "WoodPlanks",
				Transparency = 0.25,
				Anchored = true,
				CanCollide = false,
			}
			for key, literal in properties do
				value = Design.document.change(value, library, part, key, { literal = literal })
			end
			value, lamp = Design.document.insert(value, library, part, "PointLight")
			value = Design.document.change(value, library, lamp, "Brightness", { input = "brightness" })
			value = Design.document.change(value, library, lamp, "Range", { literal = 24 })
			value = Design.document.change(value, library, lamp, "Color", { literal = "#FFE8C2" })
			local code = Design.emit(value, library)
			for _, expected in
				{
					"): Instance",
					'Host.Model "Model"',
					'Host.Part "Part"',
					'Host.PointLight "PointLight"',
					"CFrame = CFrame.new(2, 3, 4, 0, 0, -1, 0, 1, 0, 1, 0, 0)",
					"Size = Vector3.new(12, 1, 10)",
					"Material = Enum.Material.WoodPlanks",
				}
			do
				Verify.expect(string.find(code, expected, 1, true) ~= nil):toBe(true)
			end
			local parsed = Design.parse(code, library)
			Verify.expect(Design.emit(parsed, library)):toBe(code)
			local built = Design.render(parsed, library, { bindings = { brightness = { readable = brightness } } })
			assert(typeof(built) == "Instance" and built:IsA("Model"))
			local actual = assert(built:FindFirstChildWhichIsA("Part"))
			Verify.expect(actual.CFrame):toBe(ctx.types.CFrame.new(2, 3, 4, 0, 0, -1, 0, 1, 0, 1, 0, 0))
			Verify.expect(actual.Size):toBe(ctx.types.Vector3.new(12, 1, 10))
			Verify.expect(actual.Color):toBe(ctx.types.Color3.fromHex("334455"))
			Verify.expect(actual.Material):toBe(ctx.types.Enum.Material.WoodPlanks)
			Verify.expect(actual.Transparency):toBe(0.25)
			Verify.expect(actual.Anchored):toBe(true)
			Verify.expect(actual.CanCollide):toBe(false)
			local actualLight = assert(actual:FindFirstChildWhichIsA("PointLight"))
			Verify.expect(actualLight.Brightness):toBe(2)
			Verify.expect(actualLight.Range):toBe(24)
			Verify.expect(actualLight.Color):toBe(ctx.types.Color3.fromHex("FFE8C2"))
			light = actualLight
			return built
		end).dispose)
		brightness:set(3)
		Verify.expect(assert(light).Brightness):toBe(3)
	end)

	case("converts native CFrame constructor forms and live components", function(test: Verify.Context)
		local initial: Facet.DesignLiteral? = 5
		local x = Facet.Compose.cell(initial)
		local part: Part? = nil
		test:defer(mount(function(ctx: Context): unknown
			local Host = ctx.runtime.constructors
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				space = "3d",
				host = function(className: string, name: string, props: { [unknown]: unknown }): unknown
					return Host[className](props, name)
				end,
			})
			local value = Design.document.new("Transforms", library, "Part")
			local forms: { Facet.DesignLiteral } = { {}, { 1, 2, 3 }, { 1, 2, 3, 0, 0, 0, 1 } }
			for _, components in forms do
				assert(type(components) == "table")
				value = Design.document.change(value, library, "n1", "CFrame", { literal = components })
				local code = Design.emit(value, library)
				local parsed = Design.parse(code, library)
				Verify.expect(Design.emit(parsed, library)):toBe(code)
				local built = Design.render(parsed, library)
				assert(typeof(built) == "Instance" and built:IsA("Part"))
				Verify.expect(built.CFrame)
					:toBe(if #components == 0 then ctx.types.CFrame.new() else ctx.types.CFrame.new(1, 2, 3))
			end
			value = Design.document.setContract(value, library, {
				inputs = { { id = "x", kind = "readable", type = "number", required = true } },
				outputs = {},
			})
			value = Design.document.change(value, library, "n1", "CFrame", { literal = { { input = "x" }, 2, 3 } })
			local code = Design.emit(value, library)
			local parsed = Design.parse(code, library)
			Verify.expect(Design.emit(parsed, library)):toBe(code)
			local built = Design.render(parsed, library, { bindings = { x = { readable = x } } })
			assert(typeof(built) == "Instance" and built:IsA("Part"))
			Verify.expect(built.CFrame.Position.X):toBe(5)
			part = built
			return built
		end).dispose)
		x:set(8)
		Verify.expect(assert(part).CFrame.Position.X):toBe(8)
	end)

	case("keeps theme-derived Path points through source and rendering", function(test: Verify.Context)
		local pinch = Facet.Compose.cell(0.2)
		local points = Facet.Compose.formula(function(use: Facet.Use): Facet.DesignLiteral?
			return {
				{ x = 0, y = 0.5, inX = 0, inY = 0, outX = use(pinch), outY = 0 },
				{ x = 1, y = 0.5, inX = -use(pinch), inY = 0, outX = 0, outY = 0 },
			}
		end)
		local stroke: Path2D? = nil
		local runtime: Facet.Runtime? = nil
		test:defer(mount(function(ctx: Context): unknown
			runtime = ctx.runtime
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				tokens = { path = "T.", require = 'local T = require "../DesignTokens"' },
			})
			local value = Design.document.change(
				Design.document.new("Glyph", library, "Path"),
				library,
				"n1",
				"points",
				{ token = "glyph.sparkle.points" }
			)
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, "points = T.glyph.sparkle.points,", 1, true) ~= nil):toBe(true)
			local parsed = Design.parse(code, library)
			Verify.expect(parsed.root.props.points.token):toBe("glyph.sparkle.points")
			Verify.expect(Design.emit(parsed, library)):toBe(code)
			local built = Design.render(parsed, library, {
				resolveToken = function(name: string): Facet.DesignResolved
					Verify.expect(name):toBe("glyph.sparkle.points")
					return { readable = points }
				end,
			})
			assert(typeof(built) == "Instance")
			local path = assert(built:FindFirstChild("Stroke"))
			assert(path:IsA("Path2D"))
			stroke = path
			return built
		end).dispose)
		Verify.expect(assert(stroke):GetControlPoints()[1].RightTangent.X.Scale):toBeCloseTo(0.2, 1e-6)
		pinch:set(0.35)
		assert(runtime):settle()
		local native = assert(stroke):GetControlPoints()
		Verify.expect(native[1].RightTangent.X.Scale):toBeCloseTo(0.35, 1e-6)
		Verify.expect(native[2].LeftTangent.X.Scale):toBeCloseTo(-0.35, 1e-6)
	end)

	case("maps a RadialMenu skin token to the public skin prop", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				tokens = { path = "T.", require = 'local T = require "../DesignTokens"' },
			})
			local value = Design.document.change(
				Design.document.new("Commands", library, "RadialMenu"),
				library,
				"n1",
				"skin",
				{ token = "skins.commands" }
			)
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, "skin = T.skins.commands,", 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			local built = Design.render(value, library, {
				token = function(name: string): Facet.DesignLiteral
					Verify.expect(name):toBe("skins.commands")
					return { launcher = { default = "rbxassetid://100", hover = "rbxassetid://101" } }
				end,
			})
			assert(typeof(built) == "Instance")
			local launcher = assert(built:FindFirstChild("Launcher", true))
			local skin = assert(launcher:FindFirstChild("RadialSkin", true))
			assert(skin:IsA("ImageLabel"))
			Verify.expect(skin.Image):toBe("rbxassetid://100")
			engine.environment.poke(VerifyRoblox.assertInstance(launcher), "GuiState", ctx.types.Enum.GuiState.Hover)
			ctx.runtime:settle()
			Verify.expect(skin.Image):toBe("rbxassetid://101")
			return built
		end).dispose)
	end)

	case("composes registered host Designs with shared controls and named actions", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local balance = Facet.Compose.cell(42)
			local chosen = 0
			local registration: Facet.DesignRegistered = {
				contract = {
					inputs = {
						{ id = "label", kind = "value", type = "string", preview = "Open" },
						{ id = "balance", kind = "readable", type = "number", preview = 0 },
					},
					outputs = { { id = "onChoose" } },
				},
				call = "Game.Surface",
				prelude = { 'local Game = require "../GameDesigns"' },
				build = function(UI: unknown, props: { [string]: unknown }, name: string): unknown
					Verify.expect(UI == ctx.UI):toBe(true)
					Verify.expect(props.balance == balance):toBe(true)
					local label = props.label
					local callback = Nodes.method(props, "onChoose")
					assert(type(label) == "string")
					return ctx.UI.Button(name) {
						label = label,
						onActivate = function()
							callback()
						end,
					}
				end,
			}
			local library = Kit.library({ UI = ctx.UI, types = ctx.types, designs = { Surface = registration } })
			local value = Design.document.setContract(Design.document.new("Parent", library, "VStack"), library, {
				inputs = {
					{ id = "title", kind = "value", type = "string", required = true },
					{ id = "balance", kind = "readable", type = "number", required = true },
				},
				outputs = { { id = "onOpen" } },
			})
			value = Design.document.insert(value, library, "n1", "Surface")
			local child = value.root.children[#value.root.children]
			value = Design.document.change(value, library, child.id, "label", { input = "title" })
			value = Design.document.change(value, library, child.id, "balance", { input = "balance" })
			value = Design.document.change(value, library, child.id, "onChoose", { output = "onOpen" })
			local code = Design.emit(value, library)
			Verify.expect(string.find(code, 'Game.Surface "Surface"', 1, true) ~= nil):toBe(true)
			Verify.expect(Design.emit(Design.parse(code, library), library)):toBe(code)
			local built = Design.render(value, library, {
				inputs = { title = "Edit row" },
				bindings = { balance = { readable = balance } },
				outputs = {
					onOpen = function()
						chosen += 1
					end,
				},
			})
			assert(typeof(built) == "Instance")
			local button = assert(built:FindFirstChild("Surface"))
			assert(button:IsA("TextButton"))
			Verify.expect(button.Text):toBe("Edit row")
			engine.environment.fire(VerifyRoblox.assertInstance(button), "Activated")
			Verify.expect(chosen):toBe(1)
			Verify.expect(offline().kinds.Surface):toBe(nil)
			local collision: Facet.DesignContext = { UI = {}, designs = { Text = registration } }
			local ok = pcall(Kit.library, collision)
			Verify.expect(ok):toBe(false)
			return built
		end).dispose)
	end)

	case("registers consumer leaves with typed props and lossless source", function(test: Verify.Context)
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			local activated = 0
			local function Emblem(name: string)
				return function(props: { label: string, onActivate: (InputObject?, number?) -> () }): GuiObject
					return ctx.UI.Button(name) { label = props.label, onActivate = props.onActivate }
				end
			end
			local kind: Facet.DesignKind = {
				fields = { label = { type = "string" }, onActivate = { type = "event" } },
				defaults = { label = "Emblem" },
				children = "none",
				category = "Game",
				call = "Game.Emblem",
				build = function(
					props: { [string]: Facet.DesignResolved },
					_children: { unknown },
					name: string
				): unknown
					local label = props.label.literal
					assert(type(label) == "string")
					local callback = assert(props.onActivate.callback)
					return Emblem(name) {
						label = label,
						onActivate = function()
							callback()
						end,
					}
				end,
			}
			local extension: Facet.DesignExtension =
				{ kinds = { Emblem = kind }, prelude = { 'local Game = require "../GameComponents"' } }
			local library = Kit.library({ UI = ctx.UI, types = ctx.types, extension = extension })
			local value = Design.document.setContract(Design.document.new("Badge", library, "Emblem"), library, {
				inputs = { { id = "label", kind = "value", type = "string", required = true } },
				outputs = { { id = "onChoose" } },
			})
			value = Design.document.change(value, library, "n1", "label", { input = "label" })
			value = Design.document.change(value, library, "n1", "onActivate", { output = "onChoose" })
			local code = Design.emit(value, library)
			for _, expected in
				{
					'local Game = require "../GameComponents"',
					'Game.Emblem "Emblem"',
					"label = props.label,",
					"label: string",
				}
			do
				Verify.expect(string.find(code, expected, 1, true) ~= nil):toBe(true)
			end
			local parsed = Design.parse(code, library)
			Verify.expect(parsed.root.kind):toBe("Emblem")
			Verify.expect(Design.emit(parsed, library)):toBe(code)
			local built = Design.render(parsed, library, {
				inputs = { label = "Captain" },
				outputs = {
					onChoose = function()
						activated += 1
					end,
				},
			})
			assert(typeof(built) == "Instance" and built:IsA("TextButton"))
			Verify.expect(built.Text):toBe("Captain")
			engine.environment.fire(VerifyRoblox.assertInstance(built), "Activated")
			Verify.expect(activated):toBe(1)
			Verify.expect(offline().kinds.Emblem):toBe(nil)
			local collision: Facet.DesignContext = { UI = {}, extension = { kinds = { Text = kind } } }
			local ok = pcall(Kit.library, collision)
			Verify.expect(ok):toBe(false)
			return built
		end).dispose)
	end)

	case("edits a registered consumer leaf in the Design editor", function(test: Verify.Context)
		local DesignEditor = require("../src/vendor/compose/design-editor")
		local editor: DesignEditor.Editor? = nil
		local runtime: Facet.Runtime? = nil
		test:defer(mount(function(ctx: Context, engine: Engine): unknown
			runtime = ctx.runtime
			local library = Kit.library({
				UI = ctx.UI,
				types = ctx.types,
				extension = {
					kinds = {
						Emblem = {
							fields = { label = { type = "string", default = "Emblem" } },
							defaults = { label = "Emblem" },
							children = "none",
							category = "Game",
							call = "Game.Emblem",
							build = function(
								props: { [string]: Facet.DesignResolved },
								_children: { unknown },
								name: string
							): unknown
								local label = props.label.literal
								assert(type(label) == "string")
								return ctx.UI.Text(name) { text = label }
							end,
						},
					},
					prelude = { 'local Game = require "../GameComponents"' },
				},
			})
			local host = ctx.UI.VStack "Editor" { width = "fill" }
			editor = DesignEditor.create(library, Design.document.new("Badge", library, "VStack"), host, {
				runtime = ctx.runtime,
				environment = designEnvironment(ctx, engine),
				stageSize = { X = 480, Y = 320 },
			})
			return host
		end).dispose)
		local opened = assert(editor)
		test:defer(opened.dispose)
		Verify.expect(opened.session.insert("Emblem")):toBe(true)
		Verify.expect(opened.session.change("label", { literal = "Captain" })):toBe(true)
		assert(runtime):settle()
		Verify.expect(opened.session.problem:peek()):toBe(nil)
		local id = opened.session.selected:peek()
		local built = assert(assert(opened.canvas.current().stage).nodes[id])
		assert(typeof(built) == "Instance" and built:IsA("TextLabel"))
		Verify.expect(built.Text):toBe("Captain")
		local code = Design.emit(opened.session.document:peek(), opened.session.library)
		Verify.expect(Design.emit(Design.parse(code, opened.session.library), opened.session.library)):toBe(code)
		Verify.expect(opened.session.undo()):toBe(true)
		assert(runtime):settle()
		local restored = assert((Design.document.find(opened.session.document:peek().root, id)))
		Verify.expect(restored.props.label.literal):toBe("Emblem")
	end)

	case("describes every Facet control as a Compose Design kind", function()
		local library = offline()
		local list = names()
		Verify.expect(Kit.controls == controls):toBe(true)
		Verify.expect(#list):toBeGreaterThan(60)
		for _, name in list do
			Verify.expect(library.kinds[name].call):toBe("UI." .. name)
			Verify.expect(library.kinds[name].category ~= nil):toBe(true)
		end
	end)

	case("keeps native design field metadata independent across controls", function()
		local seen: { [unknown]: boolean } = {}
		for _, spec in Kit.controls do
			for _, key in
				{
					"BackgroundColor3",
					"BackgroundTransparency",
					"Visible",
					"Rotation",
					"ClipsDescendants",
					"LayoutOrder",
				}
			do
				local field = spec.fields[key]
				if field then
					Verify.expect(seen[field]):toBe(nil)
					seen[field] = true
				end
			end
		end
		Verify.expect(Kit.controls.VirtualList.fields.BackgroundColor3):toEqual({
			type = "color",
			label = "Background color",
			order = 11,
			format = "color",
		})
		Verify.expect(Kit.controls.AdaptiveStack.fields.LayoutOrder):toEqual({
			type = "number",
			label = "Layout order",
			order = 11,
		})
	end)
end
