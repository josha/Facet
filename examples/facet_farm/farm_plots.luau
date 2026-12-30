--!strict
type ComposeModule = typeof(require("@repo/tools/typecheck/aliases").ComposeModule)
type RingPoint = typeof(require("@repo/tools/typecheck/aliases").RingPoint)
type FacetModule = typeof(require("@repo/tools/typecheck/aliases").FacetModule)
type FacetControls = typeof(require("@repo/tools/typecheck/aliases").FacetControls)
type Host = typeof(require("@repo/tools/typecheck/aliases").Host)
type Constructors = typeof(require("@repo/tools/typecheck/aliases").ComposeRuntime.constructors)
type Child = typeof(require("@repo/tools/typecheck/aliases").Child)
type SeedOption = typeof(require("@repo/examples/facet_farm/types").SeedPickerOption)
type RadialChoice = typeof(require("@repo/examples/facet_farm/types").ToolRadialChoice)
type RadialItem = typeof(require("@repo/examples/facet_farm/types").ToolRadialItem)
type StringValue = typeof(require("@repo/tools/typecheck/aliases").StringReadOnlyValue)
type Use = typeof(require("@repo/tools/typecheck/aliases").Use)
local modelModule = require("./model")
local theme = require("./theme")

type Farm = modelModule.Farm
type Plot = modelModule.Plot
type Types = {
	UDim: typeof(UDim),
	UDim2: typeof(UDim2),
	Vector2: typeof(Vector2),
	Color3: typeof(Color3),
	Enum: typeof(Enum),
}

