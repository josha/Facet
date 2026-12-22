--!strict
type Controls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").RobloxHost)
type Compose = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RadialMenuSpec = typeof(require("@repo/tools/typecheck/aliases").RadialMenuSpec)
type RadialItem = typeof(require("@repo/tools/typecheck/aliases").StringRadialItem)
type RadialAction = typeof(require("@repo/tools/typecheck/aliases").StringRadialAction)
type RadialMenuBuilder = typeof(require("@repo/tools/typecheck/aliases").RadialMenuBuilder)
type Live = {
	mount: (
		(Controls, Host, Compose) -> Instance,
		{ frames: number, motionLevel: string, size: Vector2 }?
	) -> GuiObject,
	check: (string, boolean, unknown?) -> (),
	note: (string, unknown) -> (),
	settle: (number?) -> (),
	find: (Instance, string) -> Instance?,
	cleanup: () -> (),
}
type Setup = { appearance: "wedges" | "buttons"?, captions: boolean?, icons: boolean? }

local LABELS = { "Pass and play", "Daily puzzle", "Leaderboard", "How to play", "Settings menu", "Invite friend" }
local PHONE = Vector2.new(320, 568)

local function shown(node: GuiObject, root: Instance): boolean
	local at: Instance? = node
	while at ~= nil and at ~= root do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		end
		at = at.Parent
	end
	return true
end

local function probe(t: Live, name: string, setup: Setup, count: number): string
	local stage = t.mount(function(UI: Controls, _Host: Host, C: Compose): Instance
		local items: { RadialItem } = {}
		for index = 1, count do
			local item: RadialAction = {
				id = "item" .. index,
				label = LABELS[index],
				icon = if setup.icons then "facet:search" else nil,
				onSelect = function() end,
			}
			table.insert(items, item)
		end
		local spec: RadialMenuSpec = {
			label = "Play",
			isPresented = C.cell(true),
			appearance = setup.appearance,
			captions = setup.captions,
			items = items,
		}
		local RadialMenu: RadialMenuBuilder = UI.RadialMenu
		return RadialMenu<<string>>(spec, "Quick")
	end, { size = PHONE, motionLevel = "none", frames = 30 })
	t.settle(30)
	local root: Instance = stage:FindFirstAncestorWhichIsA("ScreenGui") or stage
	local panel = t.find(root, "RadialPanel")
	local presentation = if panel then tostring(panel:GetAttribute("Presentation")) else "none"
	local left, top = stage.AbsolutePosition.X, stage.AbsolutePosition.Y
	local right, bottom = left + stage.AbsoluteSize.X, top + stage.AbsoluteSize.Y
	local outside: { string } = {}
	local seen = 0
	for _, node in root:GetDescendants() do
		local caption = node:IsA("Frame") and node.Name == "ItemCaption"
		local label = (node:IsA("TextLabel") or node:IsA("TextButton"))
			and node.Text ~= ""
			and node.Name ~= "CaptionMeasure"
		if (caption or label) and node:IsA("GuiObject") and shown(node, root) then
			seen += 1
			local from, to = node.AbsolutePosition, node.AbsolutePosition + node.AbsoluteSize
			if from.X < left - 0.5 or to.X > right + 0.5 or from.Y < top - 0.5 or to.Y > bottom + 0.5 then
				table.insert(
					outside,
					string.format("%s x %.1f..%.1f y %.1f..%.1f", node.Name, from.X, to.X, from.Y, to.Y)
				)
			end
		end
	end
	t.note(name, { presentation = presentation, nodes = seen, outside = outside })
	t.check(name .. ": the menu shows its names", seen >= count, seen)
	t.check(name .. ": every name and caption stays inside the screen", #outside == 0, outside)
	t.cleanup()
	return presentation
end

return {
	{
		id = "names-stay-inside-a-small-phone",
		contracts = { "UI.RadialMenu" },
		run = function(t: Live)
			for _, count in { 3, 4, 6 } do
				probe(t, `wedges with {count} names`, {}, count)
				local buttons = probe(t, `round buttons with {count} names`, { appearance = "buttons" }, count)
				t.check(`round buttons with {count} long names use the list form`, buttons == "list", buttons)
				local captions = probe(
					t,
					`icon buttons with {count} captions`,
					{ appearance = "buttons", captions = true, icons = true },
					count
				)
				t.check(`icon buttons with {count} captions keep the ring`, captions == "radial", captions)
			end
		end,
	},
}
