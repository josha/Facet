--!strict
type LiveEnvironment = typeof(require("@repo/tools/typecheck/live").MountEnvironment)
type LiveTheme = typeof(require("@repo/tools/typecheck/live").ThemePackage)
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type AlertAction = typeof(require("@repo/tools/typecheck/aliases").AlertAction)
type NumberCell = typeof(require("@repo/tools/typecheck/aliases").NumberCell)
type IdReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").IdReadOnlyValue)
type NumberReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").NumberReadOnlyValue)
type Built = (() -> unknown) | { screen: () -> unknown }
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = <T>(ReadOnlyValue<T>) -> T
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")

type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, { id = id, contracts = contracts, run = run })
end

local function visibleNamed(t: LiveTest, root: Instance, name: string): GuiObject?
	for _, node in root:GetDescendants() do
		if node.Name == name and node:IsA("GuiObject") and t.visible(node) then
			return node
		end
	end
	return nil
end

local function box(Host: RobloxHost, name: string, w: number, h: number, extra: { [string]: unknown }?): Frame
	local props: { [string]: unknown } = { Name = name, Size = UDim2.fromOffset(w, h) }
	for key, value in extra or {} do
		props[key] = value
	end
	return Host.Frame(props :: never)
end

local function mountModule(
	t: LiveTest,
	kind: string,
	name: string,
	size: Vector2,
	theme: LiveTheme?
): (Frame?, string?, FacetControls?)
	local controls: FacetControls?
	local function build(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule, env: LiveEnvironment)
		controls = UI
		local context = t.context(UI, Host, Compose, env)
		if context.reducedMotion == nil then
			context.reducedMotion = Compose.cell(true)
		end
		local module = assert(context.load)(kind, name)
		local result = module.build(context)
		if type(result) == "function" then
			return result()
		end
		return result.screen()
	end
	local ok, stage = pcall(function()
		return t.mount(build, { size = size, theme = theme, frames = 16 })
	end)
	if not ok then
		return nil, tostring(stage), nil
	end
	return stage, nil, controls
end

local FIT_SIZES = {
	Vector2.new(390, 844),
	Vector2.new(844, 390),
	Vector2.new(1280, 720),
	Vector2.new(1920, 1080),
}

local EXAMPLES = {
	"01_temperature_converter",
	"02_playlist_table",
	"03_settings_sync",
	"04_confirm_dialog",
	"05_word_game",
	"06_tile_game",
	"07_match3",
}

local OFF_SCREEN_BY_DESIGN = {
	world_markers = true,
	hud = true,
	outpost_terminal = true,
}

