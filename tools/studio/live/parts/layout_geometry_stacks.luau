--!strict
local Kit = require(game:GetService("ReplicatedStorage").FacetLive.suite_kit)
type BooleanCell = typeof(require("@repo/tools/typecheck/aliases").BooleanCell)
type IdReadOnlyValue = typeof(require("@repo/tools/typecheck/aliases").IdReadOnlyValue)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type Case = typeof(require("@repo/tools/typecheck/live").Case)

local cases: { Case } = {}

local add = Kit.add(cases)

add("layers-hang-outside-layout", {}, function(t)
	for _, theme in t.themes do
		t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
			return UI.Sheet {
				isPresented = Compose.cell(true),
				detent = Compose.cell("medium"),
				title = "Loadout",
				content = function(): Instance
					return UI.Text "SheetBody" {
						text = "Choose a loadout for the next round.",
						TextWrapped = true,
						Size = UDim2.fromScale(1, 0),
						AutomaticSize = Enum.AutomaticSize.Y,
					}
				end,
			}
		end, { theme = theme.package })
		local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
		local panel
		for _, node in gui:GetDescendants() do
			if node.Name == "SheetPanel" and node:IsA("GuiObject") and t.visible(node) then
				panel = node
			end
		end
		local body = panel and t.find(panel, "SheetBody")
		if not (panel and body) then
			t.check(theme.name .. " sheet mounted", false)
			t.cleanup()
			continue
		end
		local p, b = t.rect(panel), t.rect(t.as(body, "TextLabel"))
		local offset = b.y - p.y
		t.inside(theme.name .. " content inside the decorated panel", t.as(body, "TextLabel"), panel, 1)
		local boundary
		for _, node in panel:GetDescendants() do
			if node.Name == "SkinBoundary" and node.Parent and node.Parent.Parent == panel then
				boundary = node
			end
		end
		local skin = boundary and boundary:FindFirstChild("Skin", true)
		if skin then
			local art = t.rect(t.as(skin, "Frame"))
			t.near(theme.name .. " art covers the panel width", art.w, p.w, 1.5)
			t.near(theme.name .. " art covers the panel height", art.h, p.h, 1.5)
			t.near(theme.name .. " art starts at the panel origin", art.x, p.x, 1.5)
			local host = assert(assert(boundary).Parent)
			local outer = host.Parent
			t.check(
				theme.name .. " art boundary is not a layout item",
				host:FindFirstChildWhichIsA("UIGridStyleLayout") == nil
					and (
						not host:IsA("GuiObject")
						or outer == nil
						or outer:FindFirstChildWhichIsA("UIGridStyleLayout") == nil
					),
				host.ClassName
			)
		end
		t.note(theme.name .. " content offset", { offset = offset, skinned = skin ~= nil })
		t.cleanup()
	end
end)

add("grid-cell-width-arithmetic", {}, function(t)
	for _, columns in { 2, 3, 4 } do
		local rows: { { id: string } } = {}
		for index = 1, 12 do
			rows[index] = { id = tostring(index) }
		end
		local stage = t.mount(function(UI: FacetControls, Host: RobloxHost)
			return UI.VirtualGrid "Grid" {
				from = rows,
				key = "id",
				columns = columns,
				itemSize = 60,
				gap = 8,
				crossGap = 10,
				Size = UDim2.fromOffset(400, 300),
				render = function(current: IdReadOnlyValue): GuiObject
					return Host.Frame {
						Name = "Cell" .. current:peek().id,
						Size = UDim2.fromScale(1, 1),
					}
				end,
			}
		end, { size = Vector2.new(400, 300) })
		local grid = t.get(stage, "Grid", "ScrollingFrame")
		local window = grid.AbsoluteWindowSize.X
		local edge = math.ceil(10 / 2)
		local expected = (window - 2 * edge - (columns - 1) * 10) / columns
		local first, second = t.maybe(t.find(grid, "Cell1"), "Frame"), t.maybe(t.find(grid, "Cell2"), "Frame")
		if not (first and second) then
			t.check(`{columns} columns cells mounted`, false)
			t.cleanup()
			continue
		end
		local a, b = t.rect(first), t.rect(second)
		t.near(`{columns} columns cell width`, a.w, expected, 1)
		t.near(`{columns} columns first cell keeps half a gap at the edge`, a.x - grid.AbsolutePosition.X, edge, 1)
		t.near(`{columns} columns cross gap`, b.x - a.r, 10, 1)
		t.near(`{columns} columns cell height`, a.h, 60, 1)
		local below = t.maybe(t.find(grid, "Cell" .. tostring(columns + 1)), "Frame")
		if below then
			t.near(`{columns} columns line gap`, t.rect(below).y - a.b, 8, 1)
			t.near(`{columns} columns next line starts at the first column`, t.rect(below).x, a.x, 1)
		end
		t.cleanup()
	end
end)

