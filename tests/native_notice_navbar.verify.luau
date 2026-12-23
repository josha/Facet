--!strict
local Nodes = require("./lib/nodes")
local Nodes = require("./lib/nodes")
local FixtureRoblox = require("@verify/src/roblox")
local Verify = require("@verify/src/core")
local Bdd = require("@verify/src/bdd")

return function(verifyHarness: Verify.Harness)
	local test = Bdd.create(verifyHarness)
	local describe, it, expect = test.describe, test.it, test.expect
	type OverlayAction = typeof(require("@repo/tools/typecheck/aliases").OverlayAction)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Compose = require("../src/vendor/compose/src/core")
	local Facet = require("../src")
	local Types = require("../src/ui/types")
	local engineLib = require("./lib/native_engine")
	local overlay = require("./lib/overlay_world")
	local reservations = require("../src/ui/reservations")
	local Vector2 = require("./lib/native_engine").types.Vector2

	local function mount(
		build: (FacetControls, RobloxHost) -> Compose.Child,
		options: Types.Config?,
		setup: overlay.Setup?
	)
		return overlay.new(function(UI: FacetControls, Host: RobloxHost, engine, gui)
			return Host.Frame { Name = "Page", build(UI, Host) }
		end, options, setup)
	end

	describe("native NavBar overflow", function()
		it("publishes a deferred affixed reservation on the configured native frame", {
			id = "native_notice_navbar::native NavBar overflow::publishes a deferred affixed reservation on the configured native frame",
			run = function()
				local engine = engineLib.new()
				local frameEngine = engineLib.new()
				local frames = frameEngine.heartbeat
				local host = Facet.Roblox.createHost(engine)
				local observation = assert(host.observation)
				local observe = observation.observeProperty
				observation.observeProperty = function(node, property, listener)
					return observe(node, property, function()
						if property ~= "AbsoluteSize" or (node :: Instance).Name ~= "Banner" then
							listener()
						end
					end)
				end
				local runtime: ComposeRuntime = Compose.createRuntime(host)
				local UI = Facet.controls(runtime, {
					types = engine.types,
					services = { RunService = ({ Heartbeat = frames } :: unknown) :: RunService },
				})
				local screen = engine.new("ScreenGui")
				local stop, node = Nodes.mount(runtime, function()
					return UI.Notice "Banner" { placement = "affixed", message = "Saved" }
				end, screen, "Frame")
				local banner = (node :: unknown) :: { AbsoluteSize: Vector2 }
				engine.environment.poke(FixtureRoblox.assertInstance(banner), "AbsoluteSize", Vector2.new(800, 96))
				expect(screen:GetAttribute("FacetInsetTop")):toBe(0)
				frames:Fire(1 / 60)
				expect(screen:GetAttribute("FacetInsetTop")):toBe(96)
				stop()
				runtime:dispose()
				expect(frameEngine.census().connections):toBe(0)
			end,
		})
		it("keeps the trailing button inside a scaled navigation bar", {
			id = "native_notice_navbar::native NavBar overflow::scaled trailing button",
			run = function()
				local w = mount(function(UI: FacetControls)
					return UI.NavBar "Header" {
						title = "Inbox",
						padding = 0,
						trailing = UI.Button "Chat" { name = "Chat", icon = "chat" },
					}
				end)
				local header, trailing = w.get("Header", "Frame"), w.get("Trailing", "ScrollingFrame")
				local layout = assert(trailing:FindFirstChildWhichIsA("UIListLayout"))
				for _, scale in { 0.5, 1, 1.25 } do
					for _, node in header:GetDescendants() do
						if node.Name == "LayoutUnit" then
							local excluded = assert(node.Parent):FindFirstChildWhichIsA("UIListLayout") ~= nil
							local factor = if excluded then 0 else scale
							w.engine.environment.poke(node, "AbsoluteSize", Vector2.new(100, 1) * factor)
						end
					end
					w.engine.environment.poke(header, "AbsoluteSize", Vector2.new(372, 60) * scale)
					w.engine.environment.poke(layout, "AbsoluteContentSize", Vector2.new(44, 60) * scale)
					expect(trailing.Size.X.Offset):toBe(44)
					expect(trailing.Size.Y.Offset):toBe(60)
					expect(Nodes.as(trailing:FindFirstChild("ViewportBounds"), "UISizeConstraint").MaxSize.X):toBe(372)
				end
				w.stop()
			end,
		})
		it("sizes the wrapped filter viewport from its native list instead of the automatic canvas", {
			id = "native_notice_navbar::native NavBar overflow::sizes the wrapped filter viewport from its native list instead of the automatic canvas",
			run = function()
				for _, width in { 320, 360, 375, 389, 390, 430 } do
					local w = mount(function(UI: FacetControls)
						return UI.NavBar "Header" {
							padding = 8,
							center = UI.TextInput "Search" { value = Compose.cell("Coastal") },
							trailing = UI.Button "Filter" { label = "Filter", icon = "menu" },
						}
					end)
					local header, trailing = w.get("Header", "Frame"), w.get("Trailing", "ScrollingFrame")
					local layout = assert(trailing:FindFirstChildWhichIsA("UIListLayout"))
					local padding = assert(header:FindFirstChildWhichIsA("UIPadding")).PaddingRight.Offset
					for _, offered in { 1280, width, 1280, width } do
						w.engine.environment.poke(header, "AbsoluteSize", Vector2.new(offered - 38, 116))
						w.engine.environment.poke(trailing, "AbsoluteSize", Vector2.new(4, 48))
						w.engine.environment.poke(trailing, "AbsoluteCanvasSize", Vector2.new(87, 44))
						w.engine.environment.poke(layout, "AbsoluteContentSize", Vector2.new(83, 44))
						expect(trailing.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
						expect(trailing.Size.X.Scale):toBe(0)
						expect(trailing.Size.X.Offset):toBe(83)
						expect(trailing.Size.Y.Offset):toBe(44)
						local bounds = Nodes.as(trailing:FindFirstChild("ViewportBounds"), "UISizeConstraint").MaxSize.X
						expect(bounds):toBe(offered - 38 - 2 * padding)
						local right = 16 + offered - 38 - padding
						local left = right - math.min(trailing.Size.X.Offset, bounds)
						expect(left >= 16 and left + 83 <= offered):toBe(true)
					end
					w.stop()
				end
			end,
		})

		it("keeps the leading action inside a bounded scrolling row at phone widths", {
			id = "native_notice_navbar::native NavBar overflow::keeps the leading action inside a bounded scrolling row at phone widths",
			run = function()
				for _, width in { 320, 360, 375, 389, 430 } do
					local w = mount(function(UI: FacetControls)
						return UI.NavBar "Header" {
							title = "Discover",
							trailing = UI.HStack {
								UI.Button { label = "Spatial mode" },
								UI.Button { label = "Light mode" },
								UI.Button { label = "About" },
							},
						}
					end)
					local header, trailing = w.get("Header", "Frame"), w.get("Trailing", "ScrollingFrame")
					w.engine.environment.poke(header, "AbsoluteSize", Vector2.new(width - 32, 80))
					expect(trailing:IsA("ScrollingFrame")):toBe(true)
					local content = assert(trailing:FindFirstChildWhichIsA("UIListLayout"))
					w.engine.environment.poke(content, "AbsoluteContentSize", Vector2.new(720, 36))
					expect(trailing.Size.Y.Offset):toBe(36 + trailing.ScrollBarThickness)
					expect(trailing.ScrollBarThickness):toBe(0)

					expect(Nodes.as(trailing:FindFirstChild("ViewportBounds"), "UISizeConstraint").MaxSize.X):toBe(
						width - 32
					)
					expect(trailing.CanvasPosition.X):toBe(0)
					expect(assert(trailing:FindFirstChildWhichIsA("UIListLayout")).HorizontalAlignment):toBe(
						w.engine.types.Enum.HorizontalAlignment.Left
					)
					w.stop()
				end
			end,
		})
	end)

	describe("native Notice: inline copy, accessories and close", function()
		it("keeps native automatic message height with a text measurement service", function()
			local engine = engineLib.new()
			local runtime = Facet.Roblox.createRuntime(engine)
			local height = 16 + 2 / 3
			local service = {
				GetTextBoundsAsync = function(_self: unknown, params: GetTextBoundsParams): Vector2
					return engine.types.Vector2.new(80, if params.Width > 0 then height else params.Size)
				end,
			}
			local UI = Facet.controls(runtime, {
				types = engine.types,
				services = { TextService = (service :: unknown) :: TextService },
			})
			local content = Compose.cell("Saved")
			local stop, node = Nodes.mount(runtime, function()
				return UI.Notice { message = content }
			end, engine.new("ScreenGui"), "Frame")
			local message = Nodes.as(Nodes.find(node, "Message"), "TextLabel")
			for _, width in { 200, 953 + 1 / 3, 100 } do
				engine.environment.poke(message, "AbsoluteSize", Vector2.new(width, 16))
				content:set(`Saved at {width}`)
				local floor = Nodes.as(message:FindFirstChild("TextBoundsFloor"), "UISizeConstraint")
				expect(message.AutomaticSize):toBe(engine.types.Enum.AutomaticSize.Y)
				expect(message.Size.Y.Offset):toBe(0)
				expect(message.TextWrapped):toBe(true)
				expect(floor.MinSize.Y):toBe(Vector2.new(0, height).Y)
				height += 16
			end
			stop()
			runtime:dispose()
			expect(engine.census().connections):toBe(0)
		end)
		it("paints the severity icon, title and message, and the close reports the press only", {
			id = "native_notice_navbar::native Notice: inline copy, accessories and close::paints the severity icon, title and message, and the close reports the press only",
			run = function()
				local closes = 0
				local w = mount(function(UI: FacetControls)
					return UI.Notice "Connection" {
						severity = "warning" :: "warning",
						title = "Connection",
						message = "Connection interrupted",
						onDismiss = function()
							closes += 1
						end,
					}
				end)
				local notice = w.get("Connection", "Frame")
				expect(Nodes.as(Nodes.find(notice, "Title"), "TextLabel").Text):toBe("Connection")
				expect(Nodes.as(Nodes.find(notice, "Message"), "TextLabel").Text):toBe("Connection interrupted")
				local icon = Nodes.as(Nodes.find(notice, "Icon"), "ImageLabel")
				expect((icon:HasTag("facet-icon-warning"))):toBe(true)
				expect((notice:HasTag("facet-panel"))):toBe(true)
				Nodes.fire(Nodes.as(Nodes.find(notice, "Close"), "TextButton").Activated)
				expect(closes):toBe(1)
				expect((w.find("Connection"))):toBe(notice)
				w.stop()
			end,
		})

		it("the link and actions sit beside the copy when there is room and move below it when there is not", {
			id = "native_notice_navbar::native Notice: inline copy, accessories and close::the link and actions sit beside the copy when there is room and move below it when there is not",
			run = function()
				local pressed: { string } = {}
				local w = mount(function(UI: FacetControls)
					local actions: { OverlayAction } = {
						{
							id = "Retry",
							label = "Retry",
							role = "default",
							onActivate = function()
								table.insert(pressed, "Retry")
							end,
						},
					}
					return UI.Notice "Sync" {
						message = "Your changes are not synced",
						link = {
							label = "Details",
							onActivate = function()
								table.insert(pressed, "Details")
							end,
						},
						actions = actions,
					}
				end)
				local notice = w.get("Sync", "Frame")
				local layout =
					assert(Nodes.as(Nodes.find(notice, "Body"), "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				w.engine.environment.poke(
					Nodes.as(Nodes.find(notice, "MessageMeasure"), "TextLabel"),
					"TextBounds",
					Vector2.new(220, 18)
				)
				w.engine.environment.poke(
					Nodes.as(Nodes.find(notice, "Accessories"), "Frame"),
					"AbsoluteSize",
					Vector2.new(160, 44)
				)
				w.engine.environment.poke(notice, "AbsoluteSize", Vector2.new(800, 60))
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				expect(
					assert(Nodes.as(Nodes.find(notice, "Copy"), "Frame"):FindFirstChildWhichIsA("UIFlexItem")).FlexMode
				):toBe(w.Enum.UIFlexMode.Fill)
				expect((notice:GetAttribute("NoticeAccessories"))):toBe("beside")
				w.engine.environment.poke(notice, "AbsoluteSize", Vector2.new(390, 110))
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				expect(
					assert(Nodes.as(Nodes.find(notice, "Copy"), "Frame"):FindFirstChildWhichIsA("UIFlexItem")).FlexMode
				):toBe(w.Enum.UIFlexMode.None)
				expect((notice:GetAttribute("NoticeAccessories"))):toBe("below")
				Nodes.fire(Nodes.as(Nodes.find(notice, "Retry"), "TextButton").Activated)
				Nodes.fire(Nodes.as(Nodes.find(notice, "Link"), "TextButton").Activated)
				expect((table.concat(pressed, ","))):toBe("Retry,Details")
				expect((w.find("Sync"))):toBe(notice)
				expect(notice.Parent ~= nil):toBe(true)
				w.stop()
			end,
		})

		it("arrival never moves focus, and every control is a pad stop in the page's own order", {
			id = "native_notice_navbar::native Notice: inline copy, accessories and close::arrival never moves focus, and every control is a pad stop in the page's own order",
			run = function()
				local shown = Compose.cell(false)
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						UI.Button "Before" { label = "Before" },
						Compose.show(shown, function()
							return UI.Notice "Sync" {
								message = "Not synced",
								link = { label = "Details", onActivate = function() end },
								onDismiss = function() end,
							}
						end),
					}
				end)
				local before = w.get("Before", "TextButton")
				w.gui.SelectedObject = before
				shown:set(true)
				expect(w.gui.SelectedObject):toBe(before)
				expect(w.get("Link", "TextButton").Selectable):toBe(true)
				expect(w.get("Close", "TextButton").Selectable):toBe(true)
				expect((w.find("Scrim"))):toBeNil()
				expect((w.find("ModalBack"))):toBeNil()
				w.stop()
			end,
		})

		it("keyboard and gamepad reach the action and press it; a pointer or finger taps it", {
			id = "native_notice_navbar::native Notice: inline copy, accessories and close::keyboard and gamepad reach the action and press it; a pointer or finger taps it",
			run = function()
				local pressed = 0
				local w = mount(function(UI: FacetControls)
					local actions: { OverlayAction } = {
						{
							id = "Retry",
							label = "Retry",
							onActivate = function()
								pressed += 1
							end,
						},
					}
					return UI.Notice "Sync" {
						message = "Not synced",
						actions = actions,
					}
				end)
				local retry = w.get("Retry", "TextButton")
				w.gui.SelectedObject = retry
				Nodes.fire(w.action("Activate").Pressed)
				expect(pressed):toBe(1)
				Nodes.fire(retry.Activated)
				expect(pressed):toBe(2)
				w.stop()
			end,
		})

		it("malformed specs are refused by name", {
			id = "native_notice_navbar::native Notice: inline copy, accessories and close::malformed specs are refused by name",
			run = function()
				for index, bad in
					{
						{},
						{ message = 4 },
						{ message = "m", severity = "fatal" },
						{ message = "m", appearance = "loud" },
						{ message = "m", placement = "floating" :: "floating" },
						{ message = "m", icon = 4 },
						{ message = "m", link = { label = "L" } },
						{ message = "m", link = { label = "L", onActivate = function() end, extra = 1 } },
						{ message = "m", actions = { { id = "Close", label = "C", onActivate = function() end } } },
						{
							message = "m",
							actions = {
								{ id = "A", label = "A", onActivate = function() end },
								{ id = "B", label = "B", onActivate = function() end },
								{ id = "C", label = "C", onActivate = function() end },
							},
						},
						{ message = "m", onDismiss = true },
						{ message = "m", controlSize = "huge" :: "huge" },
						{ message = "m", tone = "x" },
					}
				do
					local ok = pcall(function()
						mount(function(UI: FacetControls)
							return UI.Notice(bad :: never)
						end).stop()
					end)
					expect(`case {index}: {ok}`):toBe(`case {index}: false`)
				end
			end,
		})
	end)

	describe("native Notice: affixed placement reserves space a real consumer avoids", function()
		local function consumer(w: overlay.World): () -> number
			return function()
				local inset = w.screen:GetAttribute("FacetInsetTop")
				return if type(inset) == "number" then inset else 0
			end
		end

		it("content moves down by the notice's real height and returns when it goes", {
			id = "native_notice_navbar::native Notice: affixed placement reserves space a real consumer avoids::content moves down by the notice's real height and returns when it goes",
			run = function()
				local shown = Compose.cell(true)
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return Compose.show(shown, function()
						return UI.Notice "Banner" {
							placement = "affixed" :: "affixed",
							severity = "warning" :: "warning",
							message = "Offline",
						}
					end)
				end)
				local inset = consumer(w)
				local banner = w.get("Banner", "Frame")
				expect(banner.Size.X.Scale):toBe(1)
				w.advance(0.3, 18)
				expect(banner.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				w.engine.environment.poke(banner, "AbsolutePosition", Vector2.new(0, 0))
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 52))
				expect((inset())):toBe(52)
				shown:set(false)
				expect((inset())):toBe(0)
				w.stop()
			end,
		})

		it("two stacked notices reserve the deepest edge, and two worlds never collide", {
			id = "native_notice_navbar::native Notice: affixed placement reserves space a real consumer avoids::two stacked notices reserve the deepest edge, and two worlds never collide",
			run = function()
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame {
						Name = "Stack",
						UI.Notice "Banner" { placement = "affixed" :: "affixed", message = "One" },
						UI.Notice "Banner2" { placement = "affixed" :: "affixed", message = "Two" },
					}
				end)
				local other = mount(function(UI: FacetControls)
					return UI.Notice "Banner" { placement = "affixed" :: "affixed", message = "Elsewhere" }
				end)
				local first, second = w.get("Banner", "Frame"), w.get("Banner2", "Frame")
				w.engine.environment.poke(FixtureRoblox.assertInstance(first), "AbsolutePosition", Vector2.new(0, 0))
				w.engine.environment.poke(FixtureRoblox.assertInstance(first), "AbsoluteSize", Vector2.new(800, 40))
				w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsolutePosition", Vector2.new(0, 48))
				w.engine.environment.poke(FixtureRoblox.assertInstance(second), "AbsoluteSize", Vector2.new(800, 40))
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(88)
				local far = other.get("Banner", "Frame")
				other.engine.environment.poke(FixtureRoblox.assertInstance(far), "AbsolutePosition", Vector2.new(0, 0))
				other.engine.environment.poke(FixtureRoblox.assertInstance(far), "AbsoluteSize", Vector2.new(800, 30))
				expect((other.screen:GetAttribute("FacetInsetTop"))):toBe(30)
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(88)
				local token = {}
				reservations.set(w.screen, token, "top", 0, 120)
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(120)
				reservations.clear(w.screen, token)
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(88)
				w.stop()
				other.stop()
			end,
		})

		it("a reservation that moves again re-reads on the next frame without an owner error", {
			id = "native_notice_navbar::native Notice: affixed placement reserves space a real consumer avoids::a reservation that moves again re-reads on the next frame without an owner error",
			run = function()
				local problems: { string } = {}
				local message = Compose.cell("Short")
				local w = mount(function(UI: FacetControls)
					return UI.Notice "Banner" { placement = "affixed" :: "affixed", message = message }
				end, {
					onError = function(problem: unknown)
						table.insert(problems, tostring(problem))
					end,
				}, { runService = true })
				local banner = w.get("Banner", "Frame")
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 40))
				w.advance(1 / 60)
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 64))
				w.advance(1 / 60)
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 96))
				w.advance(1 / 60, 2)
				expect((table.concat(problems, "\n"))):toBe("")
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(96)
				w.stop()
			end,
		})

		it("a taller message grows the reservation live", {
			id = "native_notice_navbar::native Notice: affixed placement reserves space a real consumer avoids::a taller message grows the reservation live",
			run = function()
				local message = Compose.cell("Short")
				local w = mount(function(UI: FacetControls)
					return UI.Notice "Banner" { placement = "affixed" :: "affixed", message = message }
				end)
				local banner = w.get("Banner", "Frame")
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 40))
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(40)
				message:set(string.rep("A much longer message. ", 10))
				w.engine.environment.poke(banner, "AbsoluteSize", Vector2.new(800, 96))
				expect((w.screen:GetAttribute("FacetInsetTop"))):toBe(96)
				w.stop()
			end,
		})
	end)

	describe("native NavBar: the slot form", function()
		it("Back fires by pointer, touch, keyboard and gamepad", {
			id = "native_notice_navbar::native NavBar: the slot form::Back fires by pointer, touch, keyboard and gamepad",
			run = function()
				local backs = 0
				local w = mount(function(UI: FacetControls)
					return UI.NavBar "Top" {
						title = "Tracks",
						backLabel = "Back",
						onBack = function()
							backs += 1
						end,
					}
				end)
				local back = w.get("Back", "TextButton")
				Nodes.fire(back.Activated)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
				Nodes.fire(back.Activated)
				w.gui.SelectedObject = back
				expect(w.gui.SelectedObject):toBeNil()
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.KeyboardAndMouse)
				w.gui.SelectedObject = back
				Nodes.fire(w.action("Activate").Pressed)
				expect(backs):toBe(3)
				w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Gamepad)
				w.gui.SelectedObject = back
				Nodes.fire(w.action("Activate").Pressed)
				expect(backs):toBe(4)
				expect(Nodes.find(back, "LeadingIcon") ~= nil):toBe(true)
				w.stop()
			end,
		})

		it("keeps its row form while an ancestor transition zoom is in flight", {
			id = "native_notice_navbar::native NavBar: the slot form::keeps its row form while an ancestor transition zoom is in flight",
			run = function()
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return UI.NavBar "Top" {
						title = "Shop",
						trailing = Host.Frame { Name = "Tools", UI.Button "Close" { label = "Close" } },
					}
				end)
				local bar = w.get("Top", "Frame")
				local layout = assert(bar:FindFirstChildWhichIsA("UIListLayout"))
				w.engine.environment.poke(w.get("TitleMeasure", "TextLabel"), "TextBounds", w.Vector2.new(70, 24))
				w.size(w.get("Trailing", "ScrollingFrame"), 40, 40)
				w.size(bar, 300, 40)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				local page = w.get("Page", "Frame")
				page:SetAttribute("FacetTransitionZoom", 0.8)
				w.size(bar, 90, 40)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				page:SetAttribute("FacetTransitionZoom", 1)
				w.size(bar, 91, 40)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				w.stop()
			end,
		})

		it("shows Back while a boolean onBack cell is true and writes false", {
			id = "native_notice_navbar::native NavBar: the slot form::shows Back while a boolean onBack cell is true and writes false",
			run = function()
				local onBack = Compose.cell(false)
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return UI.NavBar "Top" {
						title = "Shop",
						backLabel = "Parts",
						onBack = onBack,
						trailing = Host.Frame { Name = "Tools", UI.Button "Close" { label = "Close" } },
					}
				end)
				local back, gap = w.get("Back", "TextButton"), w.get("BackGap", "Frame")
				local layout = assert(w.get("Top", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				expect(back.Visible or gap.Visible):toBe(false)
				w.engine.environment.poke(w.get("TitleMeasure", "TextLabel"), "TextBounds", w.Vector2.new(70, 24))
				w.size(back, 200, 24)
				w.size(w.get("Trailing", "ScrollingFrame"), 40, 40)
				w.size(w.get("Top", "Frame"), 300, 40)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				onBack:set(true)
				expect(back.Visible and gap.Visible):toBe(true)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Vertical)
				Nodes.fire(back.Activated)
				expect((onBack:peek())):toBe(false)
				expect(back.Visible or gap.Visible):toBe(false)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				w.stop()
				local readOnly = Compose.formula(function(): boolean
					return true
				end)
				local readOnlyBar = mount(function(UI: FacetControls)
					return UI.NavBar { onBack = readOnly }
				end)
				local accepted = pcall(function()
					Nodes.fire(readOnlyBar.get("Back", "TextButton").Activated)
				end)
				expect(accepted):toBe(false)
				readOnlyBar.stop()
			end,
		})

		it("a new bar keeps one row while its filling title row is still laid out, so it never flashes", {
			id = "native_notice_navbar::native NavBar: the slot form::a new bar keeps one row while its filling title row is still laid out, so it never flashes",
			run = function()
				local w = mount(function(UI: FacetControls, Host: RobloxHost)
					return UI.NavBar "Top" {
						title = "Garage",
						trailing = Host.Frame { Name = "Tools", UI.Button "Edit" { label = "Edit" } },
					}
				end)
				local layout = assert(w.get("Top", "Frame"):FindFirstChildWhichIsA("UIListLayout"))
				w.engine.environment.poke(w.get("TitleMeasure", "TextLabel"), "TextBounds", w.Vector2.new(70, 24))
				w.size(w.get("Trailing", "ScrollingFrame"), 40, 40)
				w.size(w.get("Primary", "Frame"), 640, 24)
				w.size(w.get("Center", "Frame"), 0, 0)
				w.size(w.get("Top", "Frame"), 688, 40)
				expect(layout.FillDirection):toBe(w.Enum.FillDirection.Horizontal)
				w.stop()
			end,
		})

		it("UI.NavBar refuses a trailing array and a non-GuiObject slot", {
			id = "native_notice_navbar::native NavBar: the slot form::UI.NavBar refuses a trailing array and a non-GuiObject slot",
			run = function()
				for index, bad in
					{
						{ trailing = "array" },
						{ leading = "text" },
						{ center = 4 },
						{ onBack = "go" },
						{ titleWidth = 100 },
					}
				do
					local ok = pcall(function()
						mount(function(UI: FacetControls)
							local built: { [string]: unknown } = {}
							Nodes.merge(built, bad)
							if built.trailing == "array" then
								built.trailing = { UI.Button { label = "A" }, UI.Button { label = "B" } }
							end
							return UI.NavBar(built :: never)
						end).stop()
					end)
					expect(`case {index}: {ok}`):toBe(`case {index}: false`)
				end
			end,
		})
	end)
end
