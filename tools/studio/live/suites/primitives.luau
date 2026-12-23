--!strict
type LiveTest = typeof(require("@repo/tools/typecheck/live").Test)

type Padding = typeof(require("@repo/tools/typecheck/aliases").Padding)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Case = typeof(require("@repo/tools/typecheck/live").Case)
local cases: { Case } = {}

local function add(id: string, contracts: { string }, run: (LiveTest) -> ())
	table.insert(cases, {
		id = id,
		contracts = contracts,
		run = function(t: LiveTest)
			local present = false
			t.mount(function(UI: FacetControls, Host: RobloxHost)
				present = UI.VStack ~= nil
				return Host.Frame {}
			end)
			t.cleanup()
			t.check("this build has the layout constructors", present)
			if present then
				run(t)
			end
		end,
	})
end

local function box(Host: RobloxHost, name: string, w: number, h: number, extra: { [string | number]: unknown }?): Frame
	local props: { [string | number]: unknown } = { Name = name, Size = UDim2.fromOffset(w, h) }
	local entries: { [string | number]: unknown } = extra or {}
	for key, value in entries do
		props[key] = value
	end
	return Host.Frame(props :: never)
end

add("screen-padding-and-gap", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.Screen "Screen" {
			padding = "m",
			gap = "s",
			box(Host, "A", 10, 10),
			box(Host, "B", 10, 10),
		}
	end, { size = Vector2.new(400, 300) })
	local screen, a, b =
		t.get(stage, "Screen", "GuiBase2d"), t.get(stage, "A", "GuiBase2d"), t.get(stage, "B", "GuiBase2d")
	t.near("A is inset by 16", a.AbsolutePosition.X - screen.AbsolutePosition.X, 16, 0.5)
	t.near("B follows A by 10 + 8", b.AbsolutePosition.Y - a.AbsolutePosition.Y, 18, 0.5)
	t.near("the screen fills its parent width", screen.AbsoluteSize.X, 400, 0.5)
	t.cleanup()
	stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.VStack "Stack" {
			gap = "s",
			padding = "m",
			box(Host, "A", 20, 20),
			box(Host, "B", 20, 20),
		}
	end, { size = Vector2.new(400, 300) })
	t.near("stack height is children plus gap plus padding", t.get(stage, "Stack", "GuiBase2d").AbsoluteSize.Y, 80, 0.5)
end)

add("grid-cells-and-gaps", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.Grid "Grid" {
			columns = 2,
			gap = 4,
			cellHeight = 30,
			box(Host, "A", 0, 30),
			box(Host, "B", 0, 30),
			box(Host, "C", 0, 30),
		}
	end, { size = Vector2.new(200, 200) })
	local a, b, c = t.get(stage, "A", "GuiBase2d"), t.get(stage, "B", "GuiBase2d"), t.get(stage, "C", "GuiBase2d")
	t.near("A and B share a row", a.AbsolutePosition.Y, b.AbsolutePosition.Y, 0.5)
	t.check(
		"B is right of A",
		b.AbsolutePosition.X > a.AbsolutePosition.X,
		{ a.AbsolutePosition.X, b.AbsolutePosition.X }
	)
	t.check("C starts the second row", c.AbsolutePosition.Y > a.AbsolutePosition.Y, c.AbsolutePosition.Y)
	t.near("C is in the first column", c.AbsolutePosition.X, a.AbsolutePosition.X, 0.5)
	t.cleanup()
	stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local cells: { Instance } = {}
		for index = 1, 4 do
			table.insert(cells, box(Host, "Cell" .. index, 0, 30))
		end
		return UI.Grid "Grid" {
			columns = 3,
			gap = 6,
			cellHeight = 30,
			Size = UDim2.fromOffset(210, 0),
			table.unpack(cells),
		}
	end, { size = Vector2.new(400, 300) })
	local grid = t.get(stage, "Grid", "GuiBase2d")
	local c2, c4, c1 =
		t.get(stage, "Cell2", "GuiBase2d"), t.get(stage, "Cell4", "GuiBase2d"), t.get(stage, "Cell1", "GuiBase2d")
	t.near("cell 2 at x 72", c2.AbsolutePosition.X - grid.AbsolutePosition.X, 72, 1)
	t.near("cell 4 at x 0", c4.AbsolutePosition.X - grid.AbsolutePosition.X, 0, 1)
	t.near("row pitch is cell height plus gap", c4.AbsolutePosition.Y - c1.AbsolutePosition.Y, 36, 1)
	t.cleanup()
	stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local cells: { Instance } = {}
		for index = 1, 6 do
			table.insert(cells, box(Host, "Cell" .. index, 0, 30))
		end
		local padding: Padding = { left = "xs" }
		return UI.Grid "Grid" {
			columns = 3,
			rowGap = "m",
			padding = padding,
			aspectRatio = 1.5,
			Size = UDim2.fromOffset(300, 0),
			table.unpack(cells),
		}
	end, { size = Vector2.new(400, 400) })
	grid = t.get(stage, "Grid", "GuiBase2d")
	c1 = t.get(stage, "Cell1", "GuiBase2d")
	c4 = t.get(stage, "Cell4", "GuiBase2d")
	t.near("left padding insets the first cell by 4", c1.AbsolutePosition.X - grid.AbsolutePosition.X, 4, 1)
	t.near("rowGap m opens rows by 16", c4.AbsolutePosition.Y - (c1.AbsolutePosition.Y + c1.AbsoluteSize.Y), 16, 1)
	t.near("aspect ratio 1.5 cell", c1.AbsoluteSize.X / math.max(1, c1.AbsoluteSize.Y), 1.5, 0.05)
