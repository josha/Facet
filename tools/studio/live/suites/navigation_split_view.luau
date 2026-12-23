--!strict
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ViewingDistance = typeof(require("@repo/examples/types").ViewingDistance)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveModule = typeof(require("@repo/tools/studio/live"))
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type StringCell = typeof(require("@repo/tools/typecheck/aliases").StringCell)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type VectorCell = typeof(require("@repo/tools/typecheck/aliases").VectorCell)
type NavigationEntry = typeof(require("@repo/tools/typecheck/aliases").NavigationEntry)
type PathCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ NavigationEntry }>>({}))
type VectorSource = typeof(require("@repo/src/vendor/compose/src/core").formula(function(): Vector2
	return Vector2.zero
end))
type CompactColumnCell = typeof(require("@repo/src/vendor/compose/src/core").cell<<"sidebar" | "detail">>("sidebar"))
type WorkbenchPath = typeof(require("@repo/src/vendor/compose/src/core").cell<<{ { id: string, value: string? } }>>({}))
type Workbench = {
	read screen: () -> Instance,
	read model: {
		read transfers: BooleanCell,
		read linked: BooleanCell,
		read path: WorkbenchPath,
		read linkedPath: WorkbenchPath,
	}?,
}
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type ExampleContext = typeof(require("@repo/examples/types").Context)
type StackProps = typeof(require("@repo/tools/typecheck/aliases").StackProps)
type FrameProps = typeof(require("@repo/tools/typecheck/aliases").FrameProps)
local function workbench(context: ExampleContext): Workbench
	return require(game.ReplicatedStorage.FacetScenarios.collection_workbench).build(context)
end
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local function api(command: string, argument: unknown?): ShowcaseReport
	local live = (require :: (Instance) -> { invoke: (Instance, string, unknown?) -> ShowcaseReport })(
		game:GetService("ReplicatedStorage"):WaitForChild("FacetLive")
	)
	return live.invoke(workspace:WaitForChild("FacetShowcaseAPI"), command, argument)
end
type ShowcaseReport = typeof(require("@repo/tools/typecheck/live").ShowcaseReport)
local function part(root: Instance, name: string): GuiObject
	local node = root:FindFirstChild(name)
	assert(node and node:IsA("GuiObject"), "no " .. name)
	return node