type ToolOption = typeof(require("@repo/examples/facet_farm/types").ToolPickerOption)
return function(
	Facet: FacetModule,
	UI: FacetControls,
	Host: Constructors,
	types: Types,
	farm: Farm,
	tools: { ToolOption }
)
	local Compose: ComposeModule = Facet.Compose
	local shapes = Facet.pathShapes
	local D2, E = types.UDim2, types.Enum
	local function paint(name: string): Color3
		return theme.color(types.Color3, name)
	end

	local function line(x1: number, y1: number, x2: number, y2: number): { RingPoint }
		return {
			{ x = x1, y = y1, inX = 0, inY = 0, outX = 0, outY = 0 },
			{ x = x2, y = y2, inX = 0, inY = 0, outX = 0, outY = 0 },
		}
	end
	local function circle(cx: number, cy: number, radius: number): { RingPoint }
		local points = shapes.ring({ radius = radius * 2 })
		for index, point in points do
			local moved: RingPoint = table.clone(point)
			moved.x += cx - 0.5
			moved.y += cy - 0.5
			points[index] = moved
		end
		return points
	end
	local function stroke(name: string, points: { RingPoint }, color: string, thickness: number, closed: boolean?)
		return UI.Path(name)({
			points = points,
			tint = paint(color),
			thickness = thickness,
			closed = closed,
			Size = D2.fromScale(1, 1),
		})
	end
	local function art(name: string, parts: { Child })
		return UI.ZStack(name)({
			AnchorPoint = types.Vector2.new(0.5, 0.5),
			Position = D2.fromScale(0.5, 0.5),
			Size = D2.fromScale(0.8, 0.8),
			table.unpack(parts),
		})
	end

	local function cropArt(crop: string, stage: string)
		if stage == "withered" then
			return art("Dry", {
				stroke("Stem", line(0.5, 0.85, 0.46, 0.45), "dry", 4),
				stroke("Droop", line(0.46, 0.45, 0.3, 0.6), "dry", 4),
				stroke("Leaf", line(0.47, 0.6, 0.66, 0.72), "dry", 3),
			})
		elseif stage == "growing" then
			return art("Sprout", {
				stroke("Stem", line(0.5, 0.82, 0.5, 0.5), "sprout", 4),
				stroke("LeafLeft", circle(0.4, 0.46, 0.08), "sprout", 6, true),
				stroke("LeafRight", circle(0.6, 0.46, 0.08), "sprout", 6, true),
			})
		elseif crop == "wheat" then
			local parts: { Child } = {}
			for index, tip in { { 0.3, 0.3 }, { 0.5, 0.2 }, { 0.7, 0.3 } } do
				table.insert(parts, stroke("Stalk" .. index, line(0.5, 0.88, tip[1], tip[2] + 0.08), "stalk", 3))
				table.insert(parts, stroke("Grain" .. index, circle(tip[1], tip[2], 0.07), "wheat", 7, true))
			end
			return art("Wheat", parts)
		elseif crop == "carrot" then
			return art("Carrot", {
				stroke("LeafLeft", line(0.5, 0.38, 0.36, 0.14), "stalk", 4),
				stroke("LeafMiddle", line(0.5, 0.38, 0.5, 0.1), "stalk", 4),
				stroke("LeafRight", line(0.5, 0.38, 0.64, 0.14), "stalk", 4),
				stroke("Root", line(0.5, 0.4, 0.5, 0.86), "carrot", 12),
			})
		elseif crop == "strawberry" then
			return art("Strawberry", {
				stroke("Berry", circle(0.5, 0.58, 0.16), "strawberry", 16, true),
				stroke("CapLeft", line(0.5, 0.4, 0.38, 0.34), "stalk", 4),
				stroke("CapRight", line(0.5, 0.4, 0.62, 0.34), "stalk", 4),
				stroke("Stem", line(0.5, 0.4, 0.5, 0.26), "stalk", 3),
			})
		end
		return art("Pumpkin", {
			stroke("Left", circle(0.4, 0.6, 0.16), "pumpkin", 14, true),
			stroke("Right", circle(0.6, 0.6, 0.16), "pumpkin", 14, true),
			stroke("Middle", circle(0.5, 0.6, 0.17), "carrot", 14, true),
			stroke("Stem", line(0.5, 0.42, 0.54, 0.28), "stalk", 5),
		})
	end

	local function plotView(index: number)
		local function plot(use: Use): Plot
			return use(farm.plots)[index]
		end
		local function stage(use: Use): string
			return modelModule.stateAt(plot(use), use(farm.now))
		end
		local function describe(use: Use): string
			local current, state = plot(use), stage(use)
			if state == "grass" then
				return `Plot {index}, grass`
			elseif state == "plowed" then
				return `Plot {index}, plowed`
			end
			local crop = modelModule.crop(assert(current.crop)).label
			return `Plot {index}, {crop} {if state == "ready"
				then "ready"
				elseif state == "withered" then "withered"
				else "growing"}`
		end
		return UI.Button("Plot" .. index)({
			name = describe,
			onActivate = function()
				farm.act(index)
			end,
			Size = D2.fromScale(1, 1),
			AutomaticSize = E.AutomaticSize.None,
			BackgroundTransparency = 1,
			Host.UIPadding {
				PaddingLeft = types.UDim.new(0, 1),
				PaddingRight = types.UDim.new(0, 1),
				PaddingTop = types.UDim.new(0, 1),
				PaddingBottom = types.UDim.new(0, 1),
			},
			UI.ZStack "Tile" {
				width = "fill",
				height = "fill",
				Host.Frame "Soil" {
					Size = D2.new(1, -4, 1, -4),
					Position = D2.fromOffset(2, 2),
					BorderSizePixel = 0,
					BackgroundColor3 = function(use: Use)
						local state = stage(use)
						return paint(
							if state == "grass" then "grass" elseif state == "withered" then "withered" else "plowed"
						)
					end,
					Host.UICorner { CornerRadius = types.UDim.new(0, 12) },
					Host.UIStroke {
						Thickness = 3,
						Color = function(use: Use)
							return paint(if stage(use) == "grass" then "grassEdge" else "soilEdge")
						end,
					},
				},
				Compose.show(function(use: Use)
					return stage(use) ~= "grass"
				end, function()
					local rows: { Child } = {}
					for row = 1, 3 do
						local y = 0.25 * row
						table.insert(
							rows,
							UI.Path("Furrow" .. row)({
								points = {
									{ x = 0.18, y = y, inX = 0, inY = 0, outX = 0, outY = 0 },
									{ x = 0.82, y = y, inX = 0, inY = 0, outX = 0, outY = 0 },
								},
								tint = paint("furrow"),
								thickness = 3,
								Size = D2.fromScale(1, 1),
							})
						)
					end
					return UI.ZStack "Furrows" {
						width = "fill",
						height = "fill",
						table.unpack(rows),
					}
				end),
				Compose.keyed({
					from = function(use: Use): { string }
						local state = stage(use)
						if state == "grass" or state == "plowed" then
							return {}
						end
						return { assert(plot(use).crop) .. ":" .. state }
					end,
					render = function(current: StringValue): GuiObject
						local crop, state = string.match(current:peek(), "^(%w+):(%w+)$")
						return cropArt(assert(crop), assert(state))
					end,
				}),
				Compose.show(function(use: Use)
					return stage(use) == "growing"
				end, function()
					return UI.ProgressView "Growth" {
						presentation = "circular",
						diameter = 22,
						value = function(use: Use)
							return modelModule.progress(plot(use), use(farm.now))
						end,
						AnchorPoint = types.Vector2.new(1, 0),
						Position = D2.new(1, -6, 0, 6),
					}
				end),
				Compose.show(function(use: Use)
					return stage(use) == "ready"
				end, function()
					return UI.StatusIndicator "Ready" {
						status = "success",
						name = "Ready to harvest",
						AnchorPoint = types.Vector2.new(1, 0),
						Position = D2.new(1, -8, 0, 8),
					}
				end),
			},
		})
	end

	local plots: { Child } = {}
	for index = 1, modelModule.COLUMNS * modelModule.ROWS do
		table.insert(plots, plotView(index))
	end

	local seedOptions: { SeedOption } = {}
	for _, crop in modelModule.CROPS do
		table.insert(seedOptions, {
			value = crop.id,
			label = `{crop.label} · {crop.cost}`,
			enabled = function(use: Use)
				return modelModule.levelOf(use(farm.xp)) >= crop.unlock
			end,
		})
	end
	local toolItems: { RadialItem } = {}
	for _, tool in tools do
		local item: RadialChoice = { id = tool.value, label = tool.label, selected = farm.tool, value = tool.value }
		table.insert(toolItems, item)
	end
	local function marketRows()
		local rows: { Child } = {}
		for _, crop in modelModule.CROPS do
			table.insert(
				rows,
				UI.Button("Seed_" .. crop.id)({
					row = {
						title = crop.label,
						description = function(use: Use): string
							if modelModule.levelOf(use(farm.xp)) < crop.unlock then
								return `Unlocks at level {crop.unlock}`
							end
							return `{crop.cost} coins · grows in {crop.grow} s · sells for {crop.sell}`
						end,
					},
					enabled = function(use: Use)
						return modelModule.levelOf(use(farm.xp)) >= crop.unlock
					end,
					onActivate = function()
						farm.seed:set(crop.id)
						farm.tool:set("plant")
						farm.marketOpen:set(false)
					end,
				})
			)
		end
		return rows
	end

	local env = UI.environment()

	return {
		Compose = Compose,
		D2 = D2,
		E = E,
		paint = paint,
		plots = plots,
		seedOptions = seedOptions,
		toolItems = toolItems,
		marketRows = marketRows,
		env = env,
	}
end
