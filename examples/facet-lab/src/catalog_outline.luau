--!strict
local T = require("./catalog_types")
type Context = T.Context
type Properties = T.Properties
type PageDefinition = T.PageDefinition
type OutlineRow = { id: string, name: string, laps: number, children: { OutlineRow }? }
return function(PAGE_DATA: { [string]: PageDefinition }, kit: T.Kit)
	local NONE, state, liveState, axis = kit.NONE, kit.state, kit.liveState, kit.axis
	local function onExpand(c: Context, expanded: T.Value<{ [string]: boolean }>)
		return function(value: { [string]: boolean })
			expanded:set(value)
			c.log("onExpansionChange")(value)
		end
	end
	local function hierarchyState(c: Context): Properties
		local rows = c.cell(
			"treeRows",
			{
				{
					id = "folder",
					name = "Championship",
					laps = 0,
					children = {
						{ id = "coast", name = "Coastal Circuit", laps = 3 },
						{
							id = "nested",
							name = "Time trials",
							laps = 0,
							children = { { id = "harbour", name = "Harbour Sprint", laps = 6 } },
						},
					},
				},
				{ id = "empty", name = "Community races", laps = 0, children = {} },
				{ id = "readme", name = "Practice loop", laps = 1 },
			} :: { OutlineRow }
		)
		local expanded = c.cell("expanded", {})
		return {
			from = rows,
			children = "children",
			expanded = expanded,
			indent = 24,
			onExpansionChange = onExpand(c, expanded),
			onActivate = NONE,
		}
	end

	local outline: PageDefinition = {
		demonstrates = { "slots", "slotControls" },
		family = "collections",
		alias = "Outline",
		cellWidth = 340,
		cellHeight = 280,
		purpose = "Expand nested groups, select rows, and edit items in one hierarchy.",
		note = "Expand a group with its arrow; Left/Right collapse or expand the focused row. Selection and expansion settings are below; events go to the log.",
		alternatives = "VirtualList for flat rows. Table with children for hierarchy with columns.",
		snippet = 'UI.Outline { from = roots, key = "id", children = "children", expanded = expanded, render = renderCell }',
		base = function(c)
			local spec: Properties = assert(PAGE_DATA.VirtualList.base)(c)
			for key, value in hierarchyState(c) do
				spec[key] = if value == NONE then nil else value
			end
			spec.selection = c.cell("outlineSelection", {})
			return spec
		end,
		axes = { axis("selectionMode", { "single", "multiple" }, false) },
		states = {
			state("no focus restore", { restoreFocus = false }),
			state("content clipped", { contentOverflow = "clip" }),
			state("content visible", { contentOverflow = "visible" }),
			state("at most 260 by 160 px", { maxWidth = 260, maxHeight = 160 }),
			state("grows with weight 1", { grow = 1 }),
			liveState("expanded", function(c: Context)
				local expanded = c.cell("expandedExample", { folder = true, nested = true })
				return { expanded = expanded, onExpansionChange = onExpand(c, expanded) }
			end),
			state("large indentation", { indent = 48 }),
			state("reduced motion", { reducedMotion = true }),
			state("rebuilt rows", { recycle = false }),
			state("disabled folder", {
				disabled = function(item: { id: string }): boolean
					return item.id == "folder"
				end,
			}),
		},
	}

	local rewardSequence: PageDefinition = {
		recipe = true,
		family = "media",
		purpose = "Order a reward with lock, sweep, flash, travel, count and refill.",
		alternatives = "Use Travel for one slot change.",
		snippet = "local reward = UI.sequence { steps = steps }; reward.play()",
		base = function(): Properties
			return { pulse = true }
		end,
		axes = { axis("pulse", { true, false }) },
		states = {
			state("reward sequence", {}),
			state("sweep only", { pulse = false }),
		},
		make = function(UI: T.FacetControls, p: Properties, c: Context): Instance
			return require("./reward_sequence_demo")(UI, c.Host, c.Compose, p.pulse ~= false)
		end,
	}

	for _, name in { "VirtualList", "Table" } do
		table.insert(assert(PAGE_DATA[name].states), liveState("expandable hierarchy", hierarchyState, false))
	end

	return { outline = outline, rewardSequence = rewardSequence }
end
