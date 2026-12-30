--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureNavigationTypes = require("../src/ui/navigation_types")
	local FixtureMediaTypes = require("../src/ui/media_types")
	local FixtureContentProps = require("../src/ui/content_props")
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local Compose = require("./native_card_fixtures").Compose
	local UDim2 = require("./lib/native_engine").types.UDim2
	local styleRules = require("./lib/style_rules")
	local cardSpec = require("./native_card_fixtures").cardSpec
	local mount = require("./native_card_fixtures").mount
	local attr = require("./native_card_fixtures").attr
	local plate = require("./native_card_fixtures").plate
	local primary = require("./native_card_fixtures").primary
	local more = require("./native_card_fixtures").more
	local hover = require("./native_card_fixtures").hover
	local case = Cases.bdd(it, "native_card::native Card::")

	case("moves the leading badge to the front of the caption when both badges do not fit, once", function()
		local caption = Compose.cell("Spd 82")
		local world = mount({
			image = "rbxassetid://1",
			title = "Comet",
			caption = caption,
			badges = { leading = { label = "Rare", status = "accent" }, trailing = { label = "Owned" } },
		})
		local layer = world.get("Badges", "Frame")
		local poke = world.engine.environment.poke
		poke(
			assert(world.get("Leading", "Frame", layer):FindFirstChildWhichIsA("GuiObject")),
			"AbsoluteSize",
			world.V2(80, 24)
		)
		poke(
			assert(world.get("Trailing", "Frame", layer):FindFirstChildWhichIsA("GuiObject")),
			"AbsoluteSize",
			world.V2(90, 24)
		)
		poke(layer, "AbsoluteSize", world.V2(300, 160))
		local label = world.get("Caption", "TextLabel")
		expect(label.Text):toBe("Spd 82")
		poke(layer, "AbsoluteSize", world.V2(180, 100))
		expect(label.Text):toBe("Rare · Spd 82")
		caption:set("Rare Spd 82")
		expect(label.Text):toBe("Rare Spd 82")
		local leadPill = assert(world.get("Leading", "Frame", layer):FindFirstChildWhichIsA("GuiObject"))
		local trailPill = assert(world.get("Trailing", "Frame", layer):FindFirstChildWhichIsA("GuiObject"))
		poke(trailPill, "AbsoluteSize", world.V2(200, 24))
		expect(trailPill.Visible):toBe(false)
		expect(leadPill.Visible):toBe(true)
		expect(label.Text):toBe("Owned · Rare Spd 82")
		world.stop()
	end)

	case("puts badges over the top corners of the art at theme spacing and follows their labels", function()
		local function shown(holder: Instance): string
			local words: { string } = {}
			for _, node in holder:GetDescendants() do
				if node:IsA("TextLabel") and (Nodes.as(node, "TextLabel")).Text ~= "" then
					table.insert(words, (Nodes.as(node, "TextLabel")).Text)
				end
			end
			return table.concat(words, ",")
		end
		local label = Compose.cell<<string?>>("Owned")
		local initialStatus: FixtureMediaTypes.Status = "success"
		local status = Compose.cell(initialStatus)
		local world = mount({
			image = "rbxassetid://1",
			title = "Course",
			badges = {
				leading = { label = "Rare", status = "accent" },
				trailing = { label = label, status = status, icon = "checkmark" },
			},
		})
		local layer = world.get("Badges", "Frame")
		expect(layer.Parent):toBe(world.get("Artwork", "ImageLabel"))
		expect(layer.Size):toBe(UDim2.fromScale(1, 1))
		expect(layer.ZIndex):toBe(2)
		local inset = assert(layer:FindFirstChildWhichIsA("UIPadding"))
		local gap = inset.PaddingTop.Offset
		expect(gap > 0):toBe(true)
		for _, side in { "Left", "Right", "Bottom" } do
			expect(Nodes.insets(inset)[side].Offset):toBe(gap)
		end
		local leading, trailing = world.get("Leading", "Frame", layer), world.get("Trailing", "Frame", layer)
		expect(leading.AnchorPoint):toBe(world.V2(0, 0))
		expect(leading.Position):toBe(UDim2.fromScale(0, 0))
		expect(trailing.AnchorPoint):toBe(world.V2(1, 0))
		expect(trailing.Position):toBe(UDim2.fromScale(1, 0))
		local poke = world.engine.environment.poke
		local leadPill = assert(leading:FindFirstChildWhichIsA("GuiObject"))
		local trailPill = assert(trailing:FindFirstChildWhichIsA("GuiObject"))
		poke(layer, "AbsoluteSize", world.V2(300, 160))
		poke(leadPill, "AbsoluteSize", world.V2(80, 24))
		poke(trailPill, "AbsoluteSize", world.V2(90, 24))
		local caption = world.get("Caption", "TextLabel")
		expect(leadPill.Visible):toBe(true)
		expect(caption.Visible):toBe(false)
		poke(layer, "AbsoluteSize", world.V2(180, 100))
		expect(leadPill.Visible):toBe(false)
		expect(caption.Visible):toBe(true)
		expect(caption.Text):toBe("Rare")
		poke(layer, "AbsoluteSize", world.V2(300, 160))
		expect(leadPill.Visible):toBe(true)
		expect(caption.Visible):toBe(false)
		expect((shown(leading))):toBe("Rare")
		expect((shown(trailing))):toBe("Owned")
		expect((assert(leading:FindFirstChildWhichIsA("GuiObject")):HasTag("facet-status-accent"))):toBe(true)
		expect((assert(leading:FindFirstChildWhichIsA("GuiObject")):HasTag("facet-badge-on-media"))):toBe(true)
		local pill = assert(trailing:FindFirstChildWhichIsA("GuiObject"))
		expect((pill:HasTag("facet-status-success"))):toBe(true)
		status:set("warning")
		expect((pill:HasTag("facet-status-warning"))):toBe(true)
		label:set(nil)
		expect((shown(trailing))):toBe("")
		expect((shown(leading))):toBe("Rare")
		label:set("Sold")
		expect((shown(trailing))):toBe("Sold")
		world.stop()
		local plain = mount({ image = "rbxassetid://1", title = "Course" })
		expect((plain.find("Badges"))):toBeNil()
		plain.stop()
		expect(function()
			mount({ title = "Coins", badges = { leading = { label = "New" } } })
		end):toThrow("badges need image, artwork or glyph")
		expect(function()
			mount({ image = "rbxassetid://1", title = "Coins", badges = { top = { label = "New" } } })
		end):toThrow("badges has the unknown field 'top'")
		expect(function()
			mount({ image = "rbxassetid://1", title = "Coins", badges = { leading = { text = "New" } } })
		end):toThrow("badges.leading has the unknown field 'text'")
		expect(function()
			mount({ image = "rbxassetid://1", title = "Coins", badges = { leading = { status = "accent" } } })
		end):toThrow("badges.leading needs a label, or an icon and a name")
		expect(function()
			mount({ image = "rbxassetid://1", title = "Coins", badges = { trailing = { icon = "checkmark" } } })
		end):toThrow("badges.trailing needs a label, or an icon and a name")
		local marked = mount({
			image = "rbxassetid://1",
			title = "Coins",
			badges = { trailing = { icon = "checkmark", name = "Verified" } },
		})
		local mark = assert(marked.get("Trailing", "Frame"):FindFirstChildWhichIsA("GuiObject"))
		expect(mark ~= nil and mark.Visible):toBe(true)
		marked.stop()
	end)

	case("paints a collection selection on the card's own plate, not on a plate under it", function()
		local selection = Compose.cell<<{ [string]: boolean }>>({ art = true })
		local world = worlds.new(function(UI)
			local spec: Facet.KeyedCollectionSpec<{ id: string }, string> = {
				Name = "Grid",
				from = { { id = "art" }, { id = "plain" } },
				key = "id",
				columns = 2,
				itemSize = 200,
				selection = selection,
				render = function(_current, _placement, key)
					return UI.Card {
						Name = "Card",
						image = if key:peek() == "art" then "rbxassetid://1" else nil,
						title = key,
					}
				end,
			}
			return UI.VirtualGrid(spec)
		end, { motionLevel = "none" })
		world.engine.environment.poke(world.get("Grid", "ScrollingFrame"), "AbsoluteWindowSize", world.V2(600, 400))
		local _, sheet = Nodes.mount(world.runtime, function()
			return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), {
				types = world.engine.types,
			})
		end, world.engine.new("Folder"), "StyleSheet")
		local function paint(node: Instance): unknown
			return styleRules.resolve(sheet, node, "BackgroundColor3")
		end
		local items = Nodes.as(world.get("Grid", "ScrollingFrame"):FindFirstChild("Items"), "Frame")
		local art: Frame = world.get("Card", "Frame", items:FindFirstChild("art"))
		local plain: Frame = world.get("Card", "Frame", items:FindFirstChild("plain"))
		for _, card in { art, plain } do
			local surface = card.Parent
			assert(surface and surface:IsA("Frame"))
			expect(surface.Name):toBe("Surface")
			expect((surface:HasTag("facet-tablerow"))):toBe(false)
			expect((surface:HasTag("facet-skinned"))):toBe(false)
			expect(surface.BackgroundTransparency):toBe(1)
			expect((card:FindFirstChild("Reveal"))):toBeNil()
		end
		local artSurface = art.Parent
		assert(artSurface and artSurface:IsA("Frame"))
		local artBody = Nodes.as(art:FindFirstChild("Body"), "Frame")
		assert(artBody)
		expect((artSurface:HasTag("facet-selected"))):toBe(true)
		local chosen = paint(artSurface)
		expect(chosen ~= nil):toBe(true)
		expect(paint(artBody)):toBe(chosen)
		expect(paint(plain) == chosen):toBe(false)
		selection:set({ plain = true })
		expect((artSurface:HasTag("facet-selected"))):toBe(false)
		expect(paint(plain)):toBe(chosen)
		expect(paint(artBody) == chosen):toBe(false)
		world.stop()
	end)

	case("keeps body, primary and More as sibling targets so one press runs one intent", function()
		local log: { string } = {}
		local world, root = mount(cardSpec(log))
		expect(world.get("Body", "TextButton").Parent):toBe(root)
		expect(
			assert(Nodes.as(fadeKit.layer(assert(Nodes.as(primary(world), "TextButton").Parent)), "Frame").Parent).Parent
		):toBe(root)
		expect((root:IsA("GuiButton"))):toBe(false)
		Nodes.fire(world.get("Body", "TextButton").Activated)
		expect((table.concat(log, ","))):toBe("body")
		hover(root, true)
		Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
		expect((table.concat(log, ","))):toBe("body,primary")
		Nodes.fire(Nodes.as(more(world), "TextButton").Activated)
		expect((attr(root, "MenuOpen"))):toBe(true)
		expect((table.concat(log, ","))):toBe("body,primary")
		world.stop()
	end)

	case("draws live artwork in the artwork frame and forwards the activating input to the body", function()
		local inputs: { InputObject | string } = {}
		local released = 0
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return UI.Card "C" {
				title = "Afterlight",
				artwork = function(): GuiObject
					Compose.cleanup(function()
						released += 1
					end)
					return Host.ViewportFrame { Name = "Preview" }
				end,
				onActivate = function(input: InputObject?)
					table.insert(inputs, if input then input else "none")
				end,
			}
		end, { motionLevel = "none" })
		local artwork = world.get("Artwork", "ImageLabel")
		local live = Nodes.as(artwork:FindFirstChild("Preview"), "ViewportFrame")
		expect(artwork.Image):toBe("")
		expect(live ~= nil):toBe(true)
		expect(live.Size):toBe(UDim2.fromScale(1, 1))
		world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(320, 260))
		expect(artwork.Size):toBe(UDim2.new(1, 0, 0, 100000))
		local press = { UserInputType = "MouseButton1" }
		Nodes.fire(world.get("Body", "TextButton").Activated, press)
		Nodes.fire(world.get("Body", "TextButton").Activated)
		expect(inputs[1]):toBe(press)
		expect(inputs[2]):toBe("none")
		expect((world.get("C", "Frame"):GetAttribute("FacetBody"))):toBe("button")
		world.stop()
		expect(released):toBe(1)
	end)

	case("lets its action row wrap so a narrow card keeps the primary label whole", function()
		local share: FixtureNavigationTypes.MenuCommand = {
			id = "share",
			label = "Share",
			onSelect = function() end,
		}
		local spec: FixtureContentProps.CardSpec = {
			title = "Coastal Circuit",
			primaryAction = { label = "Play", onActivate = function() end },
			menu = { items = { share } },
		}
		local world = worlds.new(function(UI: FacetControls)
			return UI.Card "C"(spec)
		end, { motionLevel = "none" })
		local primary = world.get("Primary", "TextButton")
		local row = assert(primary.Parent)
		local list = assert(row:FindFirstChildWhichIsA("UIListLayout"))
		expect(list ~= nil):toBe(true)
		expect(list.FillDirection):toBe(world.engine.types.Enum.FillDirection.Horizontal)
		expect(list.Wraps):toBe(true)
		world.stop()
	end)

	case("resolves artwork aspect in native layout before its first measured width", function()
		for _, ratio in { 16 / 9, 1, 2 } do
			local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Card "C" {
					title = "Afterlight",
					imageAspectRatio = ratio,
					artwork = function(): GuiObject
						return Host.ViewportFrame { Name = "Preview" }
					end,
				}
			end, { motionLevel = "none" })
			local artwork = world.get("Artwork", "ImageLabel")
			local inset = assert(world.get("Body", "Frame"):FindFirstChildWhichIsA("UIPadding"))
			local _, sheet = Nodes.mount(world.runtime, function()
				return Facet.themes.createStyleSheet(world.runtime, Facet.themes.neutralPackage(), {
					types = world.engine.types,
				})
			end, world.engine.new("Folder"), "StyleSheet")
			expect(world.get("Body", "Frame"):HasTag("facet-card-body")):toBe(true)
			expect(inset ~= nil):toBe(true)
			for _, side in { "Left", "Right", "Top", "Bottom" } do
				expect(Nodes.insets(inset)[side].Offset):toBe(0)
				expect(Nodes.insets(inset)[side].Scale):toBe(0)
				local styled = styleRules.resolve(sheet, inset, "Padding" .. side)
				assert(typeof(styled) == "UDim")
				expect(styled.Offset):toBe(0)
			end
			local constraint = assert(artwork:FindFirstChildWhichIsA("UIAspectRatioConstraint"))
			expect(constraint ~= nil):toBe(true)
			expect(constraint.AspectRatio):toBe(ratio)
			expect(constraint.DominantAxis):toBe(world.engine.types.Enum.DominantAxis.Width)
			expect(constraint.AspectType):toBe(world.engine.types.Enum.AspectType.FitWithinMaxSize)
			expect(artwork.Size.X.Scale):toBe(1)
			expect(artwork.Size.Y.Offset > 0):toBe(true)
			expect(world.get("Preview", "ViewportFrame").Size):toBe(UDim2.fromScale(1, 1))
			local authored = artwork.Size
			world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(340, 320))
			expect(artwork.Size):toBe(authored)
			world.engine.environment.poke(world.get("C", "Frame"), "AbsoluteSize", world.V2(321.25, 320))
			expect(artwork.Size):toBe(authored)
			expect(artwork:FindFirstChildWhichIsA("UIAspectRatioConstraint")):toBe(constraint)
			world.stop()
		end
	end)

	case("gives an informational body no activation target and keeps its actions at rest", function()
		local log: { string } = {}
		local spec = cardSpec(log)
		spec.onActivate = nil
		local world, root = mount(spec)
		expect((attr(root, "Body"))):toBe("informational")
		expect((world.get("Body", "Frame"):IsA("GuiButton"))):toBe(false)
		expect(world.get("Title", "TextLabel").Text):toBe("Nebula Racers")
		expect((attr(root, "Revealed"))):toBe(true)
		expect(Nodes.as(plate(world), "Frame").Interactable):toBe(true)
		world.gui.SelectedObject = primary(world)
		Nodes.fire(world.action("Activate").Pressed)
		expect((table.concat(log, ","))):toBe("primary")
		world.stop()
	end)

	case("keeps the semantics of disabled cards and busy actions", function()
		local log: { string } = {}
		local enabled = Compose.cell(false)
		local busy = Compose.cell(true)
		local spec = cardSpec(log)
		spec.enabled = enabled
		local action = assert(spec.primaryAction)
		spec.primaryAction = {
			label = action.label,
			icon = action.icon,
			onActivate = action.onActivate,
			enabled = action.enabled,
			busy = busy,
		}
		spec.menu = nil
		local world, _, controls = mount(spec)
		Nodes.fire(world.get("Body", "TextButton").Activated)
		expect(#log):toBe(0)
		expect((assert(controls.enterActions)())):toBe(false)
		enabled:set(true)
		expect((assert(controls.enterActions)())):toBe(false)
		busy:set(false)
		expect((assert(controls.enterActions)())):toBe(true)
		expect(world.gui.SelectedObject):toBe(primary(world))
		world.stop()
	end)

	case("leaves nothing behind when a callback removes its own card", function()
		local show = Compose.cell(true)
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Name = "Row",
				Compose.show(show, function()
					local spec = cardSpec({})
					spec.onActivate = function()
						show:set(false)
					end
					return UI.Card "C"(spec)
				end),
				UI.Button { Name = "Next", label = "Next" },
			}
		end)
		local body = world.get("Body", "TextButton")
		world.gui.SelectedObject = body
		Nodes.fire(body.Activated)
		expect((world.find("C"))):toBeNil()
		expect((world.find("CardCancel"))):toBeNil()
		world.stop()
	end)

	case("keeps hidden actions out of reach at rest and lets a selected body reveal them", function()
		local log: { string } = {}
		local world, root = mount(cardSpec(log))
		Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
		expect(#log):toBe(0)
		expect(Nodes.as(plate(world), "Frame").Interactable):toBe(false)
		world.gui.SelectedObject = world.get("Body", "TextButton")
		expect((attr(root, "FocusWithin"))):toBe(true)
		expect(Nodes.as(plate(world), "Frame").Interactable):toBe(true)
		Nodes.fire(Nodes.as(primary(world), "TextButton").Activated)
		expect((table.concat(log, ","))):toBe("primary")
		world.stop()
	end)

	case("reveals on focus within, keeps it when the pointer leaves and ends it when focus leaves", function()
		local world, root = mount(cardSpec({}))
		hover(root, true)
		world.gui.SelectedObject = world.get("Body", "TextButton")
		hover(root, false)
		expect((attr(root, "Revealed"))):toBe(true)
		world.gui.SelectedObject = primary(world)
		expect((attr(root, "Revealed"))):toBe(true)
		world.gui.SelectedObject = world.get("Next", "TextButton")
		expect((attr(root, "Revealed"))):toBe(false)
		world.stop()
	end)

	case("holds the reveal while its menu is open and releases it when the menu closes", function()
		local world, root = mount(cardSpec({}))
		hover(root, true)
		Nodes.fire(Nodes.as(more(world), "TextButton").Activated)
		hover(root, false)
		expect((attr(root, "MenuOpen"))):toBe(true)
		expect((attr(root, "Revealed"))):toBe(true)
		Nodes.fire(world.action("ModalBack").Pressed)
		expect((attr(root, "MenuOpen"))):toBe(false)
		expect((attr(root, "Revealed"))):toBe(false)
		world.stop()
	end)

	case("keeps the reveal while a press is held on an action after the pointer leaves", function()
		local world, root = mount(cardSpec({}))
		hover(root, true)
		world.engine.environment.poke(primary(world), "GuiState", world.engine.types.Enum.GuiState.Press)
		hover(root, false)
		expect((attr(root, "Pressing"))):toBe(true)
		expect((attr(root, "Revealed"))):toBe(true)
		world.engine.environment.poke(primary(world), "GuiState", world.engine.types.Enum.GuiState.Idle)
		expect((attr(root, "Revealed"))):toBe(false)
		world.stop()
		local held, heldRoot = mount(cardSpec({}))
		local Enum = held.engine.types.Enum
		local button = Nodes.as(primary(held), "TextButton")
		hover(heldRoot, true)
		Nodes.fire(button.InputBegan, { UserInputType = Enum.UserInputType.MouseButton1 })
		held.engine.environment.poke(button, "GuiState", Enum.GuiState.Press)
		hover(heldRoot, false)
		held.engine.environment.poke(button, "GuiState", Enum.GuiState.Idle)
		expect((attr(heldRoot, "Revealed"))):toBe(true)
		Nodes.fire(button.InputEnded, { UserInputType = Enum.UserInputType.MouseButton1 })
		expect((attr(heldRoot, "Revealed"))):toBe(false)
		held.stop()
	end)
end
