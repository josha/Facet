--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
local Panes = require(game:GetService("ReplicatedStorage").FacetLive.parts.navigation_split_view_panes)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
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
type SplitValue = { root: GuiObject, layer: Instance, width: number }
local cases: { Case } = {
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

return Kit.joined({ Panes.cases, cases })
