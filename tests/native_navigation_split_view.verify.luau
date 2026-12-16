--!strict
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	local Compose = require("../src/vendor/compose/src/core")
	local Roblox = require("../src/vendor/compose/src/roblox")
	local controls = require("../src/ui")
	local engines = require("./lib/native_engine")
	type Runtime = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime)
	local function world(preferredInput: string?, axis: ("x" | "y")?, compact: number?, handoff: ("label" | "page")?)
		local engine = engines.new()
		local gui, input = engine.new("GuiService"), engine.new("UserInputService")
		local gamepad = engine.new("GamepadService")
		engine.environment.poke(gamepad, "GamepadCursorEnabled", false)
		input.GetFocusedTextBox = function()
			return nil
		end
		local runtime: Runtime = Roblox.createRuntime(engine)
		local distance = Compose.cell("near")
		local UI = controls(Compose, runtime, {
			types = engine.types,
			preferredInput = preferredInput,
			services = { GuiService = gui, UserInputService = input, GamepadService = gamepad },
			environment = { viewingDistance = distance :: any },
		})
		local shown, width, column = Compose.cell(true), Compose.cell(360), Compose.cell("sidebar")
		local resizable, alwaysShow = Compose.cell(true), Compose.cell(false)
		local screen = engine.new("ScreenGui")
		local root: any
		local builds = { sidebar = 0, detail = 0 }
		local back = Compose.cell(false)
		local noLabel: false? = if handoff then false else nil
		local stopPage: (() -> ())? = nil
		if handoff == "page" then
			stopPage = runtime.mount(function()
				return UI.NavBar "Page" { title = "Shop", backLabel = "Parts", onBack = back }
			end, screen)
		end
		local stopSplit = runtime.mount(function()
			root = UI.NavigationSplitView {
				detailLabel = noLabel,
				compactBack = if handoff == "page" then back else nil,
				axis = axis,
				compactWidth = compact,
				compactHeight = compact,
				resizable = resizable,
				alwaysShowResizeHandle = alwaysShow,
				sidebarHeight = if axis == "y" then width else nil,
				detailVisible = shown,
				sidebarWidth = width,
				preferredCompactColumn = column :: any,
				sidebar = function(): Instance
					builds.sidebar += 1
					return UI.Button { Name = "File", label = "File" }
				end,
				detail = function(): Instance
					builds.detail += 1
					return UI.Button { Name = "Inspector", label = "Inspector" }
				end,
			}
			return root
		end, screen)
		local function stop()
			stopSplit()
			if stopPage then
				stopPage()
			end
		end
		engine.environment.poke(root, "AbsoluteSize", engine.types.Vector2.new(1000, 600))
		return {
			root = root,
			gui = gui,
			input = input,
			gamepad = gamepad,
			engine = engine,
			screen = screen,
			shown = shown,
			resizable = resizable,
			alwaysShow = alwaysShow,
			width = width,
			column = column,
			distance = distance,
			builds = builds,
			back = back,
			stop = stop,
		}
	end
	local function find(root: any, name: string): any
		return root:FindFirstChild(name, true)
	end

	verifyHarness:suite("native split navigation", function()
		for _, axis in { "x", "y" } do
			verifyHarness:case("makes " .. axis .. " resizing optional without blocking pane focus", {
				id = "native_navigation_split_view::"
					.. "native split navigation"
					.. "::"
					.. "makes "
					.. axis
					.. " resizing optional without blocking pane focus",
				run = function()
					local w = world(nil, axis :: "x" | "y")
					local resize, detector = find(w.root, "Resize"), find(w.root, "UIDragDetector")
					local file, inspector = find(w.root, "File"), find(w.root, "Inspector")
					w.gui.SelectedObject = file
					w.gui.SelectedObject = resize
					detector.DragStart:Fire(w.engine.types.Vector2.new(360, 360))
					w.resizable:set(false)
					Verify.expect(detector.Enabled):toBe(false)
					Verify.expect(resize.Selectable):toBe(false)
					Verify.expect(resize.Active):toBe(false)
					Verify.expect(find(resize, "Grip").Visible):toBe(false)
					Verify.expect(w.gui.SelectedObject):toBe(file)
					detector.DragContinue:Fire(w.engine.types.Vector2.new(400, 400))
					detector.DragEnd:Fire(w.engine.types.Vector2.new(400, 400))
					Verify.expect((w.width:peek())):toBe(360)
					w.gui.SelectedObject = inspector
					Verify.expect(w.gui.SelectedObject):toBe(inspector)
					w.width:set(380)
					Verify.expect(
						if axis == "x"
							then find(w.root, "Sidebar").Size.X.Offset
							else find(w.root, "Sidebar").Size.Y.Offset
					):toBe(380)
					w.resizable:set(true)
					Verify.expect(detector.Enabled):toBe(true)
					Verify.expect(resize.Selectable):toBe(false)
					w.gui.SelectedObject = file
					Verify.expect(w.gui.SelectedObject):toBe(file)
					w.stop()
				end,
			})
		end
		for _, axis in { "x", "y" } do
			verifyHarness:case("collapses " .. axis .. " only when pane minimums and the input divider cannot fit", {
				id = "native_navigation_split_view::"
					.. "native split navigation"
					.. "::"
					.. "collapses "
					.. axis
					.. " only when pane minimums and the input divider cannot fit",
				run = function()
					local w = world(nil, axis :: "x" | "y")
					w.engine.environment.poke(w.input, "PreferredInput", w.engine.types.Enum.PreferredInput.Touch)
					local minimum = if axis == "x" then 560 else 240
					local divider = find(w.root, "Resize").Size
					local gutter = if axis == "x" then divider.X.Offset else divider.Y.Offset
					Verify.expect(gutter >= 28):toBe(true)
					local function size(value: number)
						w.engine.environment.poke(
							w.root,
							"AbsoluteSize",
							w.engine.types.Vector2.new(
								if axis == "x" then value else 390,
								if axis == "y" then value else 360
							)
						)
					end
					size(minimum + gutter)
					Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(false)
					Verify.expect(find(w.root, "Sidebar").Visible and find(w.root, "Detail").Visible):toBe(true)
					size(minimum + gutter - 1)
					Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(true)
					w.resizable:set(false)
					size(minimum + 1)
					Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(false)
					size(minimum)
					Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(true)
					w.stop()
					local explicit = world(nil, axis :: "x" | "y", 800)
					explicit.engine.environment.poke(
						explicit.root,
						"AbsoluteSize",
						explicit.engine.types.Vector2.new(799, 799)
					)
					Verify.expect((explicit.root:GetAttribute("FacetSplitCollapsed"))):toBe(true)
					explicit.engine.environment.poke(
						explicit.root,
						"AbsoluteSize",
						explicit.engine.types.Vector2.new(800, 800)
					)
					Verify.expect((explicit.root:GetAttribute("FacetSplitCollapsed"))):toBe(false)
					explicit.stop()
				end,
			})
		end

		verifyHarness:case("can keep the resize handle visible without pointer hover", {
			id = "native_navigation_split_view::native split navigation::can keep the resize handle visible without pointer hover",
			run = function()
				local w = world()
				local resize, pill = find(w.root, "Resize"), find(w.root, "Pill")
				Verify.expect(pill.Visible):toBe(false)
				w.alwaysShow:set(true)
				Verify.expect(pill.Visible):toBe(true)
				resize.MouseEnter:Fire()
				resize.MouseLeave:Fire()
				Verify.expect(pill.Visible):toBe(true)
				w.alwaysShow:set(false)
				Verify.expect(pill.Visible):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("stacks panes vertically and clamps dragging along the height", {
			id = "native_navigation_split_view::native split navigation::stacks panes vertically and clamps dragging along the height",
			run = function()
				local w = world(nil, "y")
				local sidebar, detail = find(w.root, "Sidebar"), find(w.root, "Detail")
				local detector = find(w.root, "UIDragDetector")
				Verify.expect(sidebar.Size.Y.Offset):toBe(360)
				Verify.expect(sidebar.Size.X.Scale):toBe(1)
				Verify.expect(detail.Position.Y.Offset):toBe(372)
				Verify.expect(detail.Size.Y.Offset):toBe(-372)
				Verify.expect(detector.DragAxis):toBe(w.engine.types.Vector2.new(0, 1))
				detector.DragStart:Fire(w.engine.types.Vector2.new(200, 360))
				detector.DragContinue:Fire(w.engine.types.Vector2.new(500, 360))
				Verify.expect((w.width:peek())):toBe(360)
				detector.DragContinue:Fire(w.engine.types.Vector2.new(500, 10000))
				Verify.expect((w.width:peek())):toBe(468)
				detector.DragContinue:Fire(w.engine.types.Vector2.new(500, -10000))
				Verify.expect((w.width:peek())):toBe(120)
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(false)
				w.column:set("detail")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(700, 230))
				Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(true)
				Verify.expect(sidebar.Visible):toBe(false)
				find(w.root, "Back").Activated:Fire()
				Verify.expect(sidebar.Visible):toBe(true)
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				Verify.expect(w.builds.sidebar + w.builds.detail):toBe(2)
				w.distance:set("ten-foot")
				Verify.expect(find(w.root, "Resize").Visible):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("uses a horizontal grip and up/down focus exits for stacked panes", {
			id = "native_navigation_split_view::native split navigation::uses a horizontal grip and up/down focus exits for stacked panes",
			run = function()
				local w = world(nil, "y")
				local resize = find(w.root, "Resize")
				local file, inspector = find(w.root, "File"), find(w.root, "Inspector")
				w.gui.SelectedObject = file
				w.gui.SelectedObject = inspector
				Verify.expect(w.gui.SelectedObject):toBe(inspector)
				w.gui.SelectedObject = inspector
				Verify.expect(resize.NextSelectionUp):toBe(file)
				Verify.expect(resize.NextSelectionDown):toBe(inspector)
				Verify.expect(find(resize, "Grip").Size):toBe(w.engine.types.UDim2.fromOffset(36, 8))
				Verify.expect(find(resize, "Line").Size):toBe(w.engine.types.UDim2.new(1, 0, 0, 1))
				local detector = find(resize, "UIDragDetector")
				Verify.expect(detector.CursorIcon):toBe("rbxasset://SystemCursors/SizeNS")
				w.engine.environment.poke(w.gamepad, "GamepadCursorEnabled", true)
				detector.DragStart:Fire(w.engine.types.Vector2.new(200, 360))
				detector.DragEnd:Fire(w.engine.types.Vector2.new(200, 420))
				Verify.expect((w.width:peek())):toBe(420)
				w.shown:set(false)
				Verify.expect(find(w.root, "Sidebar").Size.Y.Scale):toBe(1)
				w.stop()
			end,
		})

		verifyHarness:case("keeps both panes mounted across compact, Back and expanded transitions", {
			id = "native_navigation_split_view::native split navigation::keeps both panes mounted across compact, Back and expanded transitions",
			run = function()
				local w = world()
				local sidebar, detail = find(w.root, "Sidebar"), find(w.root, "Detail")
				Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(false)
				Verify.expect(sidebar.Size.X.Offset):toBe(360)
				w.column:set("detail")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				Verify.expect(sidebar.Visible):toBe(false)
				Verify.expect(detail.Visible):toBe(true)
				find(w.root, "Back").Activated:Fire()
				Verify.expect((w.column:peek())):toBe("sidebar")
				Verify.expect(sidebar.Visible):toBe(true)
				Verify.expect(detail.Visible):toBe(false)
				find(w.root, "ShowDetail").Activated:Fire()
				Verify.expect((w.column:peek())):toBe("detail")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(1000, 600))
				Verify.expect(sidebar.Visible and detail.Visible):toBe(true)
				Verify.expect(w.builds.sidebar + w.builds.detail):toBe(2)
				w.stop()
			end,
		})

		verifyHarness:case("drops the compact Show detail row and keeps the detail Back row", {
			id = "native_navigation_split_view::native split navigation::drops the compact Show detail row and keeps the detail Back row",
			run = function()
				local w = world(nil, nil, nil, "label")
				local sidebar, detail = find(w.root, "Sidebar"), find(w.root, "Detail")
				local bar = find(w.root, "NavigationBar")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				Verify.expect((w.root:GetAttribute("FacetSplitCollapsed"))):toBe(true)
				Verify.expect(find(w.root, "ShowDetail")):toBeNil()
				Verify.expect(bar.Visible):toBe(false)
				Verify.expect(sidebar.Position.Y.Offset):toBe(0)
				Verify.expect(sidebar.Size.Y.Offset):toBe(0)
				w.column:set("detail")
				Verify.expect(bar.Visible):toBe(true)
				Verify.expect(detail.Position.Y.Offset > 0):toBe(true)
				Verify.expect(detail.Position.Y.Offset):toBe(bar.Size.Y.Offset)
				find(w.root, "Back").Activated:Fire()
				Verify.expect((w.column:peek())):toBe("sidebar")
				Verify.expect(sidebar.Visible):toBe(true)
				Verify.expect(bar.Visible):toBe(false)
				Verify.expect((w.back:peek())):toBe(false)
				w.stop()
			end,
		})

		verifyHarness:case("hands compact Back to the page NavBar and keeps B and focus return", {
			id = "native_navigation_split_view::native split navigation::hands compact Back to the page NavBar and keeps B and focus return",
			run = function()
				local w = world(nil, nil, nil, "page")
				local detail, bar = find(w.root, "Detail"), find(w.root, "NavigationBar")
				local file, inspector = find(w.root, "File"), find(w.root, "Inspector")
				local pageBack = find(find(w.screen, "Page"), "Back")
				Verify.expect(pageBack.Visible):toBe(false)
				w.column:set("detail")
				Verify.expect((w.back:peek())):toBe(false)
				Verify.expect(pageBack.Visible):toBe(false)
				w.column:set("sidebar")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				Verify.expect(bar.Visible):toBe(false)
				w.gui.SelectedObject = file
				w.column:set("detail")
				Verify.expect(w.gui.SelectedObject):toBe(inspector)
				Verify.expect(bar.Visible):toBe(false)
				Verify.expect(find(w.root, "Back")):toBeNil()
				Verify.expect(detail.Position.Y.Offset):toBe(0)
				Verify.expect((w.back:peek())):toBe(true)
				Verify.expect(pageBack.Visible):toBe(true)
				w.gui.SelectedObject = pageBack
				pageBack.Activated:Fire()
				Verify.expect((w.column:peek())):toBe("sidebar")
				Verify.expect((w.back:peek())):toBe(false)
				Verify.expect(pageBack.Visible):toBe(false)
				Verify.expect(w.gui.SelectedObject):toBe(file)
				w.column:set("detail")
				Verify.expect(w.gui.SelectedObject):toBe(inspector)
				find(w.screen, "SplitBack").Pressed:Fire()
				find(w.screen, "SplitBack").Released:Fire()
				Verify.expect((w.column:peek())):toBe("sidebar")
				Verify.expect((w.back:peek())):toBe(false)
				Verify.expect(w.gui.SelectedObject):toBe(file)
				w.back:set(true)
				w.back:set(false)
				Verify.expect((w.column:peek())):toBe("sidebar")
				w.column:set("detail")
				Verify.expect((w.back:peek())):toBe(true)
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(1000, 600))
				Verify.expect((w.back:peek())):toBe(false)
				Verify.expect((w.column:peek())):toBe("detail")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				Verify.expect((w.back:peek())):toBe(true)
				w.stop()
				Verify.expect((w.back:peek())):toBe(false)
				Verify.expect((w.column:peek())):toBe("detail")
			end,
		})

		verifyHarness:case("keeps focus on a sibling when the compact column changes", {
			id = "native_navigation_split_view::native split navigation::keeps focus on a sibling",
			run = function()
				local w = world()
				local sibling = w.engine.new("TextButton")
				sibling.Parent = w.screen
				w.engine.environment.poke(w.input, "PreferredInput", w.engine.types.Enum.PreferredInput.Gamepad)
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				w.gui.SelectedObject = sibling
				w.column:set("detail")
				Verify.expect(w.gui.SelectedObject):toBe(sibling)
				w.gui.SelectedObject = find(w.root, "Inspector")
				w.column:set("sidebar")
				Verify.expect(w.gui.SelectedObject):toBe(find(w.root, "File"))
				w.stop()
			end,
		})
		verifyHarness:case("restores focus after compact Back and keeps a cross-pane walk in its pane", {
			id = "native_navigation_split_view::native split navigation::restores focus after compact Back and keeps a cross-pane walk in its pane",
			run = function()
				local w = world()
				local file, inspector = find(w.root, "File"), find(w.root, "Inspector")
				w.gui.SelectedObject = file
				w.gui.SelectedObject = inspector
				Verify.expect(w.gui.SelectedObject):toBe(inspector)
				w.gui.SelectedObject = inspector
				w.column:set("detail")
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				w.column:set("sidebar")
				Verify.expect(w.gui.SelectedObject):toBe(file)
				w.stop()
			end,
		})

		verifyHarness:case("clamps native dragging and releases the gesture when collapsed", {
			id = "native_navigation_split_view::native split navigation::clamps native dragging and releases the gesture when collapsed",
			run = function()
				local w = world()
				local detector = find(w.root, "UIDragDetector")
				detector.DragStart:Fire(w.engine.types.Vector2.new(360, 200))
				detector.DragContinue:Fire(w.engine.types.Vector2.new(10000, 200))
				Verify.expect((w.width:peek())):toBe(600)
				detector.DragContinue:Fire(w.engine.types.Vector2.new(-10000, 200))
				Verify.expect((w.width:peek())):toBe(240)
				w.engine.environment.poke(w.root, "AbsoluteSize", w.engine.types.Vector2.new(390, 700))
				detector.DragContinue:Fire(w.engine.types.Vector2.new(10000, 200))
				Verify.expect((w.width:peek())):toBe(240)
				w.stop()
			end,
		})
		verifyHarness:case("applies the final virtual cursor drag position without a continue event", {
			id = "native_navigation_split_view::native split navigation::applies the final virtual cursor drag position without a continue event",
			run = function()
				local w = world()
				w.engine.environment.poke(w.input, "PreferredInput", w.engine.types.Enum.PreferredInput.Gamepad)
				w.gui.SelectedObject = find(w.root, "File")
				w.engine.environment.poke(w.gamepad, "GamepadCursorEnabled", true)
				local detector = find(w.root, "UIDragDetector")
				Verify.expect(detector.Enabled):toBe(true)
				Verify.expect(w.gui.SelectedObject):toBe(nil)
				detector.DragStart:Fire(w.engine.types.Vector2.new(360, 200))
				detector.DragEnd:Fire(w.engine.types.Vector2.new(460, 200))
				Verify.expect((w.width:peek())):toBe(460)
				detector.DragContinue:Fire(w.engine.types.Vector2.new(500, 200))
				Verify.expect((w.width:peek())):toBe(460)
				w.stop()
			end,
		})
		verifyHarness:case("keeps the divider pointer-only and preserves focus across pane changes", {
			id = "native_navigation_split_view::native split navigation::pointer-only divider",
			run = function()
				local w = world()
				local resize = find(w.root, "Resize")
				Verify.expect(resize.Selectable):toBe(false)
				Verify.expect((resize:GetAttribute("FacetFocusPart"))):toBe("Grip")
				Verify.expect((resize:GetAttribute("axis"))):toBe(nil)
				Verify.expect(find(resize, "Grip").Selectable):toBe(false)
				Verify.expect(find(resize, "Grip").Active):toBe(false)
				Verify.expect(find(resize, "Grip").ClassName):toBe("Frame")
				Verify.expect(find(resize, "UIDragDetector").CursorIcon):toBe("rbxasset://SystemCursors/SizeEW")
				local file, inspector = find(w.root, "File"), find(w.root, "Inspector")
				local preferred = w.engine.types.Enum.PreferredInput
				for _, mode in { preferred.KeyboardAndMouse, preferred.Gamepad } do
					w.engine.environment.poke(w.input, "PreferredInput", mode)
					w.gui.SelectedObject = file
					w.gui.SelectedObject = inspector
					Verify.expect(w.gui.SelectedObject ~= nil):toBeTrueWith(mode.Name .. " detail focus")
					Verify.expect(w.gui.SelectedObject):toBe(inspector)
					w.gui.SelectedObject = file
					Verify.expect(w.gui.SelectedObject):toBe(file)
					Verify.expect(resize.Selectable):toBe(false)
				end
				w.engine.environment.poke(w.input, "PreferredInput", preferred.Touch)
				Verify.expect(resize.Selectable):toBe(false)
				for _, child in w.screen:GetDescendants() do
					if child:IsA("InputAction") then
						Verify.expect(child.Name == "Increase" or child.Name == "Decrease"):toBe(false)
					end
				end
				Verify.expect((w.width:peek())):toBe(360)
				w.shown:set(false)
				Verify.expect(resize.Visible):toBe(false)
				Verify.expect(find(w.root, "Sidebar").Size.X.Scale):toBe(1)
				w.stop()
			end,
		})
	end)
end
