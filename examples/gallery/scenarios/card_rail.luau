--!strict

type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type VectorCell = typeof(require("@repo/tools/typecheck/aliases").VectorCell)
type CollectionStatus = typeof(require("@repo/tools/typecheck/aliases").CollectionStatus)
type Placement = typeof(require("@repo/tools/typecheck/aliases").CollectionPlacement)
type Card = { id: string, name: string, badge: string }
type ReadOnlyValue<T> = typeof(require("@repo/src/vendor/compose/src/core").accumulator<<T, number>>(nil :: never))
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
type ExampleContext = typeof(require("@repo/examples/types").Context)
local BADGES = { "Rally", "Drift", "Circuit", "Sprint", "Endurance" }
local COPY = {
	title = "Card rail — your racing collection",
	hint = "Browse each shelf sideways · Up/Down changes shelves · A or Return picks",
	selectedNone = "Selected: none yet — activate a card",
	selectedPrefix = "Selected: ",
	weekendTitle = "Weekend races",
	recommendedTitle = "Recommended for you",
}
return {
	title = "Card rail (horizontal VirtualList)",
	copy = COPY,
	build = function(ctx: ExampleContext)
		local Compose: ComposeModule, UI, Host = ctx.Compose, ctx.UI, ctx.Host
		local D, D2, E = ctx.types.UDim, ctx.types.UDim2, ctx.types.Enum
		local copy = ctx.copy or COPY
		local cards: { Card } = {}
		for index = 1, 400 do
			cards[index] = {
				id = "c" .. index,
				name = string.format("Livery %03d", index),
				badge = BADGES[(index - 1) % #BADGES + 1],
			}
		end
		local noSelection: string? = nil
		local items, selected = Compose.cell(cards), Compose.cell(noSelection)
		local rails = {}
		local function observe(node: GuiObject, property: "TextBounds"): VectorCell
			local function read(): Vector2
				return if node:IsA("TextLabel") then node.TextBounds else ctx.types.Vector2.zero
			end
			local value = Compose.cell(read())
			local connection = node:GetPropertyChangedSignal(property):Connect(function()
				value:set(read())
			end)
			Compose.cleanup(function()
				connection:Disconnect()
			end)
			return value
		end
		local function label(name: string, text: string | (Use) -> string, order: number, size: number?)
			return UI.Text {
				Name = name,
				text = text,
				TextSize = size or 18,
				LayoutOrder = order,
				Size = D2.new(1, 0, 0, 0),
				AutomaticSize = E.AutomaticSize.Y,
				TextWrapped = true,
				BackgroundTransparency = 1,
			}
		end
		local function rail(name: string, order: number)
			local cardWidth = Compose.cell(240)
			local nameProbe = UI.Text "NameMeasure" {
				Visible = false,
				text = "Livery 000",
				textRole = "label",
				Size = D2.new(),
				AutomaticSize = E.AutomaticSize.XY,
			}
			local badgeProbe = UI.Text "BadgeMeasure" {
				Visible = false,
				text = "Endurance",
				textRole = "caption",
				Size = D2.new(),
				AutomaticSize = E.AutomaticSize.XY,
			}
			local nameBounds, badgeBounds = observe(nameProbe, "TextBounds"), observe(badgeProbe, "TextBounds")
			local height = Compose.formula(function(use: Use)
				return math.ceil(math.max(1, use(cardWidth) - 16) * 9 / 16)
					+ math.max(20, use(nameBounds).Y)
					+ math.max(18, use(badgeBounds).Y)
					+ 28
			end)
			local initialStatus: CollectionStatus = {
				mode = "windowed",
				direction = "horizontal",
				total = 0,
				retained = 0,
				first = 0,
				last = 0,
				firstRow = 0,
				lastRow = 0,
				rowCount = 0,
				extent = 0,
				following = false,
				measured = 0,
			}
			local status = Compose.cell(initialStatus)
			local node = UI.VirtualList {
				Name = name,
				from = items,
				key = function(item: Card)
					return item.id
				end,
				direction = "horizontal",
				itemSize = "cards",
				gap = 8,
				overscan = 2,
				status = status,
				LayoutOrder = order,
				Size = function(use: Use)
					return D2.new(1, 0, 0, use(height))
				end,
				render = function(current: ReadOnlyValue<Card>, placement: ReadOnlyValue<Placement>, key): GuiObject
					Compose.watch(function(use: Use)
						local extent = use(placement).size
						if extent > 1 and cardWidth:peek() ~= extent then
							cardWidth:set(extent)
						end
					end)
					local track = Host.Path2D "Track" { Thickness = 5 }
					local points = {}
					local pointType = ctx.types.Path2DControlPoint or Path2DControlPoint
					for index = 0, 16 do
						local angle = index * math.pi / 8
						points[index + 1] =
							pointType.new(D2.fromScale(0.5 + math.cos(angle) * 0.36, 0.5 + math.sin(angle) * 0.36))
					end
					track:SetControlPoints(points)
					return UI.Button {
						Name = function(use: Use): string
							return "Card_" .. tostring(use(key))
						end,
						label = "",
						Size = D2.fromScale(1, 1),
						AutomaticSize = E.AutomaticSize.None,
						onActivate = function()
							selected:set(tostring(key:peek()))
						end,
						Host.Frame "Card" {
							BackgroundTransparency = 1,
							Size = D2.new(1, -16, 1, -16),
							Position = D2.fromOffset(8, 8),
							Host.UIListLayout { SortOrder = E.SortOrder.LayoutOrder, Padding = D.new(0, 2) },
							Host.Frame "Preview" {
								LayoutOrder = 1,
								Size = D2.new(1, 0, 0, 0),
								BackgroundTransparency = 0.82,
								Host.UIAspectRatioConstraint {
									AspectRatio = 16 / 9,
									DominantAxis = E.DominantAxis.Width,
								},
								track,
							},
							UI.Text "Name" {
								text = function(use: Use)
									return use(current).name
								end,
								textRole = "label",
								LayoutOrder = 2,
								Size = D2.new(1, 0, 0, 0),
								AutomaticSize = E.AutomaticSize.Y,
								TextWrapped = false,
								TextTruncate = E.TextTruncate.AtEnd,
								BackgroundTransparency = 1,
							},
							UI.Text "Badge" {
								text = function(use: Use)
									return use(current).badge
								end,
								textRole = "caption",
								LayoutOrder = 3,
								Size = D2.new(1, 0, 0, 0),
								AutomaticSize = E.AutomaticSize.Y,
								TextWrapped = false,
								TextTruncate = E.TextTruncate.AtEnd,
								BackgroundTransparency = 1,
							},
						},
					}
				end,
			}
			nameProbe.Parent = node
			badgeProbe.Parent = node
			rails[name] = { node = node, cardWidth = cardWidth, status = status }
			return node
		end
		return {
			screen = function()
				return UI.ScrollView "CardRail" {
					padding = 16,
					gap = 8,
					Size = D2.fromScale(1, 1),
					BackgroundTransparency = 1,
					label("Title", copy.title, 1, 24),
					label("Hint", copy.hint, 2, 14),
					rail("Rail", 3),
					label("Selected", function(use: Use)
						local key = use(selected)
						for _, card in use(items) do
							if card.id == key then
								return copy.selectedPrefix .. card.name .. " · " .. card.badge
							end
						end
						return copy.selectedNone
					end, 4, 13),
					label("WeekendTitle", copy.weekendTitle, 5, 22),
					rail("WeekendRail", 6),
					label("RecommendedTitle", copy.recommendedTitle, 7, 22),
					rail("RecommendedRail", 8),
				}
			end,
			report = function()
				local result =
					{ axis = "x", shelves = 3, total = #items:peek(), selectedKey = selected:peek(), rails = {} }
				for name, value in rails do
					result.rails[name] = {
						itemExtent = value.cardWidth:peek(),
						status = value.status:peek(),
						offset = value.node.CanvasPosition.X,
					}
				end
				return result
			end,
		}
	end,
}
