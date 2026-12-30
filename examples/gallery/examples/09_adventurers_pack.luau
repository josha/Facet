--!strict
type ExampleContext = typeof(require("@repo/examples/types").Context)
type ReadOnlyValue<T> = typeof(require("@repo/examples/types").ReadOnlyValue<<T>>())
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type StringPickerOption = typeof(require("@repo/tools/typecheck/aliases").StringPickerOption)
type Item = {
	id: string,
	name: string,
	slot: string,
	warmth: number,
	power: number,
	color: { number },
	artIndex: number?,
}
type Entry = { id: string, value: string? }
local searchPresentation: "search" = "search"
local art = require("./showcase_art")

return {
	title = "Adventurer's Pack",
	build = function(ctx: ExampleContext)
		local parts = require("./pack_model")(ctx)
		local UI = parts.UI
		local Host = parts.Host
		local C = parts.C
		local V3 = parts.V3
		local C3 = parts.C3
		local E = parts.E
		local D2 = parts.D2
		local view, byId = parts.view, parts.byId
		local equipped = parts.equipped
		local query = parts.query
		local filter = parts.filter
		local path = parts.path
		local resetVersion = parts.resetVersion
		local hotbar = parts.hotbar
		local width = parts.width
		local loadoutOpen = parts.loadoutOpen
		local roomy = parts.roomy
		local toolPayloads = parts.toolPayloads
		local toolOf = parts.toolOf
		local wide = parts.wide
		local notice = parts.notice
		local warmth = parts.warmth
		local filtered = parts.filtered
		local equip = parts.equip
		local assign = parts.assign
		local reset = parts.reset
		local function paint(color: { number }): Color3
			return C3.fromRGB(color[1], color[2], color[3])
		end
		local function portrait()
			return view.stage("Explorer", function()
				return Host.Model "ExplorerModel" {
					view.part("Snow", V3.new(6, 0.2, 5), V3.new(0, -0.1, 0), C3.fromRGB(208, 224, 232)),
					view.part("Coat", V3.new(1.9, 2.1, 1), V3.new(0, 2.3, 0), function(use: Use)
						return paint(byId[use(equipped).coat].color)
					end),
					view.part(
						"Head",
						V3.new(1.1, 1.1, 1.1),
						V3.new(0, 3.95, 0),
						C3.fromRGB(234, 194, 147),
						{ Shape = E.PartType.Ball }
					),
					view.part("LeftBoot", V3.new(0.8, 1.3, 1.2), V3.new(-0.55, 0.65, 0.15), function(use: Use)
						return paint(byId[use(equipped).boots].color)
					end),
					view.part("RightBoot", V3.new(0.8, 1.3, 1.2), V3.new(0.55, 0.65, 0.15), function(use: Use)
						return paint(byId[use(equipped).boots].color)
					end),
					view.part("Tool", V3.new(0.35, 2.8, 0.35), V3.new(1.4, 2.2, 0), function(use: Use)
						return paint(byId[use(equipped).tool].color)
					end),
				}
			end, ctx.types.CFrame.lookAt(V3.new(7, 5, 9), V3.new(0, 2, 0)), 240)
		end
		local function equipmentArt(item: Item, maximum: number?)
			local cap = if maximum then UI.environment().scaled(maximum) else nil
			local artIndex = item.artIndex or 0
			return UI.Image "EquipmentArt" {
				image = art.equipment,
				AnchorPoint = ctx.types.Vector2.new(0.5, 0.5),
				Position = D2.fromScale(0.5, 0.5),
				scaleMode = "fit",
				Size = D2.fromScale(1, 1),
				ImageRectSize = ctx.types.Vector2.new(256, 256),
				ImageRectOffset = ctx.types.Vector2.new(artIndex % 4 * 256, math.floor(artIndex / 4) * 256),
				if cap
					then Host.UISizeConstraint {
						MaxSize = function(use: Use)
							local extent = use(cap)
							return ctx.types.Vector2.new(extent, extent)
						end,
					}
					else nil,
			}
		end
		local function details(entry: Entry?)
			local item = byId[assert(entry and entry.value)]
			local body = UI.ZStack "ItemDetails" { width = "fill", height = "fill" }
			local room = UI.environment(body)
			local detailWidth, detailHeight = room.scaled(760), room.scaled(420)
			local function decision()
				return UI.VStack "EquipmentDecision" {
					width = "fill",
					gap = "s",
					align = "stretch",
					view.text("ItemName", item.name, "title"),
					view.text("Comparison", function(use: Use)
						local current = byId[use(equipped)[item.slot]]
						return `Equipped: {current.name}\nWarmth  {current.warmth} → {item.warmth}\nPower  {current.power} → {item.power}`
					end),
					UI.Button "EquipItem" {
						appearance = "emphasis",
						label = function(use: Use)
							return if use(equipped)[item.slot] == item.id then "Equipped" else "Equip " .. item.name
						end,
						onActivate = function()
							equip(item.id)
						end,
						enabled = function(use: Use)
							return use(equipped)[item.slot] ~= item.id
						end,
					},
					view.text("EquipmentNotice", notice, "caption"),
					if item.slot == "tool"
						then UI.VStack({
							width = "fill",
							gap = "s",
							view.text("AssignTool", "Assign to hotbar", "label"),
							UI.Grid({
								columns = 3,
								gap = "s",
								view.button("Assign1", "Slot 1", function()
									assign(item.id, 1)
								end),
								view.button("Assign2", "Slot 2", function()
									assign(item.id, 2)
								end),
								view.button("Assign3", "Slot 3", function()
									assign(item.id, 3)
								end),
							}),
						})
						else nil,
				}
			end
			UI.ZStack({
				Parent = C.static(body),
				width = "fill",
				height = "fill",
				alignH = "center",
				alignV = "center",
				C.show(function(use: Use)
					return use(room.viewportWidth) >= 560
				end, function()
					return UI.HStack({
						width = function(use: Use)
							return math.min(use(room.viewportWidth), use(detailWidth))
						end,
						height = function(use: Use)
							return math.min(use(room.viewportHeight), use(detailHeight))
						end,
						gap = "m",
						padding = "s",
						UI.ZStack({
							width = "fill",
							height = "fill",
							UI.fill(),
							equipmentArt(item, 420),
						}),
						UI.ScrollView({
							width = 300,
							height = "fill",
							padding = "s",
							UI.VStack "CenteredDecision" {
								width = "fill",
								height = "fill",
								distribute = "center",
								decision(),
							},
						}),
					})
				end, function()
					return UI.ScrollView({
						width = "fill",
						height = "fill",
						gap = "s",
						padding = "s",
						UI.ZStack({
							width = "fill",
							height = function(use: Use)
								return math.max(80, math.min(160, use(room.viewportHeight) * 0.3))
							end,
							equipmentArt(item),
						}),
						decision(),
					})
				end),
			})
			return body
		end
		local function bag()
			local categories: { StringPickerOption } = {
				{ value = "all", label = "All equipment" },
				{ value = "coat", label = "Coats" },
				{ value = "boots", label = "Boots" },
				{ value = "tool", label = "Tools" },
			}
			return UI.NavigationStack "PackNavigation" {
				path = path,
				Size = D2.fromScale(1, 1),
				root = {
					title = "Adventurer's Pack",
					chrome = "hidden",
					content = function(): Instance
						local measuredWidth = C.cell(600)
						local env = UI.environment()
						local cardSize, columnWidth = env.scaled(104), env.scaled(320)
						return UI.Screen "BagPage" {
							gap = "s",
							C.show(roomy, function()
								return UI.VStack({
									width = "fill",
									gap = "s",
									view.text("Objective", "Prepare for the frost cave", "label"),
									UI.ProgressView "Warmth" {
										label = "Warmth",
										value = warmth,
										max = 10,
										showValue = true,
									},
								})
							end),
							UI.HStack({
								width = "fill",
								gap = "s",
								UI.TextInput({
									presentation = searchPresentation,
									value = query,
									placeholder = "Find equipment…",
									UI.fill(),
								}, "SearchEquipment"),
								view.button("EquipmentFilters", function(use: Use)
									local selected = use(filter)
									for _, category in categories do
										if category.value == selected and selected ~= "all" then
											return `Filters: {category.label}`
										end
									end
									return "Filters"
								end, function()
									path:set({ { id = "filters" } })
								end),
							}),
							C.show(function(use: Use)
								return #use(filtered) == 0
							end, function()
								return view.text("NoEquipment", "No equipment matches. Change the search or filters.")
							end),
							UI.VirtualGrid "EquipmentGrid" {
								from = filtered,
								scrollReset = function(use: Use)
									return `{use(resetVersion)}:{use(filter)}:{use(query)}`
								end,
								key = "id",
								measure = true,
								gap = 12,
								itemSize = function(use: Use)
									return use(cardSize)
								end,
								columns = function(use: Use)
									return math.max(1, math.floor(use(measuredWidth) / use(columnWidth)))
								end,
								Size = D2.fromScale(1, 1),
								ref = function(node: ScrollingFrame)
									UI.fill().Parent = node
									view.observeWidth(measuredWidth, node)
								end,
								recycle = false,
								render = function(current: ReadOnlyValue<Item>): GuiObject
									local item = current:peek()
									local card = UI.HStack("Item_" .. item.id)({
										width = "fill",
										gap = "s",
										align = "center",
										UI.ZStack({ width = 80, height = 80, equipmentArt(item) }),
										UI.Card({
											title = item.name,
											caption = function(use: Use)
												return `{item.warmth} warmth · {item.power} power{if use(equipped)[item.slot]
														== item.id
													then " · Equipped"
													else ""}`
											end,
											AutomaticSize = E.AutomaticSize.Y,
											Size = D2.new(1, 0, 0, 0),
											UI.fill(),
											onActivate = function()
												path:set({ { id = "item", value = item.id } })
											end,
										}),
										if item.slot == "tool"
											then C.show(wide, function()
												local move = UI.Button("Move_" .. item.id)({
													label = "Move",
													appearance = "utility",
												})
												UI.draggable(move, { payload = toolPayloads[item.id], armOnTap = true })
												return move
											end)
											else nil,
									})
									return card
								end,
							},
						}
					end,
				},
				destinations = {
					item = { title = "Equipment", content = details },
					filters = {
						title = "Equipment filters",
						content = function()
							return UI.ScrollView({
								padding = "m",
								gap = "m",
								UI.Picker "EquipmentCategory" { selected = filter, options = categories },
								view.button("FilterLoadout", "Inspect loadout", function()
									loadoutOpen:set(true)
								end),
								view.button("FilterReset", "Start over", reset),
								view.button("ShowEquipment", "Show equipment", function()
									path:set({})
								end),
							})
						end,
					},
				},
			}
		end
		local belt: () -> Frame
		local function loadout()
			return view.page(
				"LoadoutPage",
				"Ready for the cold?",
				"Your outfit changes as you equip items from the pack.",
				{
					portrait(),
					UI.ProgressView { label = "Warmth", value = warmth, max = 10, showValue = true },
					view.text("EquippedSummary", function(use: Use)
						local e = use(equipped)
						return byId[e.coat].name .. " · " .. byId[e.boots].name .. " · " .. byId[e.tool].name
					end),
					view.button("EnterCave", "Enter the frost cave", function()
						notice:set("Expedition ready! Your gear keeps you warm inside the frost cave.")
					end, function(use: Use)
						return use(warmth) >= 10
					end),
					view.text("ExpeditionNotice", notice),
					view.button("ResetPack", "Pack again", reset),
					belt(),
				}
			)
		end
		belt = function()
			local slots: { Instance } = {}
			for slot = 1, 3 do
				local target = view.button("Slot" .. slot, function(use: Use)
					return `{slot} · {byId[use(hotbar)[slot]].name}`
				end, function()
					equip(hotbar:peek()[slot])
				end)
				UI.dropTarget(target, {
					accepts = function(payload: unknown)
						return toolOf[payload] ~= nil, nil
					end,
					onDrop = function(payload: unknown)
						local id = toolOf[payload]
						if id then
							assign(id, slot)
						end
					end,
				})
				table.insert(slots, target)
			end
			return UI.VStack "HotbarDock" {
				width = "fill",
				gap = "s",
				view.text("HotbarHint", function(use: Use)
					return if use(wide)
						then "HOTBAR · Drag a tool here to rearrange it. Select a slot to equip."
						else "HOTBAR · Assign slots from a tool's details. Select a slot to equip."
				end, "caption"),
				UI.Grid "HotbarSlots" {
					columns = 1,
					gap = "s",
					cellHeight = 52,
					table.unpack(slots),
				},
			}
		end
		local function screen()
			return UI.Screen "AdventurersPack" {
				padding = "m",
				gap = "s",
				ref = function(node)
					view.observeWidth(width, node)
					local bodyRoom = UI.environment(node)
					local toolbarAt = bodyRoom.scaled(500)
					C.watch(function(use: Use)
						roomy:set(use(bodyRoom.viewportHeight) >= use(toolbarAt))
					end)
				end,
				C.show(roomy, function()
					return UI.HStack({
						width = "fill",
						gap = "s",
						wrap = true,
						view.button("ShowLoadout", "Inspect loadout", function()
							loadoutOpen:set(true)
						end),
						view.button("ResetInventory", "Start over", reset),
					})
				end),
				Host.Frame "EquipmentWorkbench" {
					BackgroundTransparency = 1,
					Size = D2.fromScale(1, 1),
					UI.fill(),
					Host.Frame "Backpack" {
						BackgroundTransparency = 1,
						Size = function(use: Use)
							return D2.new(if use(wide) then 0.66 else 1, if use(wide) then -12 else 0, 1, 0)
						end,
						bag(),
					},
					C.show(wide, function()
						return Host.Frame "CharacterPanel" {
							BackgroundTransparency = 1,
							Position = D2.fromScale(0.66, 0),
							Size = D2.fromScale(0.34, 1),
							loadout(),
						}
					end),
				},
				UI.Sheet "LoadoutSheet" {
					title = "Expedition loadout",
					isPresented = loadoutOpen,
					closeButton = true,
					detent = C.cell("large"),
					content = loadout,
				},
			}
		end
		return {
			screen = screen,
			report = function()
				return { warmth = warmth:peek(), equipped = equipped:peek(), hotbar = hotbar:peek(), path = path:peek() }
			end,
			equip = equip,
			assign = assign,
			reset = reset,
			model = { query = query, filter = filter, filtered = filtered, path = path, loadoutOpen = loadoutOpen },
		}
	end,
}