local function fitRun(t: LiveTest, kind: string, name: string, size: Vector2, theme: LiveTheme, label: string)
	local where = `{label} {kind}/{name} {size.X}x{size.Y}`
	local errors: { [string]: number } = {}
	local messages = game:GetService("LogService").MessageOut:Connect(function(message: string, level: Enum.MessageType)
		if level == Enum.MessageType.MessageError then
			errors[message] = (errors[message] or 0) + 1
		end
	end)
	local stage, problem, controls = mountModule(t, kind, name, size, theme)
	t.check(where .. " mounts", stage ~= nil, problem and string.sub(problem, 1, 300))
	if not stage then
		t.cleanup()
		messages:Disconnect()
		return
	end
	t.settle(10)
	local found = t.offenders(stage, stage)
	if #found.lateral + #found.clipped > 0 then
		t.settle(30)
		found = t.offenders(stage, stage)
	end
	if controls and #found.clipped > 0 then
		for _, node in stage:GetDescendants() do
			if not (node:IsA("TextLabel") or node:IsA("TextButton") or node:IsA("TextBox")) then
				continue
			end
			local suspected = false
			for _, clip in found.clipped do
				if node.Name == clip[1] and node.ContentText == clip[2] then
					suspected = true
					break
				end
			end
			if suspected then
				local positions: { [ScrollingFrame]: Vector2 } = {}
				local parent = node.Parent
				while parent do
					if parent:IsA("ScrollingFrame") then
						positions[parent] = parent.CanvasPosition
					end
					parent = parent.Parent
				end
				controls.scrollToVisible(node, nil, { animated = false })
				t.settle(12)
				for frame, position in positions do
					frame.CanvasPosition = position
				end
				t.settle(2)
			end
		end
		found = t.offenders(stage, stage)
	end
	local zero: { string } = {}
	for _, node in stage:GetDescendants() do
		if
			node:IsA("GuiButton")
			and t.visible(node)
			and t.as(node, "TextButton").Active
			and t.as(node, "TextButton").Selectable
		then
			if t.as(node, "TextButton").AbsoluteSize.X < 1 or t.as(node, "TextButton").AbsoluteSize.Y < 1 then
				local positions: { [ScrollingFrame]: Vector2 } = {}
				local parent = node.Parent
				while parent do
					if parent:IsA("ScrollingFrame") then
						positions[parent] = parent.CanvasPosition
					end
					parent = parent.Parent
				end
				if controls then
					controls.scrollToVisible(node, nil, { animated = false })
					t.settle(12)
				end
				if t.as(node, "GuiBase2d").AbsoluteSize.X < 1 or t.as(node, "GuiBase2d").AbsoluteSize.Y < 1 then
					zero[#zero + 1] = node:GetFullName()
				end
				for frame, position in positions do
					frame.CanvasPosition = position
				end
				t.settle(2)
			end
		end
	end
	if not OFF_SCREEN_BY_DESIGN[name] then
		t.check(where .. " nothing crosses a lateral edge", #found.lateral == 0, found.lateral)
	else
		t.note(where .. " lateral", #found.lateral)
	end
	t.check(where .. " no undisclosed text clip", #found.clipped == 0, found.clipped)
	t.check(where .. " no visible selectable control has a zero rectangle", #zero == 0, zero)
	t.cleanup()
	messages:Disconnect()
	t.check(where .. " has no native errors", next(errors) == nil, errors)
end

add("every-scenario-and-example-fits", {}, function(t)
	local registry = (require :: (Instance) -> { order: { string } })(storage:WaitForChild("FacetScenarios"))
	local neutral = t.themes[1]
	for _, size in FIT_SIZES do
		for _, name in registry.order do
			fitRun(t, "scenario", name, size, neutral.package, neutral.name)
		end
		for _, name in EXAMPLES do
			fitRun(t, "example", name, size, neutral.package, neutral.name)
		end
	end
	for index = 2, #t.themes do
		local theme = t.themes[index]
		for _, name in registry.order do
			fitRun(t, "scenario", name, Vector2.new(1280, 720), theme.package, theme.name)
		end
		for _, name in EXAMPLES do
			fitRun(t, "example", name, Vector2.new(1280, 720), theme.package, theme.name)
		end
	end
	t.note("preferred text size", t.environment.preferredTextSize)
end)

add("native-identity-adaptive-layout", { "UI.Picker", "UI.AvatarGroup" }, function(t)
	local registry = (require :: (ModuleScript) -> { order: { string } })(
		storage:WaitForChild("FacetScenarios") :: ModuleScript
	)
	local neutral = t.themes[1]
	for _, name in registry.order do
		fitRun(t, "scenario", name, Vector2.new(390, 844), neutral.package, neutral.name)
		if name == "identity" then
			break
		end
	end
end)

add("scroll-gutter-and-window", {}, function(t)
	local count: NumberCell
	local stage = t.mount(function(UI: FacetControls, _, Compose: ComposeModule)
		count = Compose.cell(20)
		return UI.ScrollView "Scroll" {
			width = 240,
			height = 200,
			align = "stretch" :: "stretch",
			Compose.keyed({
				from = function(use: Use)
					local list: { { id: string } } = {}
					for index = 1, use(count) do
						list[index] = { id = tostring(index) }
					end
					return list
				end,
				key = function(item: { id: string }): string
					return item.id
				end,
				render = function(item: IdReadOnlyValue, index: NumberReadOnlyValue)
					return UI.Button {
						Name = "Row" .. item:peek().id,
						label = "Row " .. item:peek().id,
						LayoutOrder = index,
					}
				end,
			}),
		}
	end, { size = Vector2.new(400, 400), frames = 16 })
	local scroll = t.get(stage, "Scroll", "ScrollingFrame")
	t.stable(scroll)
	local thickness = scroll:GetStyled("ScrollBarThickness")
	t.check("overflowing content scrolls", scroll.AbsoluteCanvasSize.Y > scroll.AbsoluteWindowSize.Y, {
		canvas = scroll.AbsoluteCanvasSize,
		window = scroll.AbsoluteWindowSize,
	})
	t.near("the bar reserves its gutter", scroll.AbsoluteWindowSize.X, 240 - thickness, 0.5)
	local row = t.maybe(t.find(scroll, "Row1"), "TextButton")
	t.check(
		"rows stay out of the gutter",
		row ~= nil and row.AbsoluteSize.X <= scroll.AbsoluteWindowSize.X + 0.5,
		row and row.AbsoluteSize
	)
	t.near("stretched rows fill the window", row and row.AbsoluteSize.X or 0, scroll.AbsoluteWindowSize.X, 1)
	t.near(
		"the canvas never exceeds the window across the axis",
		scroll.AbsoluteCanvasSize.X,
		scroll.AbsoluteWindowSize.X,
		0.5
	)
	count:set(2)
	t.stable(scroll)
	t.near("without overflow the window spans the frame", scroll.AbsoluteWindowSize.X, 240, 0.5)
	row = t.maybe(t.find(scroll, "Row1"), "TextButton")
	t.near("rows keep the persistent gutter without overflow", row and row.AbsoluteSize.X or 0, 240 - thickness, 1)
	t.check(
		"the persistent gutter is the vertical bar inset",
		scroll.VerticalScrollBarInset == Enum.ScrollBarInset.Always and thickness > 0,
		{ inset = tostring(scroll.VerticalScrollBarInset), thickness = thickness }
	)
	t.check(
		"a short list does not scroll",
		scroll.AbsoluteCanvasSize.Y <= scroll.AbsoluteWindowSize.Y + 0.5,
		scroll.AbsoluteCanvasSize
	)
	t.near("the height stays fixed across the flip", scroll.AbsoluteSize.Y, 200, 0.5)
	local clip = t.rect(scroll)
	local outside = 0
	count:set(20)
	t.stable(scroll)
	for _, node in scroll:GetDescendants() do
		if node:IsA("GuiObject") and t.visible(node) then
			local seen = t.clipped(node)
			if seen and (seen.y < clip.y - 0.5 or seen.b > clip.b + 0.5) then
				outside += 1
			end
		end
	end
	t.check("the scroll window clips partial rows", outside == 0, outside)
end)

add("grid-hugs-its-lines", {}, function(t)
	for _, count in { 1, 3, 4, 7, 9 } do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			local cells: { Instance } = {}
			for index = 1, count do
				table.insert(cells, box(Host, "Cell" .. index, 0, 0))
			end
			return UI.Grid "Grid" {
				columns = 3,
				gap = 8,
				cellHeight = 40,
				Size = UDim2.fromOffset(316, 0),
				table.unpack(cells),
			}
		end, { size = Vector2.new(400, 600) })
		local grid = t.get(stage, "Grid", "Frame")
		t.stable(grid)
		local lines = math.ceil(count / 3)
		t.near(`{count} cells hug {lines} lines`, grid.AbsoluteSize.Y, lines * 40 + (lines - 1) * 8, 1)
		local last = t.get(stage, "Cell" .. count, "Frame")
		t.inside(`{count} cells: the last cell inside the grid`, last, grid, 0.5)
		t.near(`{count} cells: cell width fills a third`, last.AbsoluteSize.X, (316 - 16) / 3, 1)
		t.cleanup()
	end
end)

add("text-degrade-cascade", {}, function(t)
	local width: NumberCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		width = Compose.cell(360)
		return Host.Frame "Column" {
			Size = function(use: Use)
				return UDim2.fromOffset(use(width), 400)
			end,
			BackgroundTransparency = 1,
			Host.UIListLayout {
				SortOrder = Enum.SortOrder.LayoutOrder,
				HorizontalFlex = Enum.UIFlexAlignment.Fill,
			},
			UI.Text {
				Name = "Wrap",
				text = string.rep("Wrap this sentence. ", 6),
				TextWrapped = true,
				LayoutOrder = 1,
			},
			UI.Text {
				Name = "Cut",
				text = string.rep("Truncate this sentence. ", 6),
				TextWrapped = false,
				TextTruncate = Enum.TextTruncate.AtEnd,
				AutomaticSize = Enum.AutomaticSize.Y,
				Size = UDim2.new(1, 0, 0, 0),
				LayoutOrder = 2,
			},
			UI.Text {
				Name = "Unknown",
				text = "Unknown family text",
				FontFace = Font.new("rbxasset://fonts/families/DoesNotExist.json"),
				LayoutOrder = 3,
			},
			UI.Text {
				Name = "Rtl",
				text = "مرحبا بالعالم",
				direction = "rtl",
				textAlign = "start",
				LayoutOrder = 4,
			},
			UI.Text {
				Name = "AutoRtl",
				text = "مرحبا بالعالم",
				textAlign = "start",
				LayoutOrder = 5,
			},
		}
	end, { size = Vector2.new(600, 500), frames = 16 })
	local wrap, cut, unknown, rtl =
		t.get(stage, "Wrap", "TextLabel"),
		t.get(stage, "Cut", "GuiBase2d"),
		t.get(stage, "Unknown", "TextLabel"),
		t.get(stage, "Rtl", "TextLabel")
	t.stable(wrap)
	local lineHeight = wrap:GetStyled("TextSize")
	local tall = wrap.AbsoluteSize.Y
	t.check(
		"a wrapping label wraps before it clips",
		wrap.TextFits and tall > lineHeight * 1.5,
		{ size = wrap.AbsoluteSize, bounds = wrap.TextBounds }
	)
	t.inside("the wrapped label stays inside its column", wrap, t.get(stage, "Column", "GuiBase2d"), 0.5)
	t.check(
		"a truncating label discloses the cut",
		cut:GetStyled("TextTruncate") == Enum.TextTruncate.AtEnd,
		cut:GetStyled("TextTruncate")
	)
	t.check("a truncating label stays one line", cut.AbsoluteSize.Y < lineHeight * 2, cut.AbsoluteSize)
	t.check("an unknown font family still fits", unknown.TextFits and unknown.AbsoluteSize.X > 0, unknown.TextBounds)
	t.check(
		"right-to-left text keeps its direction",
		rtl.TextDirection == Enum.TextDirection.RightToLeft and rtl.TextFits,
		rtl.TextBounds
	)
	local autoRtl = t.get(stage, "AutoRtl", "TextLabel")
	t.check(
		"right-to-left text starts at the right edge",
		rtl.TextXAlignment == Enum.TextXAlignment.Right and autoRtl.TextXAlignment == Enum.TextXAlignment.Right,
		{ pinned = rtl.TextXAlignment, auto = autoRtl.TextXAlignment }
	)
	t.near("measured bounds match the painted size", wrap.TextBounds.Y, wrap.AbsoluteSize.Y, 1)
	width:set(200)
	t.stable(wrap)
	t.check(
		"the wrapped label follows a narrower width",
		wrap.AbsoluteSize.Y > tall and wrap.AbsoluteSize.X <= 200.5,
		wrap.AbsoluteSize
	)
	t.check("the wrapped label still fits", wrap.TextFits, wrap.TextBounds)
end)

add("safe-area-and-topbar", {}, function(t)
	local gui = (Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui):FindFirstChild(
			"FacetGallery"
		) :: ScreenGui?
	t.check("the gallery ScreenGui is live", gui ~= nil)
	if not gui then
		return
	end
	local api = workspace:FindFirstChild("FacetShowcaseAPI")
	local inset = GuiService:GetGuiInset()
	local topbar = GuiService.TopbarInset
	t.note("gui inset", inset)
	t.note("topbar inset", { topbar.Min, topbar.Max })
	t.note("screen insets", tostring(gui.ScreenInsets))
	t.check(
		"the gallery keeps the core safe insets",
		gui.ScreenInsets == Enum.ScreenInsets.CoreUISafeInsets,
		tostring(gui.ScreenInsets)
	)
	for _, demo in { "all-controls", "hud", "radial-menu" } do
		if api then
			t.invoke(api, "show", demo)
		end
		t.settle(30)
		local layer = t.rect(gui)
		t.check(
			`{demo} layer starts below the topbar band`,
			layer.y >= topbar.Max.Y - 0.5 or inset.Y > 0,
			{ layer = layer.y, topbar = topbar.Max.Y }
		)
		local found = t.offenders(gui, layer)
		t.check(`{demo} nothing leaves the safe layer sideways`, #found.lateral == 0, found.lateral)
		t.check(`{demo} nothing leaves the safe layer vertically`, #found.vertical == 0, found.vertical)
	end
	if api then
		t.invoke(api, "show", "all-controls")
	end
end)

add("sibling-order-and-hit-testing", {}, function(t)
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	local inset = GuiService:GetGuiInset()
	local function top(at: Vector2): { string }
		local names = {}
		for _, node in playerGui:GetGuiObjectsAtPosition(at.X, at.Y) do
			table.insert(names, node.Name)
		end
		return names
	end
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Pair" {
			Size = UDim2.fromOffset(400, 300),
			BackgroundTransparency = 1,
			UI.Button "Low" {
				label = "Low",
				Position = UDim2.fromOffset(20, 20),
				Size = UDim2.fromOffset(160, 60),
				ZIndex = 1,
			},
			UI.Button "High" {
				label = "High",
				Position = UDim2.fromOffset(80, 40),
				Size = UDim2.fromOffset(160, 60),
				ZIndex = 2,
			},
		}
	end, { size = Vector2.new(800, 600), frames = 12 })
	local high = t.get(stage, "High", "TextButton")
	local hits = top(Vector2.new(high.AbsolutePosition.X + 20, high.AbsolutePosition.Y + 10))
	local highAt, lowAt = table.find(hits, "High"), table.find(hits, "Low")
	t.check(
		"the higher ZIndex sibling is hit first where siblings overlap",
		highAt ~= nil and (lowAt == nil or highAt < lowAt),
		hits
	)
	t.cleanup()
	stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		return Host.Frame "Base" {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			UI.Button "Behind" { label = "Behind", Size = UDim2.fromOffset(200, 60) },
			UI.Alert {
				isPresented = Compose.cell(true),
				title = "On top",
				actions = {
					{ id = "ok", label = "OK" } :: AlertAction,
				},
			},
		}
	end, { size = Vector2.new(800, 600), frames = 20 })
	local panel = visibleNamed(t, stage, "AlertPanel")
	if panel then
		t.stable(panel)
		local behind = t.get(stage, "Behind", "TextButton")
		local b = t.rect(behind)
		hits = top(Vector2.new(b.x + b.w / 2, b.y + b.h / 2))
		local scrimAt, behindAt = table.find(hits, "DismissTarget"), table.find(hits, "Behind")
		t.check(
			"the scrim is hit before the covered background",
			scrimAt ~= nil and (behindAt == nil or scrimAt < behindAt),
			hits
		)
		local scrim = visibleNamed(t, stage, "DismissTarget")
		t.check(
			"the panel paints above its scrim",
			scrim ~= nil and panel.ZIndex > scrim.ZIndex,
			{ panel = panel.ZIndex, scrim = scrim and scrim.ZIndex }
		)
	else
		t.check("the alert shows", false)
	end
	t.cleanup()
	local skinned
	for _, theme in t.themes do
		if theme.name == "fantasy_ornate" then
			skinned = theme
		end
	end
	if skinned then
		stage = t.mount(function(UI: FacetControls)
			return UI.Button "Art" { label = "Art", Size = UDim2.fromOffset(200, 60) }
		end, { size = Vector2.new(800, 600), theme = skinned.package, frames = 12 })
		local art = t.maybe(t.find(stage, "Art"), "TextButton")
		local r = t.rect(assert(art))
		hits = top(Vector2.new(r.x + r.w / 2, r.y + r.h / 2))
		local artAt = table.find(hits, "Art")
		t.note("hits over a skinned button", hits)
		local stealing = {}
		for _, node in playerGui:GetGuiObjectsAtPosition(r.x + r.w / 2, r.y + r.h / 2) do
			if node == art then
				break
			end
			if node:IsA("GuiButton") or node.Active or node.Selectable then
				table.insert(stealing, node.Name)
			end
		end
		t.check("the skinned control is under the point", artAt ~= nil, hits)
		t.check("no art layer above the control takes input", #stealing == 0, stealing)
		t.cleanup()
	end
	local sizes = {}
	for _, shadow in { false, true } do
		stage = t.mount(function(_, Host: RobloxHost)
			local shadows: { Instance } = if shadow then { Host.UIShadow {} } else {}
			return Host.Frame "Row" {
				Size = UDim2.fromOffset(400, 100),
				BackgroundTransparency = 1,
				Host.UIListLayout { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) },
				Host.Frame "Plate" {
					Size = UDim2.fromOffset(120, 60),
					table.unpack(shadows),
				},
				box(Host, "Next", 40, 40),
			}
		end, { size = Vector2.new(500, 200), frames = 8 })
		sizes[shadow] = t.get(stage, "Next", "Frame").AbsolutePosition.X
		t.cleanup()
	end
	t.near("a shadow does not enter layout", sizes[true], sizes[false], 0.01)
end)

add("native-fixture-preserves-xml-codec", {}, function(t)
	local xml = (require :: (ModuleScript) -> typeof(require("@verify/src/codec/xml")))(storage.FacetVerify.codec.xml)
	local ending = "]]" .. ">"
	local root = xml.parse("<root><![CDATA[left" .. ending .. "<![CDATA[>right" .. ending .. "</root>")
	t.check("the native fixture preserves the complete XML codec source", root.text == "left>right", root.text)
end)

return cases
