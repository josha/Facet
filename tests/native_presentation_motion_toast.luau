--!strict
type ControlOptions = typeof(require("@repo/tools/typecheck/aliases").ControlOptions)
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")
local Cases = require("./lib/cases")

return function(verifyHarness: Verify.Harness)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
	type ComposeRuntime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local fadeKit = require("./lib/fade")
	local Facet = require("../src")
	local Compose = require("../src/vendor/compose/src/core")
	local overlay = require("./lib/overlay_world")
	local Vector2 = require("./lib/native_engine").types.Vector2
	local textMeasure = require("../src/ui/text_measure")
	local FRAME = require("./native_presentation_motion_fixtures").FRAME
	local saveMenu = require("./native_presentation_motion_fixtures").saveMenu

	verifyHarness:suite("presentation motion: Toast with an action, and Notice", function()
		local case = Cases.harness(
			verifyHarness,
			"native_presentation_motion::presentation motion: Toast with an action, and Notice::"
		)
		case("an action toast row slides up and fades in, then slides down and fades out", function()
			local shown = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls)
				return UI.Toast "Saved" {
					isPresented = shown,
					message = "Saved",
					action = { label = "Undo", onActivate = function() end },
					closeButton = false,
				}
			end)
			shown:set(true)
			local row = w.get("Snack", "Frame")
			w.engine.environment.poke(row, "AbsoluteSize", Vector2.new(300, 48))
			Verify.expect(row.ClassName):toBe("Frame")
			Verify.expect((fadeKit.of(row))):toBe(1)
			local function top(): number
				return row.Position.Y.Offset - row.AnchorPoint.Y * row.AbsoluteSize.Y
			end
			local travel, fade = top(), fadeKit.of(row)
			for _ = 1, 8 do
				w.advance(FRAME)
				Verify.expect(top() < travel):toBe(true)
				Verify.expect(fadeKit.of(row) < fade):toBe(true)
				travel, fade = top(), fadeKit.of(row)
			end
			w.advance(0.2, 12)
			Verify.expect((fadeKit.of(row))):toBe(0)
			Verify.expect(row.Position.Y.Offset):toBe(-16)
			Verify.expect(top()):toBe(-64)
			shown:set(false)
			Verify.expect(row.Interactable):toBe(false)
			w.advance(0.1, 6)
			Verify.expect(fadeKit.of(row) > 0):toBe(true)
			Verify.expect(top() > -64):toBe(true)
			w.advance(0.15, 9)
			Verify.expect((Nodes.isDestroyed(row))):toBe(true)
			w.stop()
		end)

		local function noticeWorld(options: ControlOptions?): (overlay.World, Compose.Value<boolean>, { number })
			local shown = Compose.cell(true)
			local closes: { number } = {}
			local w = overlay.new(function(UI: FacetControls)
				return Compose.show(shown, function()
					return UI.Notice "Offline" {
						message = "You are offline",
						onDismiss = function()
							table.insert(closes, 1)
						end,
					}
				end)
			end, options)
			return w, shown, closes
		end

		case("a notice unrolls its height on arrival", function()
			local w = noticeWorld()
			local notice = w.get("Offline", "Frame")
			w.engine.environment.poke(w.get("Body", "Frame"), "AbsoluteSize", Vector2.new(300, 40))
			Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.None)
			Verify.expect(notice.ClipsDescendants):toBe(true)
			Verify.expect(notice.Size.Y.Offset):toBe(0)
			local height = 0
			for _ = 1, 10 do
				w.advance(FRAME)
				Verify.expect(notice.Size.Y.Offset >= height):toBe(true)
				height = notice.Size.Y.Offset
			end
			Verify.expect(height > 0 and height < 60):toBe(true)
			w.advance(0.2, 12)
			Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			Verify.expect(notice.Size):toBe(w.engine.types.UDim2.new(1, 0, 0, 0))
			Verify.expect(notice.ClipsDescendants):toBe(false)
			w.stop()
		end)

		case(
			"a notice in a stack measures while laid out at zero height and arrives without waiting for its timeout",
			function()
				local w = overlay.new(function(UI: FacetControls)
					return UI.VStack "Terms" {
						UI.Notice "Short" { message = "You can't afford this yet." },
					}
				end, nil, { runService = true, preRender = true })
				local notice = w.get("Short", "Frame")
				Verify.expect(notice.Visible):toBe(true)
				Verify.expect(notice.Size.Y.Offset):toBe(0)
				Verify.expect(notice.ClipsDescendants):toBe(true)
				Verify.expect(notice.Interactable):toBe(false)
				w.engine.environment.poke(notice, "AbsoluteSize", Vector2.new(300, 0))
				w.engine.environment.poke(w.get("Body", "Frame"), "AbsoluteSize", Vector2.new(276, 36))
				w.advance(0.3, 18)
				Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
				Verify.expect(notice.Interactable):toBe(true)
				w.stop()
			end
		)

		case("the close collapses the notice first, then reports; a notice the caller keeps comes back", function()
			local w, shown, closes = noticeWorld()
			w.advance(0.3, 18)
			local notice = w.get("Offline", "Frame")
			w.engine.environment.poke(w.get("Body", "Frame"), "AbsoluteSize", Vector2.new(300, 40))
			local close = Nodes.as(Nodes.find(notice, "Close"), "TextButton")
			w.gui.SelectedObject = close
			Nodes.fire(close.Activated)
			Verify.expect(#closes):toBe(0)
			Verify.expect(notice.Interactable):toBe(false)
			Verify.expect(w.gui.SelectedObject):toBe(nil)
			w.advance(0.1, 6)
			Verify.expect(notice.Size.Y.Offset > 0 and notice.Size.Y.Offset < 60):toBe(true)
			Verify.expect(#closes):toBe(0)
			w.advance(0.15, 9)
			Verify.expect(#closes):toBe(1)
			Verify.expect(notice.Interactable):toBe(true)
			w.advance(0.3, 18)
			Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			Nodes.fire(close.Activated)
			w.advance(0.25, 15)
			Verify.expect(#closes):toBe(2)
			shown:set(false)
			Verify.expect((Nodes.isDestroyed(notice))):toBe(true)
			w.stop()
		end)

		case("at limited a notice lands its height at once and fades its content in and out", function()
			local w, _, closes = noticeWorld({ motionLevel = "limited" })
			local notice = w.get("Offline", "Frame")
			local body = w.get("Body", "Frame")
			Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			Verify.expect(fadeKit.of(body) > 0):toBe(true)
			w.advance(FRAME)
			Verify.expect(fadeKit.of(body) > 0 and fadeKit.of(body) < 1):toBe(true)
			w.advance(0.2, 12)
			Verify.expect((fadeKit.of(body))):toBe(0)
			Nodes.fire(Nodes.as(Nodes.find(notice, "Close"), "TextButton").Activated)
			Verify.expect(#closes):toBe(0)
			Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			w.advance(FRAME)
			Verify.expect(fadeKit.of(body) > 0):toBe(true)
			w.advance(0.2, 12)
			Verify.expect(#closes):toBe(1)
			w.stop()
		end)

		case("reduced motion shows a notice at rest and reports the close at once", function()
			local w, _, closes = noticeWorld({ motionLevel = "none" })
			local notice = w.get("Offline", "Frame")
			Verify.expect(notice.AutomaticSize):toBe(w.Enum.AutomaticSize.Y)
			w.advance(0.1, 6)
			Nodes.fire(Nodes.as(Nodes.find(notice, "Close"), "TextButton").Activated)
			Verify.expect(#closes):toBe(1)
			w.stop()
		end)
	end)

	verifyHarness:suite("presentation motion: the Popover compact sheet", function()
		local case =
			Cases.harness(verifyHarness, "native_presentation_motion::presentation motion: the Popover compact sheet::")
		case("titles the sheet, hugs the content and slides up on a portrait phone", function()
			local open = Compose.cell(false)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Popover "Status" {
					source = { rect = { x = 300, y = 20, w = 40, h = 40 } },
					isPresented = open,
					onPresentedChange = function(value: boolean)
						open:set(value)
					end,
					title = "Status",
					content = function(): Instance
						return Host.TextLabel "Presence" { Text = "Online" }
					end,
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			open:set(true)
			local panel = w.get("SheetPanel", "Frame")
			Verify.expect(panel ~= nil):toBe(true)
			local header = Nodes.find(panel, "Header")
			Verify.expect(Nodes.as(Nodes.find(header, "Title"), "TextLabel").Text):toBe("Status")
			Verify.expect(Nodes.as(Nodes.find(header, "Close"), "TextButton").Visible):toBe(false)
			Verify.expect((Nodes.as(Nodes.find(panel, "Grabber"), "TextButton"):GetAttribute("AccessibleLabel")))
				:toBe("Close sheet")
			Verify.expect(panel.Size.Y.Offset < 400):toBe(true)
			local modal = w.find("Modal")
			if modal then
				w.engine.environment.poke(modal, "AbsoluteSize", Vector2.new(390, 800))
			end
			w.advance(FRAME)
			w.advance(FRAME)
			local travel = panel.Position.Y.Offset
			Verify.expect(travel > 0):toBe(true)
			for _ = 1, 6 do
				w.advance(FRAME)
				Verify.expect(panel.Position.Y.Offset < travel):toBe(true)
				travel = panel.Position.Y.Offset
			end
			w.stop()
		end)

		case("an untitled popover still shows an empty title beside Done", function()
			local open = Compose.cell(true)
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return UI.Popover "Plain" {
					source = { rect = { x = 300, y = 20, w = 40, h = 40 } },
					isPresented = open,
					onPresentedChange = function(value: boolean)
						open:set(value)
					end,
					content = function(): Instance
						return Host.TextLabel "Presence" { Text = "Online" }
					end,
				}
			end)
			w.engine.environment.poke(w.input, "PreferredInput", w.Enum.PreferredInput.Touch)
			w.engine.environment.poke(w.screen, "AbsoluteSize", Vector2.new(390, 800))
			local header = Nodes.find(w.get("SheetPanel", "Frame"), "Header")
			Verify.expect(Nodes.as(Nodes.find(header, "Title"), "TextLabel").Text):toBe("")
			w.stop()
		end)
	end)

	verifyHarness:suite("ctx.fade group warm-up", function()
		local case = Cases.harness(verifyHarness, "native_presentation_motion::ctx.fade group warm-up::")
		local Roblox = require("../src/vendor/compose/src/roblox")
		local context = require("../src/ui/context")
		local engines = require("./lib/native_engine")
		local function world(theme: Facet.Input<Facet.ReadOnlyThemePackage>?)
			local engine = engines.new()
			local runtime: ComposeRuntime = Roblox.createRuntime(engine)
			local ctx = context(Compose, runtime, {
				types = engine.types,
				theme = theme,
				services = { RunService = Nodes.service({ Heartbeat = engine.heartbeat }, "RunService") },
			})
			local amount = Compose.cell(0)
			local stop, node = Nodes.mount(runtime, function()
				local node = ctx.fade({
					Name = "Faded",
					GroupTransparency = amount,
					Facet.host(runtime).Frame({}, "Child"),
				})
				ctx.skin(node, "panel")
				return node
			end, engine.new("Folder"), "Frame")
			return engine, runtime, amount, stop, node
		end
		case("theme shadows trail the panel fade through closing and reopening", function()
			for _, reactive in { false, true } do
				local package = Facet.themes.neutralPackage()
				assert(package.chrome).panel = { kind = "native", shadow = { transparency = 0.3 } }
				local engine, runtime, amount, stop, node = world(if reactive then Compose.cell(package) else package)
				local shadow = Nodes.as(node:FindFirstChild("ChromeShadow"), "UIShadow")
				for _, value in { 0, 0.25, 0.75, 1, 0.5, 0 } do
					amount:set(value)
					engine.heartbeat:Fire(FRAME)
					local seen = 1 - value
					Verify.expect(shadow.Transparency):toBeCloseTo(1 - 0.7 * seen * seen * seen, 5)
					if value > 0 and value < 1 then
						Verify.expect(shadow.Transparency > 1 - 0.7 * seen):toBe(true)
					end
				end
				stop()
				runtime:dispose()
			end
		end)

		case("a fade out puts all content on the plate schedule at once", function()
			local engine, runtime, amount, stop, node = world()
			amount:set(0.1)
			local group = Nodes.as(node:FindFirstChild("Fade"), "CanvasGroup")
			Verify.expect(group ~= nil):toBe(true)
			Verify.expect(Nodes.as(group:FindFirstChild("Child"), "Frame").Parent):toBe(group)
			Verify.expect(group.GroupTransparency):toBe(0.1)
			local late = engine.new("TextLabel")
			late.Parent = node
			Verify.expect(late.Parent):toBe(node)
			engine.heartbeat:Fire(0)
			Verify.expect(late.Parent):toBe(group)
			Verify.expect(fadeKit.of(node)):toBeCloseTo(group.GroupTransparency, 1e-6)
			engine.heartbeat:Fire(1 / 60)
			Verify.expect(group:FindFirstChild("Child") ~= nil):toBe(true)
			stop()
			runtime:dispose()
		end)
		case("a fade in moves its content into the group at once and hides the first frame", function()
			local engine, runtime, amount, stop, node = world()
			amount:set(0.9)
			local group = Nodes.as(node:FindFirstChild("Fade"), "CanvasGroup")
			Verify.expect(group:FindFirstChild("Child") ~= nil):toBe(true)
			Verify.expect(group.GroupTransparency):toBe(1)
			engine.heartbeat:Fire(1 / 60)
			Verify.expect(group.GroupTransparency):toBe(0.9)
			stop()
			runtime:dispose()
		end)
	end)

	verifyHarness:suite("presentation motion: Menu measurement", function()
		verifyHarness:case("reveals a menu with settled overflowing text after measurement completes", {
			id = "native_presentation_motion::menu overflow does not block presentation",
			run = function(context)
				local w = overlay.new(function(UI: FacetControls)
					return saveMenu(UI, nil)
				end, nil, { runService = true, preRender = true })
				context:defer(w.stop)
				Nodes.fire(w.get("Trigger", "TextButton").Activated)
				local panel, row = w.get("MenuPanel", "Frame"), w.get("save", "TextButton")
				w.size(w.get("Modal", "Frame"), 800, 600)
				w.size(panel, 220, 104)
				w.size(w.get("MenuRows", "Frame"), 220, 104)
				w.size(row, 0, 44)
				row.AutomaticSize = w.Enum.AutomaticSize.Y
				row.TextWrapped = true
				w.engine.environment.poke(row, "TextFits", false)
				local group = w.get("MenuGroup", "Frame")
				local release = textMeasure.hold(row)
				context:defer(release)
				w.advance(1, 60)
				Verify.expect(fadeKit.of(group)):toBe(1)
				release()
				w.advance(1, 60)
				Verify.expect(row.TextFits):toBe(false)
				Verify.expect(fadeKit.of(group)):toBe(0)
			end,
		})
		verifyHarness:case("holds panel height through a one-frame row measurement handoff and accepts stable reflow", {
			id = "native_presentation_motion::presentation motion: Menu measurement::holds panel height through a one-frame row measurement handoff and accepts stable reflow",
			run = function()
				local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
					return Host.Frame { saveMenu(UI, nil) }
				end)
				Nodes.fire(w.get("Trigger", "TextButton").Activated)
				local panel, rows = w.get("MenuPanel", "Frame"), w.get("MenuRows", "Frame")
				w.size(w.get("Modal", "Frame"), 800, 600)
				w.size(panel, 220, 104)
				w.size(rows, 220, 104)
				w.advance(1, 60)
				local height = panel.Size.Y.Offset
				w.size(rows, 220, 103)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height)
				w.size(rows, 220, 104)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height)
				w.size(rows, 220, 140)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height)
				w.advance(FRAME)
				Verify.expect(panel.Size.Y.Offset):toBe(height + 36)
				w.stop()
			end,
		})
	end)

	verifyHarness:suite("presentation motion: disabled modal opener", function()
		local case =
			Cases.harness(verifyHarness, "native_presentation_motion::presentation motion: disabled modal opener::")
		case("keeps a SurfaceGui menu and scrim until its sheet departure completes", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.SurfaceGui "WorldUI" { saveMenu(UI, "sheet") }
			end)
			local layer = w.get("WorldUI", "SurfaceGui")
			w.size(layer, 390, 844)
			Nodes.fire(w.get("Trigger", "TextButton").Activated)
			local panel, modal = w.get("MenuPanel", "Frame"), w.get("Modal", "Frame")
			w.size(modal, 390, 844)
			w.size(panel, 366, 140)
			w.size(w.get("MenuRows", "Frame"), 350, 124)
			w.advance(1, 60)
			w.get("Commands", "Frame").Interactable = false
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
			Verify.expect(Nodes.isDestroyed(panel)):toBe(false)
			local previous = panel.Position.Y.Offset
			w.advance(0.05, 3)
			Verify.expect(Nodes.isDestroyed(panel)):toBe(false)
			Verify.expect(panel.Position.Y.Offset > previous):toBe(true)
			Verify.expect(w.get("Scrim", "ScrollingFrame").BackgroundTransparency > 0.5):toBe(true)
			w.advance(0.3, 18)
			Verify.expect(Nodes.isDestroyed(panel)):toBe(true)
			w.stop()
		end)
		case("clips a SurfaceGui to its canvas while a presentation is on it", function()
			local w = overlay.new(function(UI: FacetControls, Host: RobloxHost)
				return Host.SurfaceGui "WorldUI" {
					ClipsDescendants = false,
					saveMenu(UI, "sheet"),
				}
			end)
			local layer = w.get("WorldUI", "SurfaceGui")
			w.size(layer, 390, 271)
			Nodes.fire(w.get("Trigger", "TextButton").Activated)
			local panel, modal = w.get("MenuPanel", "Frame"), w.get("Modal", "Frame")
			w.size(modal, 390, 271)
			w.size(panel, 366, 140)
			w.advance(1, 60)
			Verify.expect(layer.ClipsDescendants):toBe(true)
			Nodes.fire(w.get("DismissTarget", "TextButton").Activated)
			local resting = panel.Position.Y.Offset
			w.advance(0.05, 3)
			Verify.expect(panel.Position.Y.Offset > resting):toBe(true)
			Verify.expect(layer.ClipsDescendants):toBe(true)
			w.stop()
		end)
	end)
end
