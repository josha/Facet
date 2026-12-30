--!strict
local typed = require("./lib/typed")
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local it, expect = test.it, test.expect
	type Tab = typeof(require("@repo/tools/typecheck/aliases").Tab)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	local FixtureThemeTypes = require("../src/ui/theme_types")
	local Navigation = require("../src/ui/navigation_types")
	local NavigationProps = require("../src/ui/navigation_props")
	local fadeKit = require("./lib/fade")
	local Compose = require("../src/vendor/compose/src/core")
	local StandardIcons = require("../examples/standard_icons")
	local find = require("./native_navigation_fixtures").find
	local setup = require("./native_navigation_fixtures").setup
	local case = Cases.bdd(it, "native_navigation::native navigation controls::")

	case("renders disclosure appearances and collapsible summaries with native assets and close policy", function()
		local expanded, image = Compose.cell(false), Compose.cell("rbxassetid://1")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				UI.DisclosureGroup "Disclosure" {
					label = "Details",
					appearance = "divided",
					chevronPosition = "leading",
					expanded = Compose.cell(true),
					content = function(): Instance
						return UI.Text { text = "Details" }
					end,
				},
				UI.CollapsibleView "Summary" {
					label = "Summary",
					image = image,
					expanded = expanded,
					dismissButton = false,
					content = function(): Instance
						return UI.Button "DetailsAction" { label = "Details" }
					end,
				},
			}
		end)
		expect(find(find(world.screen, "Disclosure"), "LeadingIcon") ~= nil):toBe(true)
		expect(find(find(world.screen, "Disclosure"), "Divider") ~= nil):toBe(true)
		local summary = Nodes.as(find(world.screen, "Summary"), "TextButton")
		image:set("rbxassetid://2")
		expect(Nodes.as(find(summary, "Image"), "ImageLabel").Image):toBe("rbxassetid://2")
		Nodes.fire(summary.Activated)
		expect((find(world.screen, "Close"))):toBe(nil)
		world.engine.environment.poke(world.input, "PreferredInput", world.engine.types.Enum.PreferredInput.Gamepad)
		expect(find(world.screen, "Close") ~= nil):toBe(true)
		Nodes.fire(Nodes.as(find(world.screen, "Close"), "TextButton").Activated)
		expect((expanded:peek())):toBe(false)
		expect((find(world.screen, "DetailsAction"))):toBe(nil)
		expect((find(world.screen, "Summary"))):toBe(summary)
		world.stop()
	end)

	case("renders sidebar sections and collapsed tab destinations through the shared menu", function()
		local selected = Compose.cell("a")
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local sidebarTabs: { Tab } = {
				{
					id = "a",
					section = "s",
					content = function(): Instance
						return Host.Frame {}
					end,
				},
				{
					id = "b",
					section = "s",
					content = function(): Instance
						return Host.Frame {}
					end,
				},
			}
			local collapsedTabs: { Tab } = {
				{
					id = "a",
					label = "Alpha",
					content = function(): Instance
						return Host.Frame {}
					end,
				},
				{
					id = "b",
					label = "Beta",
					content = function(): Instance
						return Host.Frame {}
					end,
				},
			}
			return Host.Frame {
				UI.TabView "Sidebar" {
					selection = selected,
					placement = "sidebar",
					sections = { { id = "s", label = "Section" } },
					tabs = sidebarTabs,
				},
				UI.TabView "Collapsed" {
					selection = selected,
					style = "collapsible",
					tabs = collapsedTabs,
				},
			}
		end)
		expect(Nodes.as(find(find(world.screen, "Sidebar"), "Section"), "TextLabel").Text):toBe("Section")
		local collapsed = Nodes.as(find(world.screen, "Collapsed"), "Frame")
		expect(Nodes.as(find(collapsed, "Tabs"), "ScrollingFrame").Visible):toBe(false)
		Nodes.fire(Nodes.as(find(find(collapsed, "TabsMenu"), "Trigger"), "TextButton").Activated)
		Nodes.fire(Nodes.as(find(find(world.screen, "MenuPanel"), "b"), "TextButton").Activated)
		expect((selected:peek())):toBe("b")
		expect(Nodes.as(find(find(collapsed, "TabsMenu"), "Trigger"), "TextButton").Text):toBe("Beta")
		world.stop()
	end)

	case("closes menu and picker presentations when native ancestors become unavailable", function()
		local selected, opened = Compose.cell("a"), Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local pickerProps1: NavigationProps.SinglePickerSpec<string> = {
				selected = selected,
				style = "menu",
				isPresented = opened,
				options = {
					typed<<Navigation.PickerOption<string>>>({ value = "a", label = "Alpha" }),
					typed<<Navigation.PickerOption<string>>>({ value = "b", label = "Beta" }),
				},
			}
			return Host.Frame "Surface" {
				UI.Picker(pickerProps1),
			}
		end)
		opened:set(true)
		local row = Nodes.as(find(find(world.screen, "MenuPanel"), "b"), "TextButton")
		Nodes.as(find(world.screen, "Surface"), "Frame").Interactable = false
		expect((opened:peek())):toBe(false)
		expect((find(world.screen, "MenuPanel"))):toBe(nil)
		Nodes.fire(row.Activated)
		expect((selected:peek())):toBe("a")
		Nodes.as(find(world.screen, "Surface"), "Frame").Interactable = true
		Nodes.fire(Nodes.as(find(world.screen, "Trigger"), "TextButton").Activated)
		expect((opened:peek())):toBe(true)
		world.stop()
	end)

	case("keeps panel art outside native layout and exposes alert artwork", function()
		local package = StandardIcons.apply(require("../src/ui/themes")(Compose).neutralPackage())
		assert(package.assets).panel = { content = "rbxassetid://42" }
		assert(package.chrome).panel = {
			kind = "layered",
			layers = { typed<<FixtureThemeTypes.SkinLayer>>({ kind = "fill", asset = "panel" }) },
		}
		local alert, sheet = Compose.cell(true), Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> =
				{ isPresented = alert, severity = "critical", title = "Danger" }
			return Host.Frame {
				UI.Alert(alertProps1),
				UI.Sheet {
					isPresented = sheet,
					detent = Compose.cell("medium"),
					content = function(): Instance
						return Host.Frame {}
					end,
				},
			}
		end, { theme = package })
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		expect(panel.BackgroundTransparency):toBe(0)
		expect((panel:HasTag("facet-panel"))):toBe(true)
		expect(Nodes.as(find(panel, "AlertIcon"), "ImageLabel").Image ~= ""):toBe(true)
		local alertArt = Nodes.as(find(panel, "panel1"), "ImageLabel")
		expect(alertArt.Image):toBe("rbxassetid://42")
		alert:set(false)
		sheet:set(true)
		world.settle()
		panel = Nodes.as(find(world.screen, "SheetPanel"), "Frame")
		expect(panel.BackgroundTransparency):toBe(0)
		expect((not world.engine.environment.isAlive(alertArt))):toBe(true)
		local skin, boundary = Nodes.as(find(panel, "Skin"), "Frame"), Nodes.as(find(panel, "SkinBoundary"), "Frame")
		local bounds, art = Nodes.as(skin.Parent, "Frame"), Nodes.as(find(skin, "panel1"), "ImageLabel")
		expect(art.Image):toBe("rbxassetid://42")
		expect(panel:FindFirstChildWhichIsA("UIGridStyleLayout")):toBeNil()
		expect(boundary.Parent):toBe(assert(panel:FindFirstChild("Fade")))
		expect(bounds.Parent):toBe(boundary)
		expect(boundary.AutomaticSize):toBe(world.engine.types.Enum.AutomaticSize.None)
		expect(boundary.Size.X.Offset):toBe(1)
		expect(boundary.Size.Y.Offset):toBe(1)
		expect(boundary.Position.X.Scale):toBe(1)
		expect(boundary.Position.Y.Scale):toBe(1)
		expect(bounds.AnchorPoint):toBe(world.engine.types.Vector2.new(1, 1))
		world.engine.environment.poke(panel, "AbsoluteSize", world.engine.types.Vector2.new(360, 240))
		world.engine.environment.poke(boundary, "AbsoluteSize", world.engine.types.Vector2.new(2, 2))
		expect(bounds.Size.X.Offset):toBe(180)
		expect(bounds.Size.Y.Offset):toBe(120)
		world.engine.environment.poke(panel, "AbsoluteSize", world.engine.types.Vector2.new(200, 120))
		expect(bounds.Size.X.Offset):toBe(100)
		expect(bounds.Size.Y.Offset):toBe(60)
		world.stop()
		expect((not world.engine.environment.isAlive(art))):toBe(true)
		expect((not world.engine.environment.isAlive(boundary))):toBe(true)
	end)

	case("animates alerts from native sources and reclaims interrupted Compose presence", function()
		local shown = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local source = UI.Button "Source" { label = "Open" }
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = shown,
				title = "Detail",
				transition = { source = Nodes.as(source, "GuiObject"), seconds = 0.2 },
			}
			return Host.Frame {
				source,
				UI.Alert(alertProps1),
			}
		end)
		local source = Nodes.as(find(world.screen, "Source"), "TextButton")
		world.engine.environment.poke(source, "AbsolutePosition", world.engine.types.Vector2.new(20, 30))
		world.engine.environment.poke(source, "AbsoluteSize", world.engine.types.Vector2.new(100, 60))
		shown:set(true)
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		expect(panel.Position.X.Offset):toBe(70)
		expect(panel.Position.Y.Offset):toBe(60)
		expect((fadeKit.of(panel))):toBe(1)
		world.engine.environment.poke(
			assert(find(world.screen, "AlertModal")),
			"AbsoluteSize",
			world.engine.types.Vector2.new(800, 600)
		)
		world.engine.heartbeat:Fire(0.2)
		expect(panel.Position.X.Offset):toBe(400)
		expect((find(panel, "PresentationScale"))):toBeNil()
		shown:set(false)
		world.engine.heartbeat:Fire(0.1)
		expect((find(world.screen, "AlertPanel"))):toBe(panel)
		shown:set(true)
		expect((find(world.screen, "AlertPanel"))):toBe(panel)
		world.engine.heartbeat:Fire(0.2)
		expect((fadeKit.of(panel))):toBe(0)
		shown:set(false)
		world.engine.heartbeat:Fire(0.2)
		expect((find(world.screen, "AlertPanel"))):toBe(nil)
		world.stop()
	end)

	case("keeps a full-screen alert layout inside the theme's panel insets", function()
		local shown = Compose.cell(false)
		local themes = require("../src/ui/themes")(Compose)
		local package = themes.neutralPackage()
		package.chrome =
			{ panel = { kind = "native", contentInsets = { left = 14, right = 14, top = 14, bottom = 14 } } }
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = shown,
				title = "Detail",
				surface = "fullScreen",
			}
			return Host.Frame {
				UI.Alert(alertProps1),
			}
		end, { theme = assert((themes.define(package))) })
		local V2 = world.engine.types.Vector2
		shown:set(true)
		local modal = Nodes.as(find(world.screen, "AlertModal"), "Frame")
		world.engine.environment.poke(modal, "AbsoluteSize", V2.new(800, 600))
		expect(Nodes.as(find(world.screen, "AlertLayout"), "Frame").Size):toBe(
			world.engine.types.UDim2.fromOffset(800 - 28, 600 - 28)
		)
		world.stop()
	end)

	case("expands a source rectangle into full screen and reverses the same Compose-owned snapshot", function()
		local shown = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost, engine)
			local camera = Host.Camera "PreviewCamera" {}
			local externalCamera = Host.Camera "ExternalCamera" {}
			local source = Host.Frame "Card" {
				Host.UICorner { CornerRadius = engine.types.UDim.new(0, 12) },
				Host.ViewportFrame "Scene" {
					CurrentCamera = Compose.static(camera),
					Host.Camera "PreviewCamera" { Archivable = false },
					camera,
					Host.WorldModel "World" {},
				},
				Host.ViewportFrame "OtherScene" { CurrentCamera = Compose.static(externalCamera) },
				UI.Button "Open" { label = "Open" },
				Host.UIDragDetector "CardDrag" {},
			}
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = shown,
				title = "Detail",
				surface = "fullScreen",
				transition = { source = Nodes.as(source, "GuiObject"), seconds = 0.4 },
			}
			return Host.Frame {
				source,
				externalCamera,
				UI.Alert(alertProps1),
			}
		end)
		local V2 = world.engine.types.Vector2
		local source = Nodes.as(find(world.screen, "Card"), "Frame")
		local originalParent = source.Parent
		world.engine.environment.poke(source, "AbsolutePosition", V2.new(20, 30))
		world.engine.environment.poke(source, "AbsoluteSize", V2.new(120, 80))
		shown:set(true)
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		local modal = Nodes.as(find(world.screen, "AlertModal"), "Frame")
		do
			for _, d in world.screen:GetDescendants() do
				if d:GetAttribute("FacetError") then
					error(d:GetAttribute("FacetError"))
				end
			end
		end
		world.engine.environment.poke(modal, "AbsolutePosition", V2.new(10, 10))
		world.engine.environment.poke(modal, "AbsoluteSize", V2.new(800, 600))
		expect(panel:HasTag("facet-pane")):toBe(true)
		expect(panel:HasTag("facet-panel")):toBe(false)
		local snapshot = Nodes.as(find(panel, "SourceSnapshot"), "Frame")
		expect(snapshot ~= nil):toBe(true)
		expect(snapshot == source):toBe(false)
		expect(snapshot.Interactable):toBe(false)
		expect(Nodes.as(find(snapshot, "Open"), "TextButton").Selectable):toBe(false)
		expect(Nodes.as(find(snapshot, "CardDrag"), "UIDragDetector").Enabled):toBe(false)
		expect(Nodes.as(find(snapshot, "Scene"), "ViewportFrame").CurrentCamera):toBe(find(snapshot, "PreviewCamera"))
		expect(
			Nodes.as(find(snapshot, "Scene"), "ViewportFrame").CurrentCamera
				== Nodes.as(find(source, "Scene"), "ViewportFrame").CurrentCamera
		):toBe(false)
		expect(Nodes.as(find(snapshot, "OtherScene"), "ViewportFrame").CurrentCamera):toBe(
			find(world.screen, "ExternalCamera")
		)
		expect((find(snapshot, "ExternalCamera"))):toBe(nil)
		expect(panel.Size.X.Offset):toBe(120)
		expect(panel.Size.Y.Offset):toBe(80)
		expect(panel.Position.X.Offset):toBe(10)
		expect(panel.Position.Y.Offset):toBe(20)
		expect((fadeKit.of(panel))):toBe(0)
		expect(panel.ClipsDescendants):toBe(true)
		expect(Nodes.as(find(panel, "AlertLayout"), "Frame").ClassName):toBe("Frame")
		expect(Nodes.as(find(panel, "AlertLayout"), "Frame").Size):toBe(world.engine.types.UDim2.fromOffset(800, 600))
		expect(snapshot.Size):toBe(world.engine.types.UDim2.fromOffset(120, 80))
		expect((fadeKit.of(Nodes.as(find(panel, "SourcePreview"), "Frame")))):toBe(0)
		world.engine.heartbeat:Fire(0.1)
		local width, height = panel.Size.X.Offset, panel.Size.Y.Offset
		expect(width > 120 and width < 800):toBe(true)
		expect(height > 80 and height < 600):toBe(true)
		expect(math.abs((width - 120) / 680 - (height - 80) / 520) < 0.0001):toBe(true)
		expect(Nodes.as(find(panel, "AlertLayout"), "Frame").Size):toBe(world.engine.types.UDim2.fromOffset(800, 600))
		expect(Nodes.as(find(panel, "AlertLayout"), "Frame").ClassName):toBe("Frame")
		expect(snapshot.Size):toBe(world.engine.types.UDim2.fromOffset(120, 80))
		shown:set(false)
		expect(panel.Size.X.Offset):toBe(width)
		world.engine.heartbeat:Fire(0.05)
		expect(panel.Size.X.Offset < width):toBe(true)
		local returningWidth = panel.Size.X.Offset
		shown:set(true)
		expect((find(world.screen, "AlertPanel"))):toBe(panel)
		expect(panel.Size.X.Offset):toBe(returningWidth)
		world.engine.heartbeat:Fire(0.4)
		expect(panel.Position.X.Offset):toBe(0)
		expect(panel.Position.Y.Offset):toBe(0)
		expect(panel.Size.X.Offset):toBe(800)
		expect(panel.Size.Y.Offset):toBe(600)
		expect(Nodes.as(find(panel, "SourcePreview"), "Frame").Visible):toBe(false)
		expect(source.Parent):toBe(originalParent)
		shown:set(false)
		world.engine.heartbeat:Fire(0.4)
		expect((not world.engine.environment.isAlive(snapshot))):toBe(true)
		expect((find(world.screen, "AlertPanel"))):toBe(nil)
		expect(source.Parent):toBe(originalParent)
		expect((not world.engine.environment.isAlive(source))):toBe(false)
		expect(Nodes.as(find(source, "Scene"), "ViewportFrame").CurrentCamera.Parent):toBe(find(source, "Scene"))
		expect((not world.engine.environment.isAlive(assert(find(world.screen, "ExternalCamera"))))):toBe(false)
		world.stop()
	end)

	case("starts source expansion after the native overlay becomes visible", function()
		local shown = Compose.cell(false)
		local world = setup(function(UI: FacetControls, Host: RobloxHost)
			local source = Host.Frame "Card" {}
			local alertProps1: NavigationProps.AlertSpec<unknown> = {
				isPresented = shown,
				surface = "fullScreen",
				transition = { source = Nodes.as(source, "GuiObject"), seconds = 0.4 },
			}
			return Host.Frame {
				source,
				UI.Alert(alertProps1),
			}
		end, { preRender = true })
		local V2 = world.engine.types.Vector2
		local source = Nodes.as(find(world.screen, "Card"), "Frame")
		world.engine.environment.poke(source, "AbsoluteSize", V2.new(120, 80))
		shown:set(true)
		local panel = Nodes.as(find(world.screen, "AlertPanel"), "Frame")
		local modal = Nodes.as(find(world.screen, "AlertModal"), "Frame")
		local wrapper = Nodes.as(find(world.screen, "OverlayArrival"), "Frame")
		world.engine.environment.poke(modal, "AbsoluteSize", V2.new(800, 600))
		local release = require("../src/ui/text_measure").hold(assert(find(panel, "OK")))
		for _ = 1, 8 do
			world.engine.heartbeat:Fire(0.1)
		end
		expect(fadeKit.of(wrapper)):toBe(1)
		release()
		for _, node in world.screen:GetDescendants() do
			if node:IsA("TextLabel") or Nodes.as(node, "Instance"):IsA("TextButton") then
				world.engine.environment.poke(node, "TextBounds", V2.new(40, 20))
			end
		end
		for _ = 1, 20 do
			if fadeKit.of(wrapper) == 0 then
				break
			end
			world.engine.heartbeat:Fire(1 / 60)
		end
		expect(fadeKit.of(wrapper)):toBe(0)
		expect(panel.Size.X.Offset < 800):toBe(true)
		local width = panel.Size.X.Offset
		world.engine.heartbeat:Fire(0.1)
		expect(panel.Size.X.Offset > width and panel.Size.X.Offset < 800):toBe(true)
		world.engine.heartbeat:Fire(0.4)
		expect(panel.Size.X.Offset):toBe(800)
		shown:set(false)
		world.engine.heartbeat:Fire(0.1)
		expect(panel.Size.X.Offset < 800 and panel.Size.X.Offset > 120):toBe(true)
		world.engine.heartbeat:Fire(0.4)
		expect(find(world.screen, "AlertPanel")):toBe(nil)
		world.stop()
		expect(world.engine.census().connections):toBe(0)
	end)
end
