--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	local ComposeCore = require("../src/vendor/compose/src/core")
	type ReadOnlyValue<T> = ComposeCore.ReadOnlyValue<T>
	type Use = <T>(ReadOnlyValue<T>) -> T
	local Facet = require("../src")
	local Compose = require("./native_restored_controls_fixtures").Compose
	local build = require("./native_restored_controls_fixtures").build
	local refusal = require("./native_restored_controls_fixtures").refusal
	local mentions = require("./native_restored_controls_fixtures").mentions

	verifyHarness:suite("native restored controls: Text", function()
		verifyHarness:case("paints text with its type role and follows a bound text without a rebuild", {
			id = "native_restored_controls::native restored controls: Text::paints text with its type role and follows a bound text without a rebuild",
			run = function()
				local value = Compose.cell("Lap 1")
				local root, _, stop = build(nil, function(UI)
					return UI.Text "Lap" { text = value, textRole = "title" }
				end)
				Verify.expect(root.ClassName):toBe("TextLabel")
				Verify.expect(root.Name):toBe("Lap")
				Verify.expect(Nodes.as(root, "TextLabel").Text):toBe("Lap 1")
				Verify.expect((root:HasTag("facet-text"))):toBe(true)
				Verify.expect((root:HasTag("facet-type-title"))):toBe(true)
				value:set("Lap 2")
				Verify.expect(Nodes.as(root, "TextLabel").Text):toBe("Lap 2")
				stop()
				value:set("Lap 3")
				Verify.expect((value:peek())):toBe("Lap 3")
			end,
		})
	end)

	verifyHarness:suite("native restored controls: Label", function()
		local scenario = Cases.harness(verifyHarness, "native_restored_controls::native restored controls: Label::")
		for _, form in typed<<{ "cell" | "formula" | "function" }>>({ "cell", "formula", "function" }) do
			verifyHarness:case(`tracks a {form} title in the text and the accessible name without a rebuild`, {
				id = "native_restored_controls::"
					.. "native restored controls: Label"
					.. "::"
					.. `tracks a {form} title in the text and the accessible name without a rebuild`,
				run = function()
					local value = Compose.cell("Lap 1")
					local builds = 0
					local root, _, stop = build(nil, function(UI)
						builds += 1
						local title = if form == "cell"
							then value
							elseif form == "formula" then Compose.formula(function(use: Use)
								return use(value)
							end)
							else function(use: Use)
								return use(value)
							end
						return UI.Label "Lap" { title = title }
					end)
					local before = Nodes.as(root:FindFirstChild("Title"), "TextLabel")
					Verify.expect(before.Text):toBe("Lap 1")
					value:set("Lap 2")
					Verify.expect((root:FindFirstChild("Title"))):toBe(before)
					Verify.expect(before.Text):toBe("Lap 2")
					Verify.expect((root:GetAttribute("AccessibleLabel"))):toBe("Lap 2")
					Verify.expect(builds):toBe(1)
					stop()
					value:set("Lap 3")
					Verify.expect((value:peek())):toBe("Lap 3")
				end,
			})
		end

		scenario("draws an emoji or a short symbol icon as text and refuses an unknown icon name", function()
			local picture = Compose.cell("🏁")
			local root, _, stop = build(nil, function(UI)
				return UI.VStack "Row" {
					UI.Button "Go" { label = "Go", icon = "🏁" },
					UI.Button "Star" { name = "Star", icon = "★", shape = "circle" },
					UI.Button "Live" { label = "Live", icon = picture },
					UI.Label "Note" { title = "Finish", icon = "🏆" },
				}
			end)
			local function glyphOf(name: string, iconName: string)
				local icon = Nodes.as(
					Nodes.as(root:FindFirstChild(name, true), "GuiObject"):FindFirstChild(iconName, true),
					"ImageLabel"
				)
				Verify.expect(icon.ClassName):toBe("ImageLabel")
				Verify.expect(icon.Image):toBe("")
				local glyph = Nodes.as(icon:FindFirstChild("Glyph"), "TextLabel")
				Verify.expect(glyph.ClassName):toBe("TextLabel")
				return glyph
			end
			Verify.expect(glyphOf("Go", "LeadingIcon").Text):toBe("🏁")
			Verify.expect(glyphOf("Star", "LeadingIcon").Text):toBe("★")
			Verify.expect(glyphOf("Note", "Icon").Text):toBe("🏆")
			Verify.expect(glyphOf("Live", "LeadingIcon").Text):toBe("🏁")
			picture:set("🏆")
			Verify.expect(glyphOf("Live", "LeadingIcon").Text):toBe("🏆")
			for _, node in root:GetDescendants() do
				Verify.expect(node:GetAttribute("FacetError")):toBeNil()
			end
			stop()
			local typo = refusal(function(UI)
				return UI.Button { label = "Kart", icon = "kart" }
			end)
			Verify.expect((mentions(typo, "is not a theme icon name, an rbx asset, an emoji or a short symbol")))
				:toBe(true)
			local long = refusal(function(UI)
				return UI.Button { label = "Long", icon = "🏁🏁🏁🏁🏁🏁🏁🏁🏁" }
			end)
			Verify.expect((mentions(long, "is not a theme icon name"))):toBe(true)
		end)

		scenario(
			"draws a full-colour image icon through glyph, with its placeholder while it loads or fails",
			function()
				local settle: { (string?) -> () } = {}
				local refuse: { (unknown) -> () } = {}
				local root, _, stop = build(nil, function(UI)
					local function sticker(name: string): Instance
						return UI.Button(name)({
							label = name,
							glyph = function(): GuiObject
								return UI.AsyncImage {
									image = "rbxassetid://123",
									loader = function(
										_source: string,
										resolve: (string?) -> (),
										reject: (unknown) -> ()
									)
										table.insert(settle, resolve)
										table.insert(refuse, reject)
										return function() end
									end,
									placeholder = function(): GuiObject
										return UI.Text { text = "🛒" }
									end,
								}
							end,
						})
					end
					return UI.VStack "Row" { sticker("Shop"), sticker("Pass") }
				end)
				local function parts(name: string)
					local glyph = Nodes.as(
						Nodes.as(root:FindFirstChild(name, true), "TextButton"):FindFirstChild("LeadingGlyph", true),
						"Frame"
					)
					return glyph, glyph:FindFirstChild("Image", true), glyph:FindFirstChild("Placeholder", true)
				end
				local glyph, image, placeholder = parts("Shop")
				Verify.expect(glyph:HasTag("facet-button-glyph")):toBe(true)
				Verify.expect(Nodes.as(image, "ImageLabel"):HasTag("facet-icon")):toBe(false)
				Verify.expect(Nodes.as(image, "ImageLabel").Visible):toBe(false)
				Verify.expect(Nodes.as(placeholder, "Frame").Visible):toBe(true)
				Verify.expect(assert(assert(placeholder):FindFirstChildWhichIsA("TextLabel", true)).Text):toBe("🛒")
				settle[1]("rbxassetid://123")
				Verify.expect(Nodes.as(image, "ImageLabel").Visible):toBe(true)
				Verify.expect(Nodes.as(image, "ImageLabel").Image):toBe("rbxassetid://123")
				Verify.expect(Nodes.as(placeholder, "Frame").Visible):toBe(false)
				local _, failedImage, failedPlaceholder = parts("Pass")
				refuse[2]("withheld")
				Verify.expect(Nodes.as(failedImage, "ImageLabel").Visible):toBe(false)
				Verify.expect(Nodes.as(failedPlaceholder, "Frame").Visible):toBe(true)
				stop()
			end
		)

		scenario("says what glyph takes when it gets an Instance", function()
			local art, _, stop = build(nil, function(_, Host)
				return Host.Frame {}
			end)
			local failure = refusal(function(UI)
				return Nodes.invoke(UI.Button, { label = "Shop", glyph = art })
			end)
			Verify.expect((mentions(failure, "glyph must be a function that returns a GuiObject, got Instance")))
				:toBe(true)
			stop()
		end)

		scenario("refuses an unknown semantic icon and plain-text options", function()
			local unknownIcon = refusal(function(UI)
				return UI.Label { title = "Saved", icon = "unknown-semantic-icon" }
			end)
			Verify.expect((mentions(unknownIcon, "unknown icon"))):toBe(true)
			local plainText = refusal(function(UI)
				return Nodes.invoke(UI.Label, { text = "Saved" })
			end)
			Verify.expect((mentions(plainText, "UI.Text"))):toBe(true)
		end)

		scenario("shows every standard glyph with its registry art", function()
			local icons = require("../src/ui/icons")
			local StandardIcons = require("../examples/standard_icons")
			local theme = StandardIcons.apply(Facet.themes.neutralPackage())
			for name, art in icons.ART do
				local root, _, stop = build({ theme = theme }, function(UI)
					return UI.Label { title = name, icon = name }
				end)
				Verify.expect(Nodes.as(root:FindFirstChild("Icon", true), "ImageLabel").Image)
					:toBe(StandardIcons.CONTENT[name])
				Verify.expect(art.contentId == nil or art.contentId == StandardIcons.CONTENT[name]):toBe(true)
				stop()
			end
		end)

		scenario("sizes an icon Button caption like a text-only Button label", function()
			local root, _, stop = build(nil, function(UI, Host)
				return Host.Frame {
					UI.Button "Plain" { label = "Harvest all" },
					UI.Button "Iconic" { label = "Harvest all", icon = "checkmark" },
				}
			end)
			local title = Nodes.as(
				Nodes.as(root:FindFirstChild("Iconic"), "TextButton"):FindFirstChild("Title", true),
				"TextLabel"
			)
			Verify.expect(title:HasTag("facet-type-control")):toBe(true)
			Verify.expect(title:HasTag("facet-type-body")):toBe(false)
			stop()
		end)

		scenario("draws a standard control glyph as strokes until the theme supplies its art", function()
			local root, _, stop = build(nil, function(UI)
				return UI.Label { title = "Saved", icon = "checkmark" }
			end)
			local function strokes(node: Instance): { Path2D }
				local found: { Path2D } = {}
				for _, child in node:GetChildren() do
					if child:IsA("Path2D") and child.Name == "Stroke" then
						table.insert(found, child)
					end
				end
				return found
			end
			local icon = Nodes.as(root:FindFirstChild("Icon", true), "ImageLabel")
			Verify.expect(icon.Image):toBe("")
			Verify.expect(#strokes(icon)):toBe(1)
			Verify.expect(#strokes(icon)[1]:GetControlPoints()):toBe(3)
			stop()
			local StandardIcons = require("../examples/standard_icons")
			local themed, _, stopThemed = build(
				{ theme = StandardIcons.apply(Facet.themes.neutralPackage()) },
				function(UI)
					return UI.Label { title = "Saved", icon = "checkmark" }
				end
			)
			local art = Nodes.as(themed:FindFirstChild("Icon", true), "ImageLabel")
			Verify.expect(art.Image):toBe(StandardIcons.CONTENT.checkmark)
			Verify.expect(#strokes(art)):toBe(0)
			stopThemed()
			local name = Compose.cell("chevron.down")
			local live, _, stopLive = build(nil, function(UI)
				return UI.Button { label = "More", icon = name }
			end)
			local liveIcon = Nodes.as(live:FindFirstChild("LeadingIcon", true), "ImageLabel")
			local function tip(): number
				return math.round(strokes(liveIcon)[1]:GetControlPoints()[2].Position.Y.Scale * 100)
			end
			Verify.expect(tip()):toBe(66)
			name:set("chevron.up")
			Verify.expect(tip()):toBe(34)
			Verify.expect(#strokes(liveIcon)):toBe(1)
			stopLive()
			local unknown = refusal(function(UI)
				return UI.Label { title = "Kart", icon = "kart" }
			end)
			Verify.expect((mentions(unknown, "unknown icon 'kart'"))):toBe(true)
		end)

		scenario("shows the filled art of a game glyph and draws strokes for a name without art", function()
			local icons = require("../src/ui/icons")
			local iconStrokes = require("../src/ui/icon_strokes")
			for name in icons.ART do
				Verify.expect(`{name} strokes: {iconStrokes[name] ~= nil}`):toBe(`{name} strokes: true`)
			end
			local filled, _, stopFilled = build(nil, function(UI)
				return UI.Label { title = "Health", icon = "heart", iconRole = "error" }
			end)
			local heart = Nodes.as(filled:FindFirstChild("Icon", true), "ImageLabel")
			Verify.expect(heart.Image):toBe(icons.ART.heart.contentId)
			Verify.expect(heart:HasTag("facet-icon-error")):toBe(true)
			Verify.expect(heart:FindFirstChildWhichIsA("Path2D")):toBeNil()
			stopFilled()
			local root, _, stop = build(nil, function(UI)
				return UI.Button { icon = "menu", name = "Menu" }
			end)
			local icon: ImageLabel? = nil
			local paths: { Path2D } = {}
			for _, node in root:GetDescendants() do
				if node:IsA("Path2D") and node.Name == "Stroke" then
					local parent = node.Parent
					if parent and parent:IsA("ImageLabel") then
						icon = parent
						table.insert(paths, node)
					end
				end
			end
			local expected = iconStrokes.menu
			Verify.expect(#paths):toBe(#expected)
			Verify.expect(assert(icon).Image):toBe("")
			for index, path in paths do
				Verify.expect(#path:GetControlPoints()):toBe(#expected[index].points)
				Verify.expect(path.Closed):toBe(expected[index].closed)
			end
			stop()
		end)
	end)

	verifyHarness:suite("native restored controls: Image", function()
		verifyHarness:case("checks each geometry key against its mode in both directions", {
			id = "native_restored_controls::native restored controls: Image::checks each geometry key against its mode in both directions",
			run = function()
				local cases: { { spec: {}, fragment: string } } = {
					{ spec = { scaleMode = "tile" }, fragment = "requires tileSize" },
					{
						spec = { scaleMode = "tile", tileSize = { width = 1.5, height = 2 } },
						fragment = "whole pixels",
					},
					{ spec = { tileSize = { width = 2, height = 2 } }, fragment = "tileSize requires scaleMode tile" },
					{ spec = { scaleMode = "slice" }, fragment = "requires sliceCenter" },
					{
						spec = { sliceCenter = { x0 = 1, y0 = 1, x1 = 2, y1 = 2 } },
						fragment = "requires scaleMode slice",
					},
					{ spec = { sliceScale = 2 }, fragment = "sliceScale requires scaleMode slice" },
					{
						spec = {
							scaleMode = "slice",
							sliceCenter = { x0 = 1, y0 = 1, x1 = 2, y1 = 2 },
							sliceScale = 0,
						},
						fragment = "above zero",
					},
					{
						spec = { scaleMode = Compose.cell("fit"), tileSize = { width = 2, height = 2 } },
						fragment = "static",
					},
					{
						spec = {
							shape = "circle",
							scaleMode = "slice",
							sliceCenter = { x0 = 1, y0 = 1, x1 = 2, y1 = 2 },
						},
						fragment = "circle cannot slice",
					},
					{ spec = { scaleMode = "zoom" }, fragment = "scaleMode must be" },
					{ spec = { imageFraming = { width = 2, height = 2 } }, fragment = "unknown option" },
					{ spec = { aspectRatio = 0 }, fragment = "aspectRatio must be a number above zero" },
					{
						spec = { paintRect = { x0 = 16, y0 = 16, x1 = 376, y1 = 166 } },
						fragment = "paintRect = { x0, y0, x1, y1, width, height }",
					},
					{
						spec = { paintRect = { x0 = 16, y0 = 16, x1 = 400, y1 = 166, width = 392, height = 182 } },
						fragment = "inside an image of width by height",
					},
					{
						spec = { paintRect = { x0 = 60, y0 = 16, x1 = 60, y1 = 166, width = 392, height = 182 } },
						fragment = "rectangle of the paint",
					},
					{
						spec = {
							image = Compose.cell("rbxassetid://1"),
							paintRect = { x0 = 16, y0 = 16, x1 = 376, y1 = 166, width = 392, height = 182 },
						},
						fragment = "paintRect belongs to one image",
					},
					{
						spec = { shape = "circle", aspectRatio = 2 },
						fragment = "circle has its own aspect ratio",
					},
				}
				for _, case in cases do
					Verify.expect((mentions(
						refusal(function(UI)
							return Nodes.invoke(UI.Image, case.spec)
						end),
						case.fragment
					))):toBe(true)
				end
				local mode = Compose.cell<<"crop" | "fill" | "fit" | "slice" | "stretch" | "tile">>("fit")
				local root, engine, stop = build(nil, function(UI)
					return UI.Image { scaleMode = mode }
				end)
				local ok, failure = pcall(function()
					mode:set("tile")
				end)
				Verify.expect(ok):toBe(false)
				Verify.expect((mentions(tostring(failure), "static geometry"))):toBe(true)
				Verify.expect(Nodes.as(root, "ImageLabel").ScaleType):toBe(engine.types.Enum.ScaleType.Fit)
				stop()
			end,
		})
	end)

	verifyHarness:suite("native restored controls: Image paint", function()
		verifyHarness:case("records paintRect on the ImageLabel for the review", {
			id = "native_restored_controls::native restored controls: Image paint::records paintRect on the ImageLabel for the review",
			run = function()
				local card, engine, stopCard = build(nil, function(UI)
					return UI.Image {
						image = "rbxassetid://1",
						scaleMode = "stretch",
						paintRect = { x0 = 16, y0 = 16, x1 = 376, y1 = 166, width = 392, height = 182 },
					}
				end)
				Verify.expect(card:GetAttribute("FacetPaintRect")):toBe(engine.types.Rect.new(16, 16, 376, 166))
				Verify.expect(card:GetAttribute("FacetSourceSize")):toBe(engine.types.Vector2.new(392, 182))
				stopCard()
				local plain, _, stopPlain = build(nil, function(UI)
					return UI.Image { image = "rbxassetid://1" }
				end)
				Verify.expect(plain:GetAttribute("FacetPaintRect")):toBe(nil)
				Verify.expect(plain:GetAttribute("FacetSourceSize")):toBe(nil)
				stopPlain()
			end,
		})
	end)

	verifyHarness:suite("native restored controls: Image size", function()
		verifyHarness:case("takes its size from width, height and aspectRatio", {
			id = "native_restored_controls::native restored controls: Image size::takes its size from width, height and aspectRatio",
			run = function()
				local band, engine, stopBand = build(nil, function(UI)
					return UI.Image { image = "rbxassetid://1", width = "fill", height = 120 }
				end)
				local D2, E = engine.types.UDim2, engine.types.Enum
				Verify.expect(band.Size):toBe(D2.new(1, 0, 0, 120))
				Verify.expect(band:FindFirstChildWhichIsA("UIAspectRatioConstraint")):toBe(nil)
				stopBand()
				local card, _, stopCard = build(nil, function(UI)
					return UI.Image { image = "rbxassetid://1", width = 150, aspectRatio = 0.5 }
				end)
				Verify.expect(card.Size):toBe(D2.new(0, 150, 0, 300))
				local held = assert(card:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
				Verify.expect(held.AspectRatio):toBe(0.5)
				Verify.expect(held.DominantAxis):toBe(E.DominantAxis.Width)
				Verify.expect(held.AspectType):toBe(E.AspectType.FitWithinMaxSize)
				stopCard()
				local tall, _, stopTall = build(nil, function(UI)
					return UI.Image { image = "rbxassetid://1", height = "fill", aspectRatio = 2 }
				end)
				Verify.expect(tall.Size):toBe(D2.new(1, 0, 1, 0))
				local led = assert(tall:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
				Verify.expect(led.DominantAxis):toBe(E.DominantAxis.Height)
				Verify.expect(led.AspectType):toBe(E.AspectType.ScaleWithParentSize)
				stopTall()
				local alone, _, stopAlone = build(nil, function(UI)
					return UI.Image { image = "rbxassetid://1", aspectRatio = 2 }
				end)
				Verify.expect(alone.Size.Y.Offset > 0):toBe(true)
				Verify.expect(alone.Size.X.Offset):toBe(alone.Size.Y.Offset * 2)
				stopAlone()
				local wide = Compose.cell<<"fill" | number>>(72)
				local live, _, stopLive = build(nil, function(UI)
					return UI.Image { image = "rbxassetid://1", width = wide, aspectRatio = 0.5 }
				end)
				Verify.expect(live.Size):toBe(D2.new(0, 72, 0, 144))
				wide:set(150)
				Verify.expect(live.Size):toBe(D2.new(0, 150, 0, 300))
				wide:set("fill")
				Verify.expect(live.Size):toBe(D2.new(1, 0, 1, 0))
				Verify.expect(assert(live:FindFirstChildWhichIsA("UIAspectRatioConstraint")).AspectType)
					:toBe(E.AspectType.ScaleWithParentSize)
				stopLive()
			end,
		})
	end)

	require("./native_restored_controls_buttons")(verifyHarness)
end
