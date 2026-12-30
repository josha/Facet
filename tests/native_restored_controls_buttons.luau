--!strict
local typed = require("./lib/typed")
local exampleThemes = require("./lib/example_themes")
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local Compose = require("./native_restored_controls_fixtures").Compose
	local themes = require("./native_restored_controls_fixtures").themes
	local Roblox = require("./lib/native_engine").types
	local SHIPPED = require("./native_restored_controls_fixtures").SHIPPED
	local build = require("./native_restored_controls_fixtures").build
	local refusal = require("./native_restored_controls_fixtures").refusal
	local mentions = require("./native_restored_controls_fixtures").mentions
	local sheetOf = require("./native_restored_controls_fixtures").sheetOf
	local style = require("./native_restored_controls_fixtures").style
	local packages = require("./native_restored_controls_fixtures").packages

	verifyHarness:suite("native restored controls: bare Button", function()
		verifyHarness:case("has the size of its face, with no plate and no label", {
			id = "native_restored_controls::native restored controls: bare Button::has the size of its face, with no plate and no label",
			run = function()
				local root, engine, stop = build(nil, function(UI)
					return UI.Button "Piece" {
						appearance = "bare",
						name = "Piece",
						UI.Image "Face" { image = "rbxassetid://1", width = 40, height = 56 },
					}
				end)
				Verify.expect((root:HasTag("facet-appearance-bare"))):toBe(true)
				Verify.expect(root.Size):toBe(engine.types.UDim2.new())
				Verify.expect(root.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.XY)
				Verify.expect(root.BackgroundTransparency):toBe(1)
				Verify.expect(root:FindFirstChild("Face", true) ~= nil):toBe(true)
				stop()
				local plain, _, stopPlain = build(nil, function(UI)
					return UI.Button "Deal" { label = "Deal" }
				end)
				Verify.expect((plain:HasTag("facet-appearance-bare"))):toBe(false)
				stopPlain()
			end,
		})
	end)

	verifyHarness:suite("native restored controls: Divider", function()
		local scenario = Cases.harness(verifyHarness, "native_restored_controls::native restored controls: Divider::")
		scenario("uses the theme hairline weight by default and accepts pixels or a metric name", function()
			local theme = Compose.cell(themes.neutralPackage())
			local root, engine, stop = build({ theme = theme }, function(UI)
				return UI.VStack {
					UI.Divider "Default" {},
					UI.Divider "Pixels" { thickness = 3 },
					UI.Divider "Step" { thickness = "xs" },
				}
			end)
			local UDim2 = engine.types.UDim2
			Verify.expect(Nodes.as(root:FindFirstChild("Default"), "Frame").Size):toBe(UDim2.new(1, 0, 0, 1))
			Verify.expect(Nodes.as(root:FindFirstChild("Pixels"), "Frame").Size):toBe(UDim2.new(1, 0, 0, 3))
			local xs = themes.neutralPackage().metrics.space.xs
			Verify.expect(Nodes.as(root:FindFirstChild("Step"), "Frame").Size):toBe(UDim2.new(1, 0, 0, xs))
			local heavy = themes.neutralPackage()
			heavy.metrics.strokes.hairline = 2
			theme:set(heavy)
			Verify.expect(Nodes.as(root:FindFirstChild("Default"), "Frame").Size):toBe(UDim2.new(1, 0, 0, 2))
			stop()
			local zeroThickness = refusal(function(UI)
				return UI.Divider { thickness = 0 }
			end)
			Verify.expect((mentions(zeroThickness, "positive number"))):toBe(true)
		end)

		scenario("leaves its transparency at the class default so the divider rule paints the line", function()
			local root, _, stop = build(nil, function(UI)
				return UI.Divider {}
			end)
			Verify.expect(root.BackgroundTransparency):toBe(0)
			Verify.expect(root.BorderSizePixel):toBe(0)
			stop()
			Verify.expect((mentions(
				refusal(function(UI)
					return Nodes.invoke(UI.Divider, { appearance = "loud" })
				end),
				"standard or strong"
			))):toBe(true)
		end)

		scenario("spends the transparency the hairline strokes spend in every shipped package", function()
			local count = 0
			for _, entry in packages() do
				local sheet, stop = sheetOf(entry.package)
				local extra = entry.package.style.themes[1].extra
				local divider = style(sheet, ".facet-divider").BackgroundTransparency
				local stroke = style(sheet, ".facet-shortcut-hint::UIStroke").Transparency
				Verify.expect(divider):toBe(stroke)
				Verify.expect(divider):toBe(if extra then extra.hairlineOpacity or 0.92 else 0.92)
				local strong = style(sheet, ".facet-divider-strong").BackgroundTransparency
				Verify.expect(strong < divider):toBe(true)
				stop()
				count += 1
			end
			Verify.expect(count):toBe(#SHIPPED + 1)
		end)

		scenario("composited over its surface, a washed divider is quieter than secondary content", function()
			type Shade = { read R: number, read G: number, read B: number }
			local function distance(a: Shade, b: Shade): number
				return math.max(math.abs(a.R - b.R), math.abs(a.G - b.G), math.abs(a.B - b.B))
			end
			local washed, bold = 0, {}
			for _, entry in packages() do
				local sheet, stop = sheetOf(entry.package)
				local rule = style(sheet, ".facet-divider")
				local transparency = rule.BackgroundTransparency
				if transparency < 0.5 then
					table.insert(bold, entry.label)
				else
					washed += 1
					local ink = rule.BackgroundColor3
					local words = style(sheet, ".facet-secondary").TextColor3
					local grounds: { Color3 } = {
						style(sheet, ".facet-level-segment").BackgroundColor3,
						style(sheet, ".facet-pane").BackgroundColor3,
					}
					for _, ground in grounds do
						local alpha = 1 - transparency
						local seam = {
							R = ground.R + (ink.R - ground.R) * alpha,
							G = ground.G + (ink.G - ground.G) * alpha,
							B = ground.B + (ink.B - ground.B) * alpha,
						}
						Verify.expect(distance(seam, ground) > 0):toBe(true)
						Verify.expect(distance(seam, ground) < distance(words, ground)):toBe(true)
					end
				end
				stop()
			end
			Verify.expect(washed >= #SHIPPED):toBe(true)
			Verify.expect((table.concat(bold, ","))):toBe("pixel_quest")
		end)
	end)

	verifyHarness:suite("native restored controls: Spacer", function()
		verifyHarness:case("keeps an explicit native size and refuses an invalid minimum", {
			id = "native_restored_controls::native restored controls: Spacer::keeps an explicit native size and refuses an invalid minimum",
			run = function()
				local root, engine, stop = build(nil, function(UI)
					return UI.HStack {
						UI.Spacer "Gap" { Size = Roblox.UDim2.fromOffset(40, 4), minLength = 8 },
					}
				end)
				Verify.expect(Nodes.as(root:FindFirstChild("Gap"), "Frame").Size)
					:toBe(engine.types.UDim2.fromOffset(40, 4))
				stop()
				for _, value in typed<<{ number | string }>>({ -1, "huge" }) do
					Verify.expect(refusal(function(UI)
						return UI.HStack { Nodes.invoke(UI.Spacer, { minLength = value }) }
					end) ~= nil):toBe(true)
				end
			end,
		})
	end)

	verifyHarness:suite("native restored controls: floating plates", function() end);

	(function(verifyHarness: Verify.Harness)
		type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
		type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)

		local Facet = require("../src")
		local engineLib = require("./lib/native_engine")
		local Compose: ComposeModule = Facet.Compose
		local themes = Facet.themes

		type World = {
			engine: engineLib.Engine,
			runtime: ComposeRuntime,
			gui: GuiService,
			input: UserInputService,
			root: ScreenGui,
			settle: () -> (),
			stop: () -> (),
		}

		local function setup(
			build: (Facet.Controls, Facet.Host, engineLib.Engine) -> Facet.Child,
			options: Nodes.Fields?
		): World
			local engine = engineLib.new()
			local runtime: ComposeRuntime = Facet.Roblox.createRuntime(engine)
			local gui = engine.new("GuiService")
			local input = engine.new("UserInputService")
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
				motionLevel = "none",
			}
			Nodes.merge(config, options)
			local controlOptions: Facet.ControlOptions = config
			local UI = Facet.controls(runtime, controlOptions)
			local Host = Facet.host(runtime)
			local stop, root = Nodes.mount(runtime, function()
				return Host.ScreenGui { build(UI, Host, engine) }
			end, engine.new("Folder"), "ScreenGui")
			return {
				engine = engine,
				runtime = runtime,
				gui = gui,
				input = input,
				root = root,
				settle = function()
					for _ = 1, 60 do
						engine.heartbeat:Fire(1 / 60)
					end
				end,
				stop = function()
					stop()
					runtime:dispose()
				end,
			}
		end

		local find = Nodes.find

		local StandardIcons = require("../examples/standard_icons")
		local function glyph(name: string): string?
			local icon = themes.resolveIcon(StandardIcons.apply(themes.neutralPackage()), name)
			return if type(icon) == "string" then icon else nil
		end

		local function paintedIcon(row: TextButton): string?
			local icon = Nodes.as(find(row, "LeadingIcon"), "ImageLabel")
			return if icon and icon.Visible then icon.Image else nil
		end

		verifyHarness:suite("native parity weak3 h1", function()
			verifyHarness:case("resolves the Club check icon when a collapsible title changes", {
				id = "native_restored_controls::native parity weak3 h1::resolves the Club check icon when a collapsible title changes",
				run = function()
					local club = Compose.cell(false)
					local theme = Compose.cell(StandardIcons.apply(themes.neutralPackage()))
					local world = setup(function(UI)
						return UI.CollapsibleView "Settings" {
							label = "Race settings",
							expanded = Compose.cell(false),
							icon = Compose.formula(function(use: Use): string
								return if use(club) then "check" else "flag"
							end),
							content = function(): Instance
								return UI.Toggle "Club" { value = club, label = "Club membership" }
							end,
						}
					end, { theme = theme })
					local trigger = Nodes.as(find(world.root, "Settings"), "TextButton")
					Verify.expect(paintedIcon(trigger)):toBe(glyph("flag"))
					Nodes.fire(trigger.Activated)
					world.settle()
					local toggle = Nodes.as(find(world.root, "Club"), "TextButton")
					Verify.expect(toggle ~= nil):toBe(true)
					Nodes.fire(toggle.Activated)
					Verify.expect(paintedIcon(trigger)):toBe(glyph("checkmark"))
					Verify.expect(find(world.root, "Settings")):toBe(trigger)
					for _, name in { "glossy_mobile", "fantasy_parchment", "scifi_hud" } do
						theme:set(StandardIcons.apply(exampleThemes.build(name, themes)))
						Verify.expect(paintedIcon(trigger)):toBe(glyph("checkmark"))
					end
					world.stop()
				end,
			})
		end)
	end)(verifyHarness)
end