add("hugging-fill-stack-keeps-its-share-of-a-bounded-row", {}, function(t)
	local wide: BooleanCell
	local stage = t.mount(function(UI: FacetControls, Host: RobloxHost, Compose: ComposeModule)
		wide = Compose.cell(false)
		return UI.HStack "Row" {
			width = "fill",
			gap = "m",
			align = "start",
			UI.VStack "List" {
				width = function(use: Use): number | "fill"
					return if use(wide) then 380 else "fill"
				end,
				Host.Frame { Size = UDim2.new(1, 0, 0, 100) },
			},
			Compose.show(wide, function()
				return UI.VStack "Right" {
					UI.fill(),
					UI.VStack "Detail" {
						width = "fill",
						surface = "panel",
						padding = "m",
						Host.Frame { Name = "Stage", Size = UDim2.new(1, 0, 0, 250) },
						UI.HStack "Title" {
							width = "fill",
							gap = "s",
							align = "center",
							UI.Text { text = "Volt Runner", textRole = "title", wrap = true, UI.fill() },
							UI.Badge "Rarity" { label = "Common" },
						},
						UI.Text {
							text = "Speedster. A balanced starter with a clean racing line, steady through every corner of the circuit.",
							wrap = true,
						},
						UI.HStack "More" {
							width = "fill",
							gap = "s",
							UI.Button "Try" { label = "Test drive", UI.fill() },
							UI.Button "Fav" { label = "Favourite", UI.fill() },
							UI.Button "Upgrade" { label = "Upgrades", UI.fill() },
						},
					},
				}
			end),
		}
	end, { size = Vector2.new(958, 600) })
	t.settle(2)
	wide:set(true)
	t.settle(4)
	local row, right, detail =
		t.maybe(t.find(stage, "Row"), "Frame"),
		t.maybe(t.find(stage, "Right"), "Frame"),
		t.maybe(t.find(stage, "Detail"), "Frame")
	local title, rarity = t.maybe(t.find(stage, "Title"), "GuiObject"), t.maybe(t.find(stage, "Rarity"), "GuiObject")
	if not (row and right and detail and title and rarity) then
		t.check("fill row mounted", false)
		t.cleanup()
		return
	end
	local r, d, ti, b = t.rect(row), t.rect(detail), t.rect(title), t.rect(rarity)
	t.near("fill stack ends at the row edge", t.rect(right).r, r.r, 1)
	t.check("fill stack child stays inside the row", d.r <= r.r + 0.5, { detail = d.r, row = r.r })
	t.check("badge stays inside the title row", b.r <= ti.r + 0.5, { badge = b.r, title = ti.r })
	t.cleanup()
end)

add("review-names-hub-regions-that-overlap-on-a-phone", {}, function(t)
	local Facet: typeof(require("@repo/tools/typecheck/aliases").FacetModule) = t.Facet
	local stage = t.mount(function(UI: FacetControls)
		local function circle(name: string)
			return UI.Button(name)({ icon = "car", shape = "circle", caption = name })
		end
		return UI.Composition "Hub" {
			UI.Region "Destinations" {
				zone = "bottomLeft",
				rank = 2,
				UI.HStack {
					gap = "l",
					circle("Garage"),
					circle("Shop"),
					circle("Rewards"),
					circle("More"),
					circle("Help"),
				},
			},
			UI.Region "Race" {
				zone = "bottomRight",
				rank = 1,
				UI.Button "Race" { label = "ENTER RACE", subtitle = "Solo · vote a track", controlSize = "large" },
			},
		}
	end, { size = Vector2.new(1600, 900) })
	t.settle(4)
	local hub = t.find(stage, "Hub")
	if not hub then
		t.check("hub mounted", false)
		t.cleanup()
		return
	end
	local details = hub:FindFirstChild("FacetUnfitDetails")
	local unfit = if details and details:IsA("StringValue") then details.Value else nil
	t.check(
		"the hub records the regions that overlap on a portrait phone",
		hub:GetAttribute("FacetUnfit") == true
			and type(unfit) == "string"
			and string.find(unfit, "358 by 812: Destinations, Race", 1, true) ~= nil,
		{ unfit = unfit }
	)
	local report = Facet.review.screen({ root = hub }).text
	t.check("review reports composition-unfit", string.find(report, "composition-unfit", 1, true) ~= nil)
	t.cleanup()
end)

add("filled-peer-buttons-wrap-instead-of-clipping", {}, function(t)
	local stage = t.mount(function(UI: FacetControls)
		return UI.HStack "More" {
			width = "fill",
			wrap = true,
			gap = "s",
			UI.Button "Try" { label = "Test drive", icon = "car", UI.fill() },
			UI.Button "Fav" { label = "Favourite", icon = "heart", UI.fill() },
			UI.Button "Upgrade" { label = "Upgrades", icon = "wrench", UI.fill() },
		}
	end, { size = Vector2.new(243, 400) })
	t.settle(4)
	local row = t.maybe(t.find(stage, "More"), "Frame")
	for _, name in { "Try", "Fav", "Upgrade" } do
		local button = t.maybe(t.find(stage, name), "TextButton")
		local label = button and t.find(button, "Title")
		if not (row and button and label) then
			t.check(name .. " mounted", false)
			continue
		end
		local bounds, text = t.rect(button), t.rect(t.as(label, "TextLabel"))
		t.check(name .. " label stays inside its button", text.r <= bounds.r + 0.5 and text.x >= bounds.x - 0.5, {
			label = text.r,
			button = bounds.r,
		})
		t.check(name .. " stays inside the row", bounds.r <= t.rect(row).r + 0.5, { button = bounds.r })
	end
	t.cleanup()
end)

return { cases = cases }