end)

add("zstack-alignment", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Pair" {
			Size = UDim2.fromOffset(200, 100),
			BackgroundTransparency = 1,
			UI.ZStack "End" {
				width = 200,
				height = 100,
				alignH = "end" :: "end",
				alignV = "start" :: "start",
				box(Host, "E", 20, 20),
			},
			UI.ZStack "Mid" {
				width = 200,
				height = 100,
				alignH = "center" :: "center",
				alignV = "center" :: "center",
				box(Host, "M", 50, 30),
			},
		}
	end, { size = Vector2.new(400, 300) })
	local z, e, m = t.get(stage, "End", "GuiBase2d"), t.get(stage, "E", "GuiBase2d"), t.get(stage, "M", "GuiBase2d")
	t.near("end child at x 180", e.AbsolutePosition.X - z.AbsolutePosition.X, 180, 0.5)
	t.near("end child at y 0", e.AbsolutePosition.Y - z.AbsolutePosition.Y, 0, 0.5)
	t.near("centre child at x 75", m.AbsolutePosition.X - z.AbsolutePosition.X, 75, 0.5)
	t.near("centre child at y 35", m.AbsolutePosition.Y - z.AbsolutePosition.Y, 35, 0.5)
end)

add("stack-distribution", {}, function(t)
	local expected: { [string]: { number } } = { spaceBetween = { 0, 250, 500 }, spaceEvenly = { 75, 250, 425 } }
	for mode, xs in expected do
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return UI.HStack "Row" {
				width = 600,
				distribute = mode :: "center" | "end" | "spaceAround" | "spaceBetween" | "spaceEvenly" | "start",
				box(Host, "A", 100, 20),
				box(Host, "B", 100, 20),
				box(Host, "C", 100, 20),
			}
		end, { size = Vector2.new(700, 200) })
		local row = t.get(stage, "Row", "GuiBase2d")
		for index, name in { "A", "B", "C" } do
			t.near(
				`{mode} {name} x`,
				t.get(stage, name, "GuiBase2d").AbsolutePosition.X - row.AbsolutePosition.X,
				xs[index],
				1
			)
		end
		t.cleanup()
	end
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.VStack "Column" {
			height = 300,
			distribute = "end" :: "end",
			box(Host, "A", 20, 20),
			box(Host, "B", 20, 20),
		}
	end, { size = Vector2.new(300, 400) })
	local column, b = t.get(stage, "Column", "GuiBase2d"), t.get(stage, "B", "GuiBase2d")
	t.near(
		"end distribution puts the last child at the bottom",
		b.AbsolutePosition.Y + b.AbsoluteSize.Y,
		column.AbsolutePosition.Y + column.AbsoluteSize.Y,
		1
	)
end)