end
type MotionFrame = { at: number, band: number?, list: number?, board: number? }
type SplitDevice = { name: string, size: Vector2, distance: ViewingDistance, input: string }
type SplitValue = { root: GuiObject, layer: Instance, width: number }
local cases: { Case } = {
	{
		id = "files-pane-navigation",
		contracts = {},
		run = function(t: LiveTest)
			for _, width in { 1000, 390 } do
				local built: Workbench
				local stage = t.mount(
					function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
						built = workbench(t.context(UI, Host, C, env))
						assert(built.model).linked:set(true)
						return built.screen()
					end,
					{ size = Vector2.new(width, 700), frames = 30 }
				)
				local views = assert(t.find(stage, "Views"))
				local linked = t.get(stage, "LinkedView", "Frame")
				local linkedTable = t.find(linked, "linked")
				local folders = assert(t.find(stage, "Folders"))
				local at, size = linked.AbsolutePosition, linked.AbsoluteSize
				local divider = views:FindFirstChild("Resize")
				assert(divider and divider:IsA("GuiObject"))
				local dividerAt = divider.AbsolutePosition
				local primary = assert(t.find(stage, "primary"))
				local row = assert(t.find(primary, "environments"))
				local hit = t.get(row, "RowHit", "TextButton")
				t.check(width .. " folder is visible", t.visible(hit) == true and t.clipped(hit) ~= nil)
				local point = hit.AbsolutePosition + hit.AbsoluteSize / 2 + GuiService:GetGuiInset()
				local virtual = game:GetService("UserInputService"):CreateVirtualInput()
				assert(virtual:IsA("VirtualInput"))
				virtual:SendMousePosition(point)
				for _ = 1, 2 do
					virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, true)
					t.settle(1)
					virtual:SendMouseButton(point, Enum.UserInputType.MouseButton1, false)
					t.settle(1)
				end
				local steady = true
				for _ = 1, 45 do
					t.settle(1)
					steady = steady
						and t.find(stage, "Views") == views
						and t.find(stage, "LinkedView") == linked
						and t.find(linked, "linked") == linkedTable
						and linked.AbsolutePosition == at
						and linked.AbsoluteSize == size
						and divider.AbsolutePosition == dividerAt
				end
				t.check(width .. " opens primary folder", #assert(built.model).path:peek() == 1)
				t.check(width .. " linked history stays at root", #assert(built.model).linkedPath:peek() == 0)
				t.check(width .. " split and linked pane stay still throughout motion", steady)
				t.check(
					width .. " stack belongs to primary pane",
					folders:IsDescendantOf(assert(views:FindFirstChild("Sidebar")))
				)
				t.cleanup()
			end
		end,
	},
	{
		id = "files-grid-action-bounds",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				local stage = t.mount(
					function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
						local context = t.context(UI, Host, C, env)
						local built: Workbench = workbench(context)
						return built.screen()
					end,
					{
						theme = theme.package,
						size = Vector2.new(393, 844),
						environment = { preferredInput = "Touch", viewportSize = Vector2.new(393, 844) },
					}
				)
				local menu = t.as(t.find(stage, "ViewOptions"), "Frame")
				t.check(theme.name .. " view choices stay visible", t.visible(menu) and t.find(stage, "Filters") == nil)
				t.inside(theme.name .. " Views button bounds", menu, stage)
				local count = 0
				for _, button in t.all(stage, "CellActions") do
					if not t.as(button, "TextButton").Visible then
						continue
					end
					local cell = t.as(assert(t.as(button.Parent, "Frame"):FindFirstChild("FileCell", true)), "Frame")
					if not cell then
						continue
					end
					count += 1
					local label = theme.name .. " card " .. count
					t.inside(label .. " action stays inside", t.as(button, "TextButton"), t.as(button.Parent, "Frame"))
					t.near(
						label .. " content keeps full width",
						cell.AbsoluteSize.X,
						t.as(t.as(button, "GuiObject").Parent, "GuiObject").AbsoluteSize.X
					)
					t.check(
						label .. " content clears action",
						cell.AbsolutePosition.Y + cell.AbsoluteSize.Y
							<= t.as(button, "TextButton").AbsolutePosition.Y + 0.5
					)
				end
				t.check(theme.name .. " checked editable tiles", count >= 2)
			end
		end,
	},
	{
		id = "resize-options",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				for _, axis in { "x", "y" } do
					local C = t.Facet.Compose
					local resizable, always = C.cell(true), C.cell(true)
					local stage = t.mount(function(UI: FacetControls)
						return UI.NavigationSplitView {
							Name = "OptionsSplit",
							axis = axis,
							resizable = resizable,
							alwaysShowResizeHandle = always,
							sidebar = function()
								return UI.Button { Name = "Source", label = "Files" }
							end,
							detail = function()
								return UI.Button { Name = "Result", label = "Inbox" }
							end,
						}
					end, {
						theme = theme.package,
						size = Vector2.new(1000, 640),
						environment = { viewingDistance = "near", preferredInput = "KeyboardAndMouse" },
					})
					local root = t.get(stage, "OptionsSplit", "Frame")
					local name = theme.name .. axis
					t.check(name .. " persistent grip", part(part(part(root, "Resize"), "Grip"), "Pill").Visible)
					t.inside(name .. " grip bounds", part(part(root, "Resize"), "Grip"), part(root, "Resize"))
					GuiService.SelectedObject = t.get(part(root, "Sidebar"), "Source", "TextButton")
					GuiService.SelectedObject = part(root, "Resize")
					resizable:set(false)
					t.settle()
					t.check(
						name .. " disabled input",
						not part(root, "Resize").Selectable
							and not part(root, "Resize").Active
							and not assert(part(root, "Resize"):FindFirstChildWhichIsA("UIDragDetector")).Enabled
					)
					t.check(name .. " disabled grip", not part(part(root, "Resize"), "Grip").Visible)
					t.check(name .. " focus leaves divider", GuiService.SelectedObject ~= part(root, "Resize"))
					t.near(
						name .. " thin separator",
						if axis == "x" then part(root, "Resize").AbsoluteSize.X else part(root, "Resize").AbsoluteSize.Y,
						1
					)
					GuiService.SelectedObject = t.get(part(root, "Detail"), "Result", "TextButton")
					t.check(
						name .. " direct pane traversal",
						GuiService.SelectedObject == t.find(part(root, "Detail"), "Result")
					)
					resizable:set(true)
					t.settle()
					t.check(
						name .. " resizing restored",
						not part(root, "Resize").Selectable
							and part(part(root, "Resize"), "Grip").Visible
							and assert(part(root, "Resize"):FindFirstChildWhichIsA("UIDragDetector")).Enabled
					)
				end
			end
		end,
	},
	{
		id = "files-editor-first-focus",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				if theme.name ~= "Neutral" and theme.name ~= "fantasy_parchment" then
					continue
				end
				local stage = t.mount(
					function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
						local context = t.context(UI, Host, C, env)
						local built: Workbench = workbench(context)
						assert(built.model).linked:set(true)
						assert(built.model).transfers:set(true)
						return built.screen()
					end,
					{ theme = theme.package, size = Vector2.new(1340, 850) }
				)
				local editor = t.get(assert(t.find(stage, "PrimaryView")), "Rename", "Frame")
				t.check(theme.name .. " starts without a field", editor:FindFirstChildWhichIsA("TextBox", true) == nil)
				require(game.ReplicatedStorage.Facet.ui.activation).edits(editor)[1].onActivate()
				t.settle()
				local field = editor:FindFirstChildWhichIsA("TextBox", true)
				t.check(
					theme.name .. " first edit stays open",
					part(editor, "EditorHost").Visible and not part(editor, "Value").Visible
				)
				t.check(
					theme.name .. " first edit owns native focus",
					assert(field):IsFocused() and GuiService.SelectedObject == field
				)
				assert(field):ReleaseFocus(false)
				t.settle()
				t.check(
					theme.name .. " closing keeps the editor",
					editor:FindFirstChildWhichIsA("TextBox", true) == field
				)
				t.check(theme.name .. " closing restores row focus", GuiService.SelectedObject ~= field)
			end
		end,
	},
	{
		id = "inline-editor-retention",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				if theme.name ~= "Neutral" and theme.name ~= "fantasy_parchment" then
					continue
				end
				local Compose = t.Facet.Compose
				local editing, input = Compose.cell(false), Compose.cell("KeyboardAndMouse")
				local editor: GuiObject
				local stage = t.mount(function(UI: FacetControls)
					editor = UI.CellEditor {
						editor = "text",
						value = "A long file name for the linked view",
						editing = editing,
						onChange = function() end,
					}
					return editor
				end, {
					theme = theme.package,
					size = Vector2.new(240, 100),
					environment = { preferredInput = input },
				})
				t.settle()
				t.check(
					theme.name .. " display has no native editor",
					editor:FindFirstChildWhichIsA("TextBox", true) == nil
				)
				local field: TextBox?
				for _, kind in { "KeyboardAndMouse", "Touch", "Gamepad" } do
					input:set(kind)
					t.settle()
					local height = editor.AbsoluteSize.Y
					editing:set(true)
					t.settle()
					local current = editor:FindFirstChildWhichIsA("TextBox", true)
					t.check(theme.name .. kind .. " mounts editor", current ~= nil)
					t.check(theme.name .. kind .. " retains editor", field == nil or field == current)
					field = current
					t.near(theme.name .. kind .. " editing height", editor.AbsoluteSize.Y, height)
					t.inside(theme.name .. kind .. " field inside cell", assert(current), editor)
					editing:set(false)
					t.settle()
					t.near(theme.name .. kind .. " display height", editor.AbsoluteSize.Y, height)
					t.check(
						theme.name .. kind .. " field retained after editing",
						editor:FindFirstChildWhichIsA("TextBox", true) == field
					)
					t.inside(theme.name .. kind .. " cell inside viewport", editor, stage)
				end
			end
		end,
	},
	{
		id = "three-pane-layout",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				if theme.name ~= "Neutral" and theme.name ~= "fantasy_parchment" then
					continue
				end
				local Compose = t.Facet.Compose
				local size, distance, input =
					Compose.cell(Vector2.new(1340, 850)),
					Compose.cell<<ViewingDistance>>("near"),
					Compose.cell("KeyboardAndMouse")
				local stage = t.mount(
					function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
						local context = t.context(UI, Host, C, env)
						local built: Workbench = workbench(context)
						assert(built.model).linked:set(true)
						assert(built.model).transfers:set(true)
						return built.screen()
					end,
					{
						theme = theme.package,
						size = size,
						environment = { viewingDistance = distance, preferredInput = input },
					}
				)
				local outer, inner = t.get(stage, "Views", "Frame"), t.get(stage, "PrimaryViews", "Frame")
				local files, inbox, linked =
					assert(t.find(stage, "PrimaryView")),
					assert(t.find(stage, "InboxView")),
					assert(t.find(stage, "LinkedView"))
				local devices: { SplitDevice } = {
					{
						name = "desktop",
						size = Vector2.new(1340, 850),
						distance = "near",
						input = "KeyboardAndMouse",
					},
					{ name = "tablet", size = Vector2.new(1024, 768), distance = "near", input = "Touch" },
					{ name = "phone", size = Vector2.new(390, 844), distance = "near", input = "Touch" },
					{ name = "landscape", size = Vector2.new(844, 390), distance = "near", input = "Touch" },
					{ name = "console", size = Vector2.new(1920, 1080), distance = "ten-foot", input = "Gamepad" },
				}
				for _, device in devices do
					size:set(device.size)
					distance:set(device.distance)
					input:set(device.input)
					t.settle(12)
					local label = theme.name .. " " .. device.name
					for _, split in { outer, inner } do
						local collapsed = split:GetAttribute("FacetSplitCollapsed")
						t.check(
							label .. " divider matches layout " .. split.Name,
							part(split, "Resize").Visible == not collapsed
						)
						for _, pane in { part(split, "Sidebar"), part(split, "Detail") } do
							if pane.Visible then
								t.inside(label .. " pane bounds " .. split.Name .. pane.Name, pane, split)
							end
						end
					end
					if device.name == "desktop" then
						t.check(
							label .. " all three visible",
							t.visible(files) and t.visible(inbox) and t.visible(linked)
						)
					elseif device.name == "phone" or device.name == "console" then
						t.check(
							label .. " both splits collapse",
							outer:GetAttribute("FacetSplitCollapsed") == true
								and inner:GetAttribute("FacetSplitCollapsed") == true
						)
					end
					t.check(
						label .. " panes retained",
						t.find(stage, "PrimaryView") == files
							and t.find(stage, "InboxView") == inbox
							and t.find(stage, "LinkedView") == linked
					)
				end
			end
		end,
	},
	{
		id = "stacked-layout-and-retention",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				local C = t.Facet.Compose
				local size, height, column = C.cell(Vector2.new(900, 640)), C.cell(240), C.cell("sidebar")
				local stage = t.mount(function(UI: FacetControls)
					return UI.NavigationSplitView {
						Name = "Stacked",
						axis = "y",
						sidebarHeight = height,
						preferredCompactColumn = column,
						sidebar = function()
							return UI.Button { Name = "TopItem", label = "Files" }
						end,
						detail = function()
							return UI.Button { Name = "BottomItem", label = "Inbox" }
						end,
					}
				end, { theme = theme.package, size = size, environment = { viewingDistance = "near" } })
				local root = t.get(stage, "Stacked", "Frame")
				local top, bottom = part(root, "Sidebar"), part(root, "Detail")
				t.check(
					theme.name .. " stacked panes visible",
					top.Visible and bottom.Visible and part(root, "Resize").Visible
				)
				t.near(theme.name .. " top height", top.AbsoluteSize.Y, 240)
				t.inside(theme.name .. " top bounds", top, root)
				t.inside(theme.name .. " bottom bounds", bottom, root)
				t.check(
					theme.name .. " stacked panes do not overlap",
					top.AbsolutePosition.Y + top.AbsoluteSize.Y <= part(root, "Resize").AbsolutePosition.Y
						and part(root, "Resize").AbsolutePosition.Y + part(root, "Resize").AbsoluteSize.Y
							<= bottom.AbsolutePosition.Y
				)
				t.check(
					theme.name .. " horizontal focus grip",
					part(part(root, "Resize"), "Grip").AbsoluteSize.X
						> part(part(root, "Resize"), "Grip").AbsoluteSize.Y
				)
				size:set(Vector2.new(390, 640))
				t.settle(20)
				t.check(
					theme.name .. " portrait keeps stacked panes",
					not root:GetAttribute("FacetSplitCollapsed") == true
				)
				height:set(10000)
				t.settle(20)
				t.check(theme.name .. " bottom keeps minimum height", bottom.AbsoluteSize.Y >= 120)
				size:set(Vector2.new(844, 310))
				t.settle(20)
				t.check(
					theme.name .. " short panes still fit",
					top.Visible and bottom.Visible and part(root, "Resize").Visible
				)
				t.check(
					theme.name .. " short panes keep minimums",
					top.AbsoluteSize.Y >= 120 and bottom.AbsoluteSize.Y >= 120
				)
				column:set("detail")
				size:set(Vector2.new(844, 230))
				t.settle(20)
				t.check(
					theme.name .. " short layout collapses",
					root:GetAttribute("FacetSplitCollapsed") == true
						and not top.Visible
						and bottom.Visible
						and not part(root, "Resize").Visible
				)
				size:set(Vector2.new(900, 640))
				t.settle(20)
				t.check(
					theme.name .. " stacked panes retained",
					part(root, "Sidebar") == top and part(root, "Detail") == bottom and top.Visible and bottom.Visible
				)
			end
		end,
	},
	{
		id = "geometry-feedback",
		contracts = {},
		run = function(t: LiveTest)
			local node: Frame
			local size: VectorSource
			t.mount(function(_UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env: LiveEnvironment)
				node = Host.Frame { Size = UDim2.fromOffset(100, 40) }
				size = env.runtime.observe(node, "AbsoluteSize") :: VectorSource
				Compose.watch(function(use: Use)
					local width = use(size).X
					if width > 0 and width < 200 then
						node.Size = UDim2.fromOffset(width + 1, 40)
					end
				end)
				return node
			end)
			t.settle(220)
			t.check("feedback survives the deferred callback depth limit", (size:peek() :: Vector2).X == 200)
			node.Size = UDim2.fromOffset(240, 40)
			t.settle()
			t.check("geometry still updates after feedback", (size:peek() :: Vector2).X == 240)
		end,
	},
	{
		id = "geometry-publication",
		contracts = {},
		run = function(t: LiveTest)
			local first: Frame
			local second: Frame
			local firstSize: VectorSource
			local secondSize: VectorSource
			local shown: BooleanCell
			local runs, lastFirst, lastSecond = 0, 0, 0
			local order: { string } = {}
			t.mount(function(_UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env: LiveEnvironment)
				shown = Compose.cell(true)
				return Host.Frame {
					Size = UDim2.fromScale(1, 1),
					Compose.show(shown, function()
						first = Host.Frame { Size = UDim2.fromOffset(100, 40) }
						second = Host.Frame { Size = UDim2.fromOffset(200, 40) }
						local observation = assert(env.runtime.host.observation)
						local read = observation.readProperty
						observation.readProperty = function(node, property: string)
							if (node == first or node == second) and property == "AbsoluteSize" then
								table.insert(order, "read")
							end
							return read(node, property)
						end
						Compose.cleanup(function()
							observation.readProperty = read
						end)
						firstSize = env.runtime.observe(first, "AbsoluteSize", { frame = true }) :: VectorSource
						secondSize = env.runtime.observe(second, "AbsoluteSize", { frame = true }) :: VectorSource
						local other = t.Facet.Roblox.createRuntime()
						local subscriber = Compose.createRootOwner(function()
							Compose.watch(function(use: Use)
								use(firstSize)
								use(secondSize)
								table.insert(order, "publish")
							end)
						end, other.reactor)
						Compose.cleanup(function()
							subscriber.dispose()
							other:dispose()
						end)
						t.check(
							"initial geometry uses the native snapshot",
							(firstSize:peek() :: Vector2) == first.AbsoluteSize
								and (secondSize:peek() :: Vector2) == second.AbsoluteSize
						)
						Compose.watch(function(use: Use)
							runs += 1
							lastFirst, lastSecond = use(firstSize).X, use(secondSize).X
						end)
						return Host.Frame { first, second }
					end),
				}
			end)
			t.check("initial geometry is published", lastFirst == 100 and lastSecond == 200)
			local before = runs
			table.clear(order)
			first.Size = UDim2.fromOffset(150, 40)
			second.Size = UDim2.fromOffset(250, 40)
			t.check("native geometry changed", first.AbsoluteSize.X == 150 and second.AbsoluteSize.X == 250)
			first.Size = UDim2.fromOffset(175, 40)
			t.check("native geometry changed again", first.AbsoluteSize.X == 175)
			t.check("layout dispatch does not run bindings", runs == before)
			t.settle()
			t.check(
				"reads geometry before publishing to another reactor",
				order[1] == "read" and order[2] == "read" and order[3] == "publish"
			)
			t.check("geometry publishes together once", runs == before + 1 and lastFirst == 175 and lastSecond == 250)
			first.Size = UDim2.fromOffset(180, 40)
			t.check("disposal has a pending measurement", first.AbsoluteSize.X == 180)
			shown:set(false)
			before = runs
			t.settle()
			t.check("disposed geometry does not publish", runs == before and (firstSize:peek() :: Vector2).X == 175)
		end,
	},
	{
		id = "split-layout-and-retention",
		contracts = {},
		run = function(t: LiveTest)
			for _, theme in t.themes do
				local width: NumberCell
				local column: CompactColumnCell
				local size: VectorCell
				local distance: StringCell
				local shown: BooleanCell
				local count = 0
				local stage = t.mount(
					function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
						width, column, shown =
							Compose.cell(360), Compose.cell<<"sidebar" | "detail">>("sidebar"), Compose.cell(true)
						size, distance = Compose.cell(Vector2.new(1000, 600)), Compose.cell("near")
						return UI.NavigationSplitView {
							Name = "Split",
							sidebarWidth = width,
							preferredCompactColumn = column,
							detailVisible = shown,
							Size = function(use: Use)
								local s = use(size)
								return UDim2.fromOffset(s.X, s.Y)
							end,
							sidebar = function()
								count += 1
								return UI.Button { Name = "Source", label = "Files" }
							end,
							detail = function()
								count += 1
								return UI.Button { Name = "Result", label = "Linked files" }
							end,
						}
					end,
					{ theme = theme.package, size = Vector2.new(1100, 800), environment = { viewingDistance = "near" } }
				)
				local root = t.get(stage, "Split", "Frame")
				local sidebar, detail = part(root, "Sidebar"), part(root, "Detail")
				t.near(theme.name .. " initial sidebar", sidebar.AbsoluteSize.X, 360)
				width:set(10000)
				t.settle()
				t.near(theme.name .. " max width", sidebar.AbsoluteSize.X, 600)
				t.check(theme.name .. " detail minimum", detail.AbsoluteSize.X >= 320)
				size:set(Vector2.new(640, 360))
				t.settle()
				t.check(
					theme.name .. " landscape panes still fit",
					sidebar.Visible and detail.Visible and part(root, "Resize").Visible
				)
				t.check(
					theme.name .. " landscape pane minimums",
					sidebar.AbsoluteSize.X >= 240 and detail.AbsoluteSize.X >= 320
				)
				t.inside(theme.name .. " landscape sidebar bounds", sidebar, root)
				t.inside(theme.name .. " landscape detail bounds", detail, root)
				column:set("detail")
				size:set(Vector2.new(390, 650))
				t.settle()
				t.check(
					theme.name .. " compact detail only",
					not sidebar.Visible and detail.Visible and not part(root, "Resize").Visible
				)
				t.inside(theme.name .. " compact detail bounds", detail, root)
				column:set("sidebar")
				t.settle()
				t.check(theme.name .. " compact sidebar only", sidebar.Visible and not detail.Visible)
				size:set(Vector2.new(1000, 600))
				t.settle()
				t.check(
					theme.name .. " retained panes",
					part(root, "Sidebar") == sidebar and part(root, "Detail") == detail and count == 2
				)
				t.check(
					theme.name .. " divider focus part",
					part(root, "Resize"):GetAttribute("FacetFocusPart") == "Grip"
						and not part(part(root, "Resize"), "Grip").Selectable
						and not part(part(root, "Resize"), "Grip").Active
						and part(part(root, "Resize"), "Grip"):IsA("Frame")
				)
				shown:set(false)
				t.settle()
				t.near(theme.name .. " single pane fills", sidebar.AbsoluteSize.X, root.AbsoluteSize.X)
			end
		end,
	},
	{
		id = "files-theme-bounds",
		contracts = {},
		run = function(t: LiveTest)
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, C: ComposeModule, env: LiveEnvironment)
				local context = t.context(UI, Host, C, env)
				local built: Workbench = workbench(context)
				assert(built.model).linked:set(true)
				return built.screen()
			end, { size = Vector2.new(1340, 850), environment = { preferredInput = "Touch" }, frames = 20 })
			t.settle(20)
			local root = t.maybe(t.find(stage, "Views"), "Frame")
			t.check("Files uses NavigationSplitView", root ~= nil and root:GetAttribute("FacetSplitCollapsed") ~= nil)
			if not root then
				return
			end
			local detail = t.maybe(root:FindFirstChild("Detail"), "Frame")
			t.check("linked detail exists", detail ~= nil)
			if not detail then
				return
			end
			t.inside("detail stays inside split", detail, root)
			local checked = 0
			for _, button in detail:GetDescendants() do
				if button.Name ~= "CellActions" or not button:IsA("GuiObject") or not button.Visible then
					continue
				end
				local details = t.maybe(
					t.as(t.as(button, "GuiObject").Parent, "GuiObject"):FindFirstChild("FileCell", true),
					"Frame"
				)
				if details and details:IsA("GuiObject") and details.Visible then
					checked += 1
					t.check(
						"row actions do not cover details " .. checked,
						details.AbsolutePosition.X + details.AbsoluteSize.X <= button.AbsolutePosition.X + 0.5
					)
					t.inside("row actions stay inside row " .. checked, button, t.as(button.Parent, "Frame"))
				end
			end
			t.check("checked compact row actions", checked > 0)
		end,
	},
	{
		id = "files-linked-input",
		contracts = {},
		keepGallery = true,
		setup = function(t: LiveTest)
			api("show", "files")
			t.settle(20)
			local layer = Players.LocalPlayer.PlayerGui:WaitForChild("FacetGallery")
			local root = t.get(layer, "Views", "GuiObject")
			t.check("Files uses NavigationSplitView", root:GetAttribute("FacetSplitCollapsed") ~= nil)
			return { root = root, layer = layer, width = 360 }
		end,
		steps = {
			wide = function(t: LiveTest, s: SplitValue)
				t.check(
					"linked columns are visible",
					part(s.root, "Sidebar").Visible
						and part(s.root, "Detail").Visible
						and part(s.root, "Resize").Visible
				)
				t.inside("sidebar bounds", part(s.root, "Sidebar"), s.root)
				t.inside("detail bounds", part(s.root, "Detail"), s.root)
				s.width = part(s.root, "Sidebar").AbsoluteSize.X
			end,
			resized = function(t: LiveTest, s: SplitValue)
				t.check(
					"real input resized the split",
					math.abs(s.width - part(s.root, "Sidebar").AbsoluteSize.X) >= 8,
					{ before = s.width, after = part(s.root, "Sidebar").AbsoluteSize.X }
				)
				t.check("divider stays pointer-only", not part(s.root, "Resize").Selectable)
			end,
			divider = function(t: LiveTest, s: SplitValue)
				t.check(
					"pane crossing enters detail",
					GuiService.SelectedObject ~= nil
						and GuiService.SelectedObject:IsDescendantOf(part(s.root, "Detail")),
					GuiService.SelectedObject
				)
				t.check("ring targets grip", part(s.root, "Resize"):GetAttribute("FacetFocusPart") == "Grip")
			end,
			compact = function(t: LiveTest, s: SplitValue)
				t.check("collapsed", s.root:GetAttribute("FacetSplitCollapsed") == true)
				t.check(
					"only detail shown",
					part(s.root, "Detail").Visible
						and not part(s.root, "Sidebar").Visible
						and not part(s.root, "Resize").Visible
				)
				t.check("Back available", t.find(s.root, "Back") ~= nil)
			end,
			back = function(t: LiveTest, s: SplitValue)
				t.check("Back shows source", part(s.root, "Sidebar").Visible and not part(s.root, "Detail").Visible)
				local selected = GuiService.SelectedObject
				t.check(
					"Back restores sidebar focus",
					selected ~= nil and selected:IsDescendantOf(part(s.root, "Sidebar"))
				)
				t.check("can reopen linked view", t.find(s.root, "ShowDetail") ~= nil)
				t.check(
					"folder root has no Back",
					not t.find(assert(t.find(part(s.root, "Sidebar"), "Folders")), "Back")
				)
			end,
		},
	},
	{
		id = "compact-zoom-chrome-motion",
		contracts = {},
		run = function(t: LiveTest)
			local RunService = game:GetService("RunService")
			local path: PathCell
			local column: CompactColumnCell
			local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
				path = Compose.cell({})
				column = Compose.cell<<"sidebar" | "detail">>("sidebar")
				local function Sidebar(): Instance
					local props: StackProps = { Name = "List", width = "fill" }
					for index = 1, 12 do
						props[#props + 1] = UI.Button { Name = "Row" .. index, label = "Game " .. index }
					end
					return UI.VStack(props)
				end
				local function Board(): Instance
					local spin = os.clock()
					while os.clock() - spin < 0.25 do
					end
					local props: FrameProps = {
						Name = "Board",
						Size = UDim2.fromScale(1, 1),
						Host.UIGridLayout { CellSize = UDim2.fromOffset(16, 16) },
					}
					for index = 1, 400 do
						props[#props + 1] = Host.TextLabel { Text = tostring(index), Size = UDim2.fromOffset(16, 16) }
					end
					return Host.Frame(props)
				end
				local function Play(): Instance
					return UI.NavigationSplitView {
						Name = "GamesSplit",
						transition = { scale = true },
						sidebar = Sidebar,
						detail = function(): Instance
							return UI.NavigationStack {
								Name = "Matches",
								chrome = "hidden",
								transition = { scale = true },
								path = path,
								root = {
									content = function()
										return UI.Text { text = "Choose a game" }
									end,
								},
								destinations = { game = { content = Board } },
								Size = UDim2.fromScale(1, 1),
							}
						end,
						detailVisible = function(use: Use): boolean
							return #use(path) > 0
						end,
						preferredCompactColumn = column,
						detailLabel = "Selected game",
					}
				end
				return UI.TabView {
					Name = "HomeTabs",
					selection = Compose.cell("play"),
					style = "sidebarAdaptable",
					controlSize = "large",
					placement = function(use: Use): "none" | "bottomBar"
						return if #use(path) > 0 then "none" else "bottomBar"
					end,
					tabs = {
						{ id = "play", label = "Games", icon = "view.grid", content = Play },
						{
							id = "profile",
							label = "Profile",
							icon = "person",
							content = function()
								return UI.Text { text = "Profile" }
							end,
						},
					},
					Size = UDim2.fromScale(1, 1),
				}
			end, { size = Vector2.new(390, 760), motionLevel = "normal" })
			t.settle(30)
			local band = t.get(stage, "TabBand", "GuiObject")
			local list = t.get(stage, "List", "GuiBase2d")
			local rest, height = band.AbsolutePosition.Y, list.AbsoluteSize.Y
			local function record(seconds: number): { MotionFrame }
				local frames: { MotionFrame } = {}
				local started = os.clock()
				local connection = RunService.RenderStepped:Connect(function()
					local board = stage:FindFirstChild("Board", true)
					local group = if board then board:FindFirstAncestorWhichIsA("CanvasGroup") else nil
					local sidebar = list:FindFirstAncestor("Sidebar") :: GuiObject?
					table.insert(frames, {
						at = os.clock() - started,
						band = if band.Visible and t.get(stage, "Tabs", "GuiObject").Visible
							then band.AbsolutePosition.Y
							else nil,
						list = if sidebar and sidebar.Visible then list.AbsoluteSize.Y else nil,
						board = if group then group.GroupTransparency else nil,
					})
				end)
				t.settle(math.ceil(seconds * 60))
				connection:Disconnect()
				return frames
			end
			local function span(frames: { MotionFrame }, inside: (MotionFrame) -> boolean): number
				local first: number? = nil
				local last: number? = nil
				for _, frame in frames do
					if inside(frame) then
						first = first or frame.at
						last = frame.at
					end
				end
				return if first and last then last - first else 0
			end
			local function largestStep(frames: { MotionFrame }): number
				local largest = 0
				local previous: number? = nil
				for _, frame in frames do
					if frame.band and previous then
						largest = math.max(largest, math.abs(frame.band - previous))
					end
					previous = frame.band or previous
				end
				return largest
			end
			path:set({ { id = "game", value = 1 } })
			column:set("detail")
			local opened = record(1)
			local travel = 0
			for _, frame in opened do
				if frame.band then
					travel = math.max(travel, frame.band - rest)
				end
				if frame.list then
					t.near("open keeps the leaving list height", frame.list, height, 0.5)
				end
			end
			t.check("open slides the tab bar out", travel > 0, travel)
			t.check(
				"open moves the bar in steps",
				largestStep(opened) <= travel * 0.5,
				{ step = largestStep(opened), travel = travel }
			)
			t.check("open fades the board in over most of its duration", span(opened, function(frame)
				return frame.board ~= nil and frame.board > 0 and frame.board < 1
			end) >= 0.15)
			path:set({})
			column:set("sidebar")
			local closed = record(1)
			t.check("close slides the bar back in steps", largestStep(closed) <= travel * 0.5, largestStep(closed))
			t.near("close returns the bar to rest", band.AbsolutePosition.Y, rest, 0.5)
			t.check("close fades the board out over most of its duration", span(closed, function(frame)
				return frame.board ~= nil and frame.board > 0 and frame.board < 1
			end) >= 0.15)
			t.check("close leaves no board behind", stage:FindFirstChild("Board", true) == nil)
			t.near("close restores the list height", list.AbsoluteSize.Y, height, 0.5)
		end,
	},
}

return cases
