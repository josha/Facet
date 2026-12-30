--!strict
local T = require("./catalog_types")
type FacetControls = T.FacetControls
type Use = T.Use
type Context = T.Context
type PageDefinition = T.PageDefinition
type CompositionLabProps = T.CompositionProps & { captions: boolean?, room: (number | "fill" | "hug")? }
type RegionLabProps = {
	room: (number | "fill" | "hug")?,
	zone: T.Zone,
	rank: number,
	leading: boolean?,
	trailing: boolean?,
	mayDrop: boolean?,
	reveal: boolean?,
	label: string?,
	icon: string?,
}

return function(pages: { [string]: PageDefinition }, kit: T.Kit)
	local DEFAULT, NONE, EMPTY, state, liveState, axis =
		kit.DEFAULT, kit.NONE, kit.EMPTY, kit.state, kit.liveState, kit.axis
	local Color3, Enum, UDim2 = kit.Color3, kit.Enum, kit.UDim2
	local function wtext(UI: FacetControls, text: T.TextValue, role: ("heading" | "caption")?): GuiObject
		return UI.Text {
			text = text,
			textRole = role,
			wrap = true,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
		}
	end
	local layout: { [string]: PageDefinition } = {
		Composition = {
			family = "layout",
			fills = true,
			alias = "Composition (HUD zones)",
			purpose = "A HUD with ranked regions. Narrow the plate: higher ranks give way first. "
				.. "The caption names each form; tap a short form to expand it.",
			note = "Room sets the plate width; gap and padding set spacing. Enable topbar for the real Roblox strip. "
				.. "In the captioned bottom row, captioned circles and the Race Button share one baseline. "
				.. "The leading Settings button opens a popup. Resize Studio to see strip regions land in the top zone. "
				.. "With topbar, a trailing badge keeps the padding from the screen edge.",
			alternatives = "A Screen with stacks when nothing competes for the same edge.",
			scenarios = { "hud", "radial_menu" },
			snippet = 'UI.Composition { UI.Region { zone = "topLeft", rank = 1, full, short }, … }',
			cellWidth = 380,
			cellHeight = 300,
			base = function()
				return { topbar = false, passive = false }
			end,
			axes = {
				axis("room", { "fill", 300, 200 }),
				axis("gap", { DEFAULT, "xs", "m" }),
				axis("padding", { DEFAULT, 0, "l" }),
				axis("rows", { DEFAULT, "fit" }, false),
				axis("topbar", { false, true }, false),
			},
			states = { state("captioned bottom row", { captions = true }) },
			make = function(UI: FacetControls, p: CompositionLabProps, c: Context): Instance
				local room, captions = p.room or "fill", p.captions == true
				p.room, p.captions = nil, nil
				local forms: { T.Value<number> }, names: { string } = {}, {}
				local function region(name: string, zone, rank, mayDrop, ...)
					local form = c.cell("form" .. name, 1)
					table.insert(forms, form)
					table.insert(names, name)
					return UI.Region {
						Name = name,
						zone = zone,
						rank = rank,
						mayDrop = mayDrop,
						form = form,
						expand = if name == "Round"
							then function(): Instance
								return UI.Text { text = "Round 3 · Capture the flag · 2:14 left" }
							end
							else nil,
						...,
					}
				end
				table.insert(
					p,
					region("Menu", "topLeft", 1, false, UI.Button { label = "Open menu" }, UI.Button { label = "Menu" })
				)
				table.insert(
					p,
					region(
						"Round",
						"top",
						2,
						false,
						UI.Badge { label = "Round 3 · Capture the flag" },
						UI.Badge { label = "R3" }
					)
				)
				table.insert(
					p,
					region(
						"Weapons",
						"topRight",
						3,
						true,
						UI.HStack { gap = "xs", UI.Badge { label = "Rifle 24/90" }, UI.Badge { label = "Pistol 7/21" } }
					)
				)
				table.insert(p, region("Strip", "topbar", 5, true, UI.Badge { label = "Top bar strip" }))
				for _, strip in require("./topbar_demo")(c, p.topbar == true) do
					table.insert(p, strip)
				end
				if captions then
					for _, item in require("./caption_row_demo")(UI) do
						table.insert(p, item)
					end
				else
					table.insert(
						p,
						region("Ready", "bottom", 1, false, UI.Button { label = "Ready up", appearance = "emphasis" })
					)
					table.insert(
						p,
						region("Fps", "bottomRight", 4, true, UI.Text { text = "60 FPS", textRole = "caption" })
					)
				end
				local plate = UI.VStack { width = room, height = "fill", UI.Composition(p) }
				plate:AddTag("facet-panel")
				return UI.VStack {
					width = "fill",
					height = 260,
					gap = "xs",
					wtext(UI, function(use: Use)
						local parts = {}
						for i, form in forms do
							local shown = use(form)
							table.insert(
								parts,
								`{names[i]}: {if shown == 0 then "hidden" elseif shown == 1 then "full" else "short"}`
							)
						end
						return "Showing now — " .. table.concat(parts, " · ")
					end, "caption"),
					plate,
				}
			end,
		},
		Region = {
			family = "layout",
			fills = true,
			alias = "Region (a Composition zone member)",
			purpose = "A full and short form compete with a rank 1 neighbour. Narrow the plate to change forms; "
				.. "tap a short form to expand it. Choose topbar to compare strip placements.",
			note = "Higher ranks give way first. Form is 1 for full, 2 for short, 0 for hidden. "
				.. 'A hidden mayDrop region has a "…" reveal button unless reveal is false.',
			alternatives = "A plain child of a Screen when it never competes for room.",
			scenarios = { "hud" },
			snippet = 'UI.Region { zone = "topRight", rank = 2, mayDrop = true, form = formCell, full, short }',
			cellWidth = 380,
			cellHeight = 220,
			base = function()
				return { zone = "top", rank = 2 }
			end,
			axes = {
				axis("zone", {
					"topLeft",
					"top",
					"topRight",
					"left",
					"center",
					"right",
					"bottomLeft",
					"bottom",
					"bottomRight",
					"topbar",
					"action",
				}),
				axis("rank", { 1, 2, 3 }),
				axis("room", { "fill", 200 }),
			},
			states = {
				state("mayDrop", { mayDrop = true }),
				state("noReveal", { mayDrop = true, reveal = false }),
				state("leading top bar", { zone = "topbar", leading = true }),
				state("trailing", { zone = "topbar", trailing = true }),
				state(
					"label and icon on the mark of a hidden region",
					{ mayDrop = true, label = "Map", icon = "flag", room = 120 },
					false
				),
			},
			make = function(UI: FacetControls, p: RegionLabProps, c: Context): Instance
				local form = c.cell("form", 1)
				local plate = UI.VStack {
					width = p.room or "fill",
					height = "fill",
					UI.Composition {
						topbar = p.zone == "topbar",
						UI.Region "Neighbour" {
							zone = "top",
							rank = 1,
							UI.Badge { label = "Neighbour · rank 1 · top" },
						},
						UI.Region "UnderTest" {
							zone = p.zone,
							rank = p.rank,
							leading = if p.zone == "topbar" then p.leading else nil,
							trailing = if p.zone == "topbar" then p.trailing else nil,
							mayDrop = p.mayDrop,
							reveal = p.reveal,
							label = p.label,
							icon = p.icon,
							form = form,
							expand = function(): Instance
								return UI.Text { text = "Region under test — the full form, disclosed in place" }
							end,
							UI.Badge { label = "Region under test (full form)" },
							UI.Badge { label = "Short form" },
						},
					},
				}
				plate:AddTag("facet-panel")
				return UI.VStack {
					width = "fill",
					height = 200,
					gap = "xs",
					wtext(UI, function(use: Use)
						local shown = use(form)
						return `Showing now: {if shown == 0
							then "hidden (form 0)"
							elseif shown == 1 then "full form (form 1)"
							else "short form (form 2) — tap it to expand"}`
					end, "caption"),
					plate,
				}
			end,
			demonstrates = { "form", "expand", "leading", "trailing" },
		},
	}
	for id, page in layout do
		pages[id] = page
	end
end