add("fill-and-extents", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return UI.HStack "Row" {
			width = 600,
			box(Host, "Fixed", 100, 20),
			box(Host, "One", 0, 20, { UI.fill() }),
			box(Host, "Two", 0, 20, { UI.fill(2) }),
		}
	end, { size = Vector2.new(700, 200) })
	local one, two = t.get(stage, "One", "GuiBase2d"), t.get(stage, "Two", "GuiBase2d")
	t.near("fill(2) takes twice fill()", two.AbsoluteSize.X / math.max(1, one.AbsoluteSize.X), 2, 0.05)
	t.near("fills share the leftover width", one.AbsoluteSize.X + two.AbsoluteSize.X, 500, 1)
	t.cleanup()
	for _, case: { width: "fill" | number, expected: number } in
		{ { width = "fill" :: "fill", expected = 400 }, { width = 120, expected = 120 } } :: { { width: "fill" | number, expected: number } }
	do
		stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame "Parent" {
				Size = UDim2.fromOffset(400, 200),
				UI.VStack "Stack" { width = case.width, box(Host, "A", 50, 20) },
			}
		end, { size = Vector2.new(500, 300) })
		t.near(`width {case.width}`, t.get(stage, "Stack", "GuiBase2d").AbsoluteSize.X, case.expected, 0.5)
		t.cleanup()
	end
	stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		return Host.Frame "Parent" {
			Size = UDim2.fromOffset(400, 200),
			UI.VStack "Stack" { width = "hug" :: "hug", box(Host, "A", 50, 20) },
		}
	end, { size = Vector2.new(500, 300) })
	t.near("width hug", t.get(stage, "Stack", "GuiBase2d").AbsoluteSize.X, 50, 0.5)
end)

add("scroll-view-canvas-and-stretch", {}, function(t)
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
		local children: { Instance } = {}
		for index = 1, 12 do
			table.insert(
				children,
				UI.Text { Name = "Line" .. index, text = string.rep("Wrapped text ", 6), TextWrapped = true }
			)
		end
		return UI.ScrollView "Scroll" {
			width = 240,
			height = 200,
			align = "stretch" :: "stretch",
			table.unpack(children),
		}
	end, { size = Vector2.new(400, 400) })
	local scroll, line = t.get(stage, "Scroll", "ScrollingFrame"), t.get(stage, "Line1", "TextLabel")
	t.check("content is taller than the window", scroll.AbsoluteCanvasSize.Y > scroll.AbsoluteWindowSize.Y, {
		canvas = scroll.AbsoluteCanvasSize,
		window = scroll.AbsoluteWindowSize,
	})
	t.near("a stretched child is as wide as the window", line.AbsoluteSize.X, scroll.AbsoluteWindowSize.X, 1)
	t.check("the stretched label wraps", line.TextBounds.Y > line.TextSize * 1.5, line.TextBounds)
end)

add("scroll-view-capped-natural-height", {}, function(t)
	for _, size in { Vector2.new(280, 480), Vector2.new(700, 340), Vector2.new(1200, 800) } do
		for _, textSize in { 16, 28 } do
			for _, count in { 0, 3, 50 } do
				local cap = math.min(240, size.Y - 80)
				local stage = t.mount(function(UI: FacetControls)
					local children: { Instance } = {}
					for index = 1, count do
						table.insert(
							children,
							UI.Text "Row" {
								text = `Record {index}`,
								TextSize = textSize,
							}
						)
					end
					return UI.ScrollView "Capped" {
						width = "fill",
						height = "hug",
						maxWidth = 360,
						maxHeight = cap,
						gap = 0,
						align = "stretch",
						table.unpack(children),
					}
				end, { size = size, frames = 16 })
				local scroll = t.get(stage, "Capped", "ScrollingFrame")
				local layout = assert(scroll:FindFirstChildWhichIsA("UIListLayout"))
				local natural = layout.AbsoluteContentSize.Y
				t.near("the maximum width fits the device", scroll.AbsoluteSize.X, math.min(360, size.X), 1)
				t.near("the height hugs content up to the cap", scroll.AbsoluteSize.Y, math.min(cap, natural), 1)
				if count == 0 then
					t.near("the empty panel collapses", scroll.AbsoluteSize.Y, 0, 0.5)
				elseif count == 3 then
					t.check("short content has a positive natural height below the cap", natural > 0 and natural < cap)
				else
					t.check(
						"long content exceeds the scroll window",
						scroll.AbsoluteCanvasSize.Y > scroll.AbsoluteWindowSize.Y
					)
					scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
					t.settle(8)
					t.check("the capped panel scrolls to its last row", scroll.CanvasPosition.Y > 0)
					t.near(
						"the last row is reachable",
						scroll.CanvasPosition.Y + scroll.AbsoluteWindowSize.Y,
						scroll.AbsoluteCanvasSize.Y,
						1
					)
				end
				t.cleanup()
			end
		end
	end
end)

return cases
