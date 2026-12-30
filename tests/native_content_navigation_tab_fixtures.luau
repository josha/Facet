--!strict
type RobloxHost = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
local Nodes = require("./lib/nodes")
local Facet = require("../src")
local worlds = require("./lib/content_world")
local Compose = require("./native_content_navigation_fixtures").Compose
local function textsUnder(node: Instance): { string }
	local texts = {}
	if node:IsA("TextLabel") then
		table.insert(texts, node.Text)
	end
	for _, child in node:GetDescendants() do
		if child:IsA("TextLabel") then
			table.insert(texts, child.Text)
		end
	end
	return texts
end
local function headings(panel: Frame): string
	local out = {}
	for _, node in panel:GetDescendants() do
		if node.Name == "SectionTitle" then
			for _, text in textsUnder(Nodes.as(node, "TextLabel")) do
				table.insert(out, text)
			end
		end
	end
	table.sort(out)
	return table.concat(out, " ")
end
local function countOf(row: TextButton): string
	local count = row and row:FindFirstChild("Count", true)
	return if count then table.concat(textsUnder(Nodes.as(count, "TextLabel")), " ") else "none"
end
local function containers()
	local result, take = Nodes.capture(require("../examples/gallery/scenarios/containers").build)
	local world = worlds.new(function(UI, Host, engine)
		return result(Nodes.context { UI = UI, Compose = Compose, Host = Host, types = engine.types }).screen()
	end, { motionLevel = "none" })
	return world, take()
end
local function tabList(Host: RobloxHost, extra: Nodes.Fields?): { Facet.Tab }
	local list: { Facet.Tab } = {}
	for _, id in { "home", "feed", "me" } do
		table.insert(list, {
			id = id,
			label = string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2),
			content = function(): Instance
				return Host.Frame { Name = "Page-" .. id }
			end,
		})
	end
	Nodes.merge(list[2], extra)
	return list
end

return {
	textsUnder = textsUnder,
	headings = headings,
	countOf = countOf,
	containers = containers,
	tabList = tabList,
}
