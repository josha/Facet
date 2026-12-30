--!strict
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ViewingDistance = typeof(require("@repo/examples/types").ViewingDistance)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type VectorSource = typeof(require("@repo/src/vendor/compose/src/core").formula(function(): Vector2
	return Vector2.zero
end))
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
local function workbench(context: ExampleContext): Workbench
	return require(game.ReplicatedStorage.FacetScenarios.collection_workbench).build(context)
end
local GuiService = game:GetService("GuiService")
local function part(root: Instance, name: string): GuiObject
	local node = root:FindFirstChild(name)
	assert(node and node:IsA("GuiObject"), "no " .. name)
	return node
end
type SplitDevice = { name: string, size: Vector2, distance: ViewingDistance, input: string }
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
}

return { cases = cases }
