--!strict
local Nodes = require("./lib/nodes")
local Verify = require("@verify/src/core")

return function(verifyHarness: Verify.Harness)
	type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
	type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
	type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)

	local Facet = require("../src")
	local worlds = require("./lib/content_world")
	local window = require("../src/ui/pagination_window")
	local Compose: ComposeModule = Facet.Compose

	local function controlled(
		initial: number,
		extra: Nodes.Fields?
	): (Facet.PaginationSpec, Facet.Value<number>, { number })
		local page = Compose.cell(initial)
		local asked: { number } = {}
		local spec: Facet.PaginationSpec = {
			pageCount = nil :: never,
			page = page,
			onChange = function(nextPage: number)
				table.insert(asked, nextPage)
				page:set(nextPage)
			end,
		}
		Nodes.merge(spec, extra)
		return spec, page, asked
	end

	local function mount(spec: Facet.PaginationSpec, width: number?, digit: number?)
		local world = worlds.new(function(UI: FacetControls, Host: RobloxHost)
			return Host.Frame {
				Name = "Page",
				UI.Button { Name = "Before", label = "Before" },
				UI.Pagination "P"(spec),
				UI.Button { Name = "After", label = "After" },
			}
		end)
		local root = world.get("P", "Frame")
		if digit then
			world.bounds(Nodes.as(root:FindFirstChild("DigitMeasure"), "TextLabel"), digit * 10)
			world.bounds(Nodes.as(root:FindFirstChild("EllipsisMeasure"), "TextLabel"), digit)
		end
		world.resize(root, width or 800, 44)
		return world, root
	end

	local function mounted(root: Frame): { GuiObject }
		local items: { GuiObject } = {}
		for _, child in Nodes.as(root:FindFirstChild("Row"), "ScrollingFrame"):GetChildren() do
			if child:IsA("GuiObject") then
				table.insert(items, child)
			end
		end
		table.sort(items, function(a: GuiObject, b: GuiObject): boolean
			return a.LayoutOrder < b.LayoutOrder
		end)
		return items
	end

	local function text(root: Frame): string
		local out = {}
		for _, item in mounted(root) do
			local name = item.Name
			local page = string.match(name, "^Slot%-(%d+)$")
			if page then
				local button = Nodes.as(item:FindFirstChild("Page-" .. page), "TextButton")
				table.insert(out, if button:GetAttribute("selected") then `[{page}]` else page)
			elseif string.match(name, "^gap%-") then
				table.insert(out, Nodes.as(item, "TextLabel").Text)
			elseif name == "Label" then
				table.insert(out, Nodes.as(item, "TextLabel").Text)
			else
				table.insert(out, string.lower(name))
			end
		end
		return table.concat(out, " ")
	end

	local function row(current: number, count: number): string
		local out = {}
		local previous: number? = nil
		for _, entry in window(current, count, 1, 1) do
			if previous ~= nil and entry.page > previous + 1 then
				table.insert(out, "…")
			end
			table.insert(out, tostring(entry.page))
			previous = entry.page
		end
		return table.concat(out, " ")
	end

	verifyHarness:suite("native Pagination", function()
		verifyHarness:case("mounts the window, marks the current page and proposes without writing", {
			id = "native_pagination::native Pagination::mounts the window, marks the current page and proposes without writing",
			run = function()
				local page = Compose.cell(5)
				local asked: { number } = {}
				local world, root = mount({
					page = page,
					pageCount = 10,
					onChange = function(nextPage: number)
						table.insert(asked, nextPage)
					end,
				})
				Verify.expect((text(root))):toBe("previous 1 … 4 [5] 6 … 10 next")
				Nodes.fire(Nodes.as(world.find("Page-6"), "TextButton").Activated)
				Nodes.fire(Nodes.as(world.find("Next"), "TextButton").Activated)
				Nodes.fire(Nodes.as(world.find("Page-5"), "TextButton").Activated)
				Verify.expect((table.concat(asked, ","))):toBe("6,6")
				Verify.expect((page:peek())):toBe(5)
				Verify.expect((text(root))):toBe("previous 1 … 4 [5] 6 … 10 next")
				Verify.expect((Nodes.as(world.find("Page-5"), "TextButton"):GetAttribute("selected"))):toBe(true)
				Verify.expect((root:GetAttribute("FacetCurrent"))):toBe(5)
				world.stop()
			end,
		})

		verifyHarness:case("steps through a short set in a row that hugs, with the caller's label", {
			id = "native_pagination::native Pagination::steps through a short set in a row that hugs, with the caller's label",
			run = function()
				local names = { "Comet GT", "Dune Runner", "Atlas" }
				local page = Compose.cell(1)
				local calls = 0
				local world = worlds.new(function(UI: FacetControls)
					return UI.Pagination "Cars" {
						page = page,
						pageCount = 3,
						form = "step" :: "step",
						label = function(current: number, count: number?): string
							calls += 1
							return `{names[current]} {current} / {count}`
						end,
						onChange = function(nextPage: number)
							page:set(nextPage)
						end,
					}
				end)
				local root = world.get("Cars", "Frame")
				local label = Nodes.as(root:FindFirstChild("Label", true), "TextLabel")
				local measure = Nodes.as(root:FindFirstChild("LabelMeasure", true), "TextLabel")
				local lines = "Comet GT 1 / 3\nDune Runner 2 / 3\nAtlas 3 / 3"
				Verify.expect(label.Text):toBe("Comet GT 1 / 3")
				Verify.expect(measure.Text):toBe(lines)
				world.bounds(measure, 90)
				local arrow = world.get("Previous", "TextButton").Size.X.Offset
				local gap = assert(
					Nodes.as(root:FindFirstChild("Row"), "ScrollingFrame"):FindFirstChildWhichIsA("UIListLayout")
				).Padding.Offset
				Verify.expect(root.Size.X.Scale):toBe(0)
				Verify.expect(root.Size.X.Offset):toBe(2 * arrow + 2 * gap + 90)
				Verify.expect(label.Size.X.Offset):toBe(90)
				Verify.expect(root:FindFirstChild("Page-1", true)):toBe(nil)
				local before = calls
				Nodes.fire(world.get("Next", "TextButton").Activated)
				Verify.expect(label.Text):toBe("Dune Runner 2 / 3")
				Verify.expect(measure.Text):toBe(lines)
				Verify.expect(root.Size.X.Offset):toBe(2 * arrow + 2 * gap + 90)
				Verify.expect(calls - before <= 2):toBe(true)
				Nodes.fire(world.get("Previous", "TextButton").Activated)
				Verify.expect((page:peek())):toBe(1)
				world.stop()
				local plain = worlds.new(function(UI: FacetControls)
					return UI.Pagination "Plain" {
						page = 2,
						pageCount = 6,
						form = "step" :: "step",
						showFirstLast = true,
						onChange = function() end,
					}
				end)
				local wide = plain.get("Plain", "Frame")
				Verify.expect(Nodes.as(wide:FindFirstChild("Label", true), "TextLabel").Text):toBe("2 / 6")
				plain.bounds(Nodes.as(wide:FindFirstChild("LabelMeasure", true), "TextLabel"), 40)
				Verify.expect(wide.Size.X.Offset):toBe(4 * arrow + 4 * gap + 40)
				plain.stop()
				local open = worlds.new(function(UI: FacetControls)
					return UI.Pagination "Open" {
						page = 12,
						hasNext = true,
						form = "step" :: "step",
						onChange = function() end,
					}
				end)
				Verify.expect(Nodes.as(open.get("Open", "Frame"):FindFirstChild("Label", true), "TextLabel").Text)
					:toBe("12")
				Verify.expect(
					Nodes.as(open.get("Open", "Frame"):FindFirstChild("LabelMeasure", true), "TextLabel").Text
				)
					:toBe("0000")
				open.stop()
				local empty = worlds.new(function(UI: FacetControls)
					return UI.Pagination "Empty" {
						page = 1,
						pageCount = 0,
						form = "step" :: "step",
						onChange = function() end,
					}
				end)
				Verify.expect(Nodes.as(empty.get("Empty", "Frame"):FindFirstChild("Label", true), "TextLabel").Text)
					:toBe("No pages")
				empty.stop()
				local full = worlds.new(function(UI: FacetControls)
					return UI.Pagination "Full" {
						page = 2,
						pageCount = 6,
						form = "label" :: "label",
						label = function(current: number): string
							return if current == 2 then nil :: never else `Rank {current}`
						end,
						onChange = function() end,
					}
				end)
				Verify.expect(full.get("Full", "Frame").Size.X.Scale):toBe(1)
				Verify.expect(Nodes.as(full.get("Full", "Frame"):FindFirstChild("Label", true), "TextLabel").Text)
					:toBe("2")
				full.stop()
			end,
		})

		verifyHarness:case(
			"formats the page label by key with a native Translator and falls back to the English source",
			{
				id = "native_pagination::native Pagination::formats the page label by key with a native Translator and falls back to the English source",
				run = function()
					local asked: { string } = {}
					local spanish = {
						FormatByKey = function(_, key: string, args: { [string]: unknown }): string
							table.insert(asked, key)
							if key == "Facet.PageOf" then
								return `Página {tostring(args.current)} de {tostring(args.count)}`
							end
							error("missing key")
						end,
					}
					local translator = Compose.cell((spanish :: unknown) :: Translator?)
					local world = worlds.new(function(UI: FacetControls)
						return UI.Pagination "P" {
							page = 3,
							pageCount = 12,
							form = "label" :: "label",
							onChange = function() end,
						}
					end, { translator = translator })
					local label = Nodes.as(world.get("P", "Frame"):FindFirstChild("Label", true), "TextLabel")
					Verify.expect(label.Text):toBe("Página 3 de 12")
					Verify.expect(table.find(asked, "Facet.PageOf") ~= nil):toBe(true)
					translator:set(nil)
					Verify.expect(label.Text):toBe("Page 3 of 12")
					world.stop()
				end,
			}
		)

		verifyHarness:case("shows zero pages as inert context and one page with no enabled navigation", {
			id = "native_pagination::native Pagination::shows zero pages as inert context and one page with no enabled navigation",
			run = function()
				local count = Compose.cell(0)
				local spec, _, asked = controlled(1, { pageCount = count })
				local world, root = mount(spec)
				Verify.expect((text(root))):toBe("No pages")
				for _, node in root:GetDescendants() do
					Verify.expect(node:IsA("GuiButton") and node.Selectable == true):toBe(false)
				end
				count:set(1)
				Verify.expect((text(root))):toBe("previous [1] next")
				Nodes.fire(Nodes.as(world.find("Previous"), "TextButton").Activated)
				Nodes.fire(Nodes.as(world.find("Next"), "TextButton").Activated)
				Verify.expect(#asked):toBe(0)
				Verify.expect(Nodes.as(world.find("Next"), "TextButton").Selectable):toBe(false)
				Verify.expect(Nodes.as(world.find("Previous"), "TextButton").Selectable):toBe(false)
				world.stop()
			end,
		})

		verifyHarness:case("follows the flags of an unknown count, shows the page label and never a last page", {
			id = "native_pagination::native Pagination::follows the flags of an unknown count, shows the page label and never a last page",
			run = function()
				local more = Compose.cell(true)
				local spec, _, asked = controlled(3, { hasNext = more, hasPrevious = true, showFirstLast = true })
				local world, root = mount(spec)
				Verify.expect((text(root))):toBe("first previous Page 3 next")
				Nodes.fire(Nodes.as(world.find("Next"), "TextButton").Activated)
				Nodes.fire(Nodes.as(world.find("First"), "TextButton").Activated)
				Verify.expect((table.concat(asked, ","))):toBe("4,1")
				more:set(false)
				Nodes.fire(Nodes.as(world.find("Next"), "TextButton").Activated)
				Verify.expect(#asked):toBe(2)
				Verify.expect((world.find("Last"))):toBeNil()
				world.stop()
			end,
		})

		verifyHarness:case(
			"drops the farthest boundary page, then the farthest neighbour, then shows the label as room narrows",
			{
				id = "native_pagination::native Pagination::drops the farthest boundary page, then the farthest neighbour, then shows the label as room narrows",
				run = function()
					local wide, wideRoot = mount((controlled(5000, { pageCount = 9999 })), 800, 10)
					Verify.expect((text(wideRoot))):toBe("previous 1 … 4999 [5000] 5001 … 9999 next")
					Verify.expect(Nodes.as(wide.find("Slot-5000"), "Frame").Size.X.Offset >= 44):toBe(true)
					Verify.expect(Nodes.as(wide.find("Slot-5000"), "Frame").Size.X.Offset):toBe(56)
					Verify.expect(Nodes.as(wide.find("Page-5000"), "TextButton").Size.X.Offset):toBe(56)
					Verify.expect(Nodes.as(wide.find("Page-5000"), "TextButton").AutomaticSize.Name):toBe("None")
					local compact = require("../src").themes.neutralPackage().metrics.controlSizes.compact.height
					Verify.expect(Nodes.as(wide.find("Page-1"), "TextButton").Size.X.Offset):toBe(compact)
					wide.stop()
					local expected = {
						[360] = "previous 1 … 4999 [5000] 5001 next",
						[330] = "previous 4999 [5000] 5001 next",
						[240] = "previous 4999 [5000] next",
						[190] = "previous [5000] next",
						[120] = "previous Page 5000 of 9999 next",
					}
					for width, want in expected do
						local world, root = mount((controlled(5000, { pageCount = 9999 })), width, 10)
						Verify.expect(`{width}: {text(root)}`):toBe(`{width}: {want}`)
						world.stop()
					end
					local world, root = mount((controlled(5000, { pageCount = 9999 })), 800, 10)
					world.resize(root, 330, 44)
					Verify.expect((text(root))):toBe("previous 4999 [5000] 5001 next")
					local current = world.find("Page-5000")
					world.resize(root, 0, 0)
					Verify.expect((text(root))):toBe("previous 4999 [5000] 5001 next")
					Verify.expect(world.find("Page-5000")):toBe(current)
					world.resize(root, 330, 44)
					Verify.expect(world.find("Page-5000")):toBe(current)
					world.resize(root, 800, 44)
					Verify.expect((text(root))):toBe("previous 1 … 4999 [5000] 5001 … 9999 next")
					world.stop()
				end,
			}
		)

		verifyHarness:case("reverses the row once in rtl and keeps the meaning of previous and next", {
			id = "native_pagination::native Pagination::reverses the row once in rtl and keeps the meaning of previous and next",
			run = function()
				local spec, _, asked = controlled(5, { pageCount = 10, direction = "rtl" :: "rtl" })
				local world, root = mount(spec)
				Verify.expect((text(root))):toBe("next 10 … 6 [5] 4 … 1 previous")
				Verify.expect(
					Nodes.as(world.find("Next"), "TextButton").LayoutOrder
						< Nodes.as(world.find("Previous"), "TextButton").LayoutOrder
				):toBe(true)
				Nodes.fire(Nodes.as(world.find("Next"), "TextButton").Activated)
				Verify.expect(asked[1]):toBe(6)
				world.stop()
			end,
		})

		verifyHarness:case("hands the selection of a page that leaves the window to the current page", {
			id = "native_pagination::native Pagination::hands the selection of a page that leaves the window to the current page",
			run = function()
				local spec, page = controlled(5, { pageCount = 20 })
				local world = mount(spec)
				world.gui.SelectedObject = world.get("Page-4", "TextButton")
				page:set(9)
				Verify.expect(world.gui.SelectedObject):toBe(world.get("Page-9", "TextButton"))
				world.stop()
			end,
		})

		verifyHarness:case("takes the current page back when the engine moves the selection of a removed page away", {
			id = "native_pagination::native Pagination::takes the current page back when the engine moves the selection of a removed page away",
			run = function()
				for _, target in { "outside", "Page-20" } do
					local spec, page = controlled(5, { pageCount = 20 })
					local world = mount(spec)
					local four = world.get("Page-4", "TextButton")
					local outside = world.engine.new("TextButton")
					world.gui.SelectedObject = four
					four.AncestryChanged:Connect(function()
						if four.Parent == nil and world.gui.SelectedObject == four then
							world.gui.SelectedObject = if target == "outside"
								then outside
								else world.get("Page-20", "TextButton")
						end
					end)
					page:set(9)
					world.resize(world.get("Page-9", "TextButton"), 44, 44)
					Verify.expect(`{target} {world.gui.SelectedObject == world.get("Page-9", "TextButton")}`)
						:toBe(`{target} true`)
					world.stop()
				end
			end,
		})

		verifyHarness:case("takes the current page back when the engine moves the handed selection before layout", {
			id = "native_pagination::native Pagination::takes the current page back when the engine moves the handed selection before layout",
			run = function()
				local spec, page = controlled(5, { pageCount = 20 })
				local world = mount(spec)
				world.gui.SelectedObject = world.get("Page-4", "TextButton")
				page:set(9)
				local nine = world.get("Page-9", "TextButton")
				local outside = world.engine.new("TextButton")
				world.gui.SelectedObject = outside
				world.resize(nine, 44, 44)
				Verify.expect(world.gui.SelectedObject):toBe(nine)
				world.gui.SelectedObject = world.get("Page-20", "TextButton")
				world.resize(nine, 45, 44)
				Verify.expect(world.gui.SelectedObject):toBe(world.get("Page-20", "TextButton"))
				world.stop()
			end,
		})

		verifyHarness:case("is reached from a neighbour off its axis and lands on the current page", {
			id = "native_pagination::native Pagination::is reached from a neighbour off its axis and lands on the current page",
			run = function()
				local spec, page = controlled(5, { pageCount = 20, showFirstLast = true })
				local world = mount(spec)
				local row = Nodes.as(world.get("P", "Frame"):FindFirstChild("Row"), "ScrollingFrame")
				world.gui.SelectedObject = world.get("Before", "TextButton")
				Verify.expect(row.Selectable):toBe(true)
				Verify.expect((row:GetAttribute("FacetEntry"))):toBe("Page-5")
				world.gui.SelectedObject = row
				Verify.expect(world.gui.SelectedObject):toBe(world.get("Page-5", "TextButton"))
				Verify.expect(row.Selectable):toBe(false)
				world.gui.SelectedObject = world.get("First", "TextButton")
				Verify.expect(row.Selectable):toBe(false)
				page:set(7)
				Verify.expect((row:GetAttribute("FacetEntry"))):toBe("Page-7")
				world.gui.SelectedObject = world.get("After", "TextButton")
				Verify.expect(row.Selectable):toBe(true)
				world.stop()
			end,
		})

		verifyHarness:case("hands the selection of an arrow that disables at an edge to the current page", {
			id = "native_pagination::native Pagination::hands the selection of an arrow that disables at an edge to the current page",
			run = function()
				for _, case in
					{
						{ from = 9, arrow = "Next", lands = "Page-10" },
						{ from = 2, arrow = "Previous", lands = "Page-1" },
						{ from = 3, arrow = "First", lands = "Page-1" },
						{ from = 7, arrow = "Last", lands = "Page-10" },
					}
				do
					local spec = controlled(case.from, { pageCount = 10, showFirstLast = true })
					local world = mount(spec)
					local arrow = world.get(case.arrow, "TextButton")
					world.gui.SelectedObject = arrow
					Nodes.fire(arrow.Activated)
					Verify.expect(`{case.arrow}: {world.gui.SelectedObject and world.gui.SelectedObject.Name}`)
						:toBe(`{case.arrow}: {case.lands}`)
					world.stop()
				end
			end,
		})

		verifyHarness:case("reserves control skin insets when fitting numbered pages", {
			id = "native_pagination::native Pagination::reserves control skin insets when fitting numbered pages",
			run = function()
				local package = assert((require("../examples/themes/fantasy_ornate").build(Facet.themes)))
				local world = worlds.new(function(UI: FacetControls)
					return UI.Pagination((controlled(5, { pageCount = 200 })), "P")
				end, { theme = package })
				local root = world.get("P", "Frame")
				world.bounds(Nodes.as(root:FindFirstChild("DigitMeasure"), "TextLabel"), 80)
				world.resize(root, 800, 60)
				local carve = assert(assert(package.chrome).control.contentInsets)
				local padding = 2 * package.metrics.controlSizes.compact.paddingX
				local page = world.get("Page-200", "TextButton")
				local available = page.Size.X.Offset - padding - assert(carve.left) - assert(carve.right)
				Verify.expect(available >= 24):toBe(true)
				world.resize(root, 350, 60)
				local reserved = 0
				for _, item in mounted(root) do
					reserved += item.Size.X.Offset
				end
				Verify.expect(reserved <= 350):toBe(true)
				world.stop()
			end,
		})

		verifyHarness:case("leaves no stop inside the row when the count drops to zero", {
			id = "native_pagination::native Pagination::leaves no stop inside the row when the count drops to zero",
			run = function()
				local count = Compose.cell(3)
				local world, root = mount((controlled(2, { pageCount = count })))
				world.resize(world.get("Before", "TextButton"), 80, 44)
				world.resize(world.get("After", "TextButton"), 80, 44)
				world.gui.SelectedObject = world.get("Page-3", "TextButton")
				count:set(0)
				Verify.expect((text(root))):toBe("No pages")
				for _, node in root:GetDescendants() do
					Verify.expect((node:IsA("GuiButton"))):toBe(false)
				end
				local selected = world.gui.SelectedObject
				Verify.expect(selected ~= nil and (selected.Name == "Before" or selected.Name == "After")):toBe(true)
				world.stop()
			end,
		})

		verifyHarness:case("stays safe when a callback changes the count and removes the control", {
			id = "native_pagination::native Pagination::stays safe when a callback changes the count and removes the control",
			run = function()
				local show = Compose.cell(true)
				local count = Compose.cell(10)
				local page = Compose.cell(2)
				local asked = 0
				local world = worlds.new(function(UI: FacetControls)
					return Compose.show(show, function()
						return UI.Pagination "P" {
							page = page,
							pageCount = count,
							onChange = function(nextPage: number)
								asked += 1
								count:set(3)
								page:set(nextPage)
								show:set(false)
							end,
						}
					end)
				end)
				Nodes.fire(world.get("Next", "TextButton").Activated)
				Verify.expect(asked):toBe(1)
				Verify.expect((world.find("P"))):toBeNil()
				world.stop()
			end,
		})

		verifyHarness:case("follows an accepted page in the Paging scenario context and changes nothing on a refusal", {
			id = "native_pagination::native Pagination::follows an accepted page in the Paging scenario context and changes nothing on a refusal",
			run = function()
				local scenario = require("../examples/gallery/scenarios/paging")
				local world = worlds.new(function(UI: FacetControls, Host: RobloxHost, engine)
					return scenario
						.build(Nodes.context { UI = UI, Compose = Compose, Host = Host, types = engine.types })
						.screen()
				end)
				local context = world.get("ResultsContext", "TextLabel")
				Verify.expect(context.Text):toBe("Showing results 81–100 of 4000")
				local results = world.get("Results", "Frame")
				Nodes.fire(world.get("Next", "TextButton", results).Activated)
				Verify.expect(context.Text):toBe("Showing results 101–120 of 4000")
				Nodes.fire(world.get("Refuse", "TextButton").Activated)
				Nodes.fire(world.get("Next", "TextButton", results).Activated)
				Verify.expect(context.Text):toBe("Showing results 101–120 of 4000")
				Verify.expect((world.get("Rtl", "Frame"):GetAttribute("FacetDirection"))):toBe("rtl")
				local forms = {}
				for _, node in world.all("Label", "GuiObject") do
					table.insert(forms, tostring(node:GetAttribute("FacetForm")))
				end
				Verify.expect(table.find(forms, "label") ~= nil):toBe(true)
				world.stop()
			end,
		})
	end)

	return nil
end
