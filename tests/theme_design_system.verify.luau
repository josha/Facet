--!strict
local Verify = require("@verify/src/core")

return function(harness: Verify.Harness)
	local Facet = require("../src")
	local engineLib = require("./lib/native_engine")
	local styleProperties = require("./lib/style_properties")
	local Compose = Facet.Compose
	local expect = Verify.expect

	type RGB = { r: number, g: number, b: number }
	local DARK: { [string]: RGB } = {
		hudPlate = { r = 0.05, g = 0.09, b = 0.14 },
		hudEdge = { r = 0.38, g = 0.84, b = 0.93 },
		windowEdge = { r = 0.32, g = 0.36, b = 0.43 },
		sheetPlate = { r = 0.09, g = 0.11, b = 0.15 },
	}
	local LIGHT: { [string]: RGB } = {
		hudPlate = { r = 0.93, g = 0.96, b = 0.98 },
		hudEdge = { r = 0.05, g = 0.36, b = 0.47 },
		windowEdge = { r = 0.62, g = 0.66, b = 0.72 },
		sheetPlate = { r = 0.99, g = 0.98, b = 0.96 },
	}

	local function harbor()
		local definition = Facet.themes.neutralPackage()
		definition.identity.id = "harbor"
		definition.identity.displayName = "Harbor"
		for _, palette in definition.style.themes do
			local roles = if palette.name == "Dark" then DARK else LIGHT
			local extra = assert(palette.extra, "the neutral palettes have extra roles")
			for name, value in roles do
				extra[name] = value
			end
		end
		definition.metrics.strokes.hud = 2
		definition.metrics.strokes.window = 1
		definition.rules = {
			{
				selector = ".harbor-hud",
				properties = { BackgroundColor3 = { role = "hudPlate" }, BackgroundTransparency = 0.25 },
			},
			{
				selector = ".harbor-hud::UIStroke",
				properties = { Color = { role = "hudEdge" }, Thickness = { metric = "strokes.hud" } },
			},
			{ selector = ".harbor-hud::UICorner", properties = { CornerRadius = { udim = { 0, 6 } } } },
			{ selector = ".harbor-hud >> .facet-text", properties = { TextColor3 = { role = "hudEdge" } } },
			{
				selector = ".harbor-window::UIStroke",
				properties = { Color = { role = "windowEdge" }, Thickness = { metric = "strokes.window" } },
			},
			{ selector = ".harbor-sheet", properties = { BackgroundColor3 = { role = "sheetPlate" } } },
		}
		return definition
	end

	local function near(actual: unknown, wanted: RGB)
		assert(typeof(actual) == "Color3", `expected a Color3, got {typeof(actual)}`)
		local color = actual :: Color3
		expect(math.abs(color.R - wanted.r) < 0.005 and math.abs(color.G - wanted.g) < 0.005):toBeTrueWith(
			`{color.R}, {color.G}, {color.B}`
		)
		expect(math.abs(color.B - wanted.b) < 0.005):toBeTrueWith(`{color.B}`)
	end

	harness:suite("theme design system walkthrough", function()
		harness:case("family rules follow custom palette roles, custom metrics and distance", {
			id = "theme_design_system::families",
			run = function(t: Verify.Context)
				local package, report = Facet.themes.define(harbor())
				expect(report.ok):toBe(true)
				local engine = engineLib.new()
				local runtime = Facet.Roblox.createRuntime(engine)
				local palette, distant = Compose.cell("Dark"), Compose.cell(false)
				local stop, mounted = runtime.mount(function()
					return Facet.themes.createStyleSheet(
						runtime,
						assert(package),
						{ types = engine.types, theme = palette, tenFoot = distant }
					)
				end, engine.new("Folder"))
				t:defer(function()
					stop()
					runtime:dispose()
				end)
				local sheet = mounted :: StyleSheet
				local function style(selector: string)
					for _, node in sheet:GetChildren() do
						local rule = node :: StyleRule
						if table.find(string.split(rule.Selector, ", "), selector) ~= nil then
							return styleProperties(rule)
						end
					end
					error("No rule: " .. selector)
				end
				near(style(".harbor-hud").BackgroundColor3, DARK.hudPlate)
				expect(style(".harbor-hud").BackgroundTransparency):toBe(0.25)
				near(style(".harbor-hud::UIStroke").Color, DARK.hudEdge)
				near(style(".harbor-hud >> .facet-text").TextColor3, DARK.hudEdge)
				near(style(".harbor-window::UIStroke").Color, DARK.windowEdge)
				near(style(".harbor-sheet").BackgroundColor3, DARK.sheetPlate)
				expect(style(".harbor-hud::UIStroke").Thickness):toBe(2)
				expect(style(".harbor-window::UIStroke").Thickness):toBe(1)
				local radius = style(".harbor-hud::UICorner").CornerRadius :: UDim
				expect(radius.Scale):toBe(0)
				expect(radius.Offset):toBe(6)
				palette:set("Light")
				near(style(".harbor-hud").BackgroundColor3, LIGHT.hudPlate)
				near(style(".harbor-sheet").BackgroundColor3, LIGHT.sheetPlate)
				distant:set(true)
				expect(style(".harbor-hud::UIStroke").Thickness):toBe(3)
				radius = style(".harbor-hud::UICorner").CornerRadius :: UDim
				expect(radius.Offset):toBe(6)
			end,
		})

		harness:case("define rejects a metric reference that is not one finite number", {
			id = "theme_design_system::numeric metric references",
			run = function()
				for _, path in { "radii", "strokes.missing", "typography.title" } do
					local definition = harbor()
					definition.rules = {
						{ selector = ".harbor-hud::UICorner", properties = { CornerRadius = { metric = path } } },
					}
					local package, report = Facet.themes.define(definition)
					expect(package):toBe(nil)
					expect(report.errors[1].field):toBe("rules.1.properties.CornerRadius")
					expect(report.errors[1].message):toBe(
						"A metric reference must name one finite numeric theme metric"
					)
				end
			end,
		})

		harness:case("a tagged layout container takes its plate from the family rule", {
			id = "theme_design_system::tagged container",
			run = function(t: Verify.Context)
				local engine = engineLib.new()
				local parent = engine.new("Folder")
				local runtime = Facet.Roblox.createRuntime(engine)
				local app = Facet.app({
					runtime = runtime,
					types = engine.types,
					parent = parent,
					theme = assert((Facet.themes.define(harbor()))),
				})
				t:defer(function()
					app.dispose()
					runtime:dispose()
				end)
				local plain: Instance, tagged: Instance
				app.mount(function(): Instance
					local UI = app.UI
					plain = UI.HStack "Plain" { UI.Text "A" { text = "1" } }
					tagged = Facet.tag(UI.HStack "Wallet" { UI.Text "Coins" { text = "1,250" } }, "harbor-hud")
					return UI.Screen "Root" { plain, tagged }
				end)
				expect(tagged:HasTag("harbor-hud")):toBe(true)
				expect(tagged:FindFirstChild("Coins", true) ~= nil):toBe(true)
				expect((plain :: Frame).BackgroundTransparency):toBe(1)
				expect((tagged :: Frame).BackgroundTransparency ~= 1):toBe(true)
			end,
		})
	end)
end
