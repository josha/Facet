--!strict
local Nodes = require("./lib/nodes")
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
		pageCount = nil,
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

return {
	Compose = Compose,
	controlled = controlled,
	mount = mount,
	mounted = mounted,
	text = text,
	row = row,
}
