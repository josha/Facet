--!strict
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local support = require("./theme_support")

export type ImageLayer = {
	id: string,
	text: boolean?,
	textInsets: ThemeTypes.Insets?,
	Image: string,
	Size: UDim2,
	Position: UDim2,
	AnchorPoint: Vector2,
	BackgroundTransparency: number,
	BorderSizePixel: number,
	ZIndex: number,
	ScaleType: Enum.ScaleType,
	TileSize: UDim2,
	SliceCenter: Rect,
	SliceScale: number,
	ResampleMode: Enum.ResamplerMode,
	Rotation: number,
	ImageColor3: Color3,
}
export type VariantReader = (
	ThemeTypes.AssetSource?,
	ThemeTypes.SkinState,
	boolean
) -> (string?, { rotation: number?, tint: ThemeTypes.RGB? })

return function(
	variantAsset: VariantReader,
	types: Engine.RobloxTypes,
	paint: support.Paint,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	package: ThemeTypes.ReadOnlyThemePackage,
	recipe: ThemeTypes.SkinLayer,
	slot: string,
	state: ThemeTypes.SkinState,
	emphasis: ThemeTypes.ReadOnlyThemePackage?,
	selected: boolean,
	direction: string?,
	fit: number?,
	zIndex: number
): { ImageLayer }
	local color, white = paint.color, paint.white
	local D2, V2 = types.UDim2, types.Vector2
	local output: { ImageLayer } = {}
	local function image(
		layer: ThemeTypes.SkinLayer,
		name: string,
		size: UDim2?,
		position: UDim2?,
		anchor: Vector2?,
		source: ThemeTypes.AssetSource?,
		selectedFallback: boolean?
	)
		local assetName, link = variantAsset(source or layer.asset, state, selected or selectedFallback == true)
		local assets = package.assets
		local asset: ThemeTypes.Asset? = if assetName and assets then assets[assetName] else nil
		if not asset then
			return
		end
		local value: ImageLayer = {
			id = name,
			text = layer.text,
			textInsets = layer.textInsets,
			Image = asset.content or asset.contentId or "",
			Size = size or D2.fromScale(1, 1),
			Position = position or D2.fromOffset(0, 0),
			AnchorPoint = anchor or V2.new(0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = zIndex,
			ScaleType = types.Enum.ScaleType.Stretch,
			TileSize = D2.fromScale(1, 1),
			SliceCenter = types.Rect.new(0, 0, 0, 0),
			SliceScale = 1,
			ResampleMode = types.Enum.ResamplerMode.Default,
			Rotation = link.rotation or 0,
			ImageColor3 = color(types, link.tint) or white(types),
		}
		local slice = asset.sliceCenter
		if layer.kind == "tile" or layer.tile then
			local tile = layer.tileSize or { w = layer.tile or 32, h = layer.tile or 32 }
			value.ScaleType = types.Enum.ScaleType.Tile
			value.TileSize = D2.fromOffset(tile.w, tile.h)
		elseif slice and layer.sliced ~= false then
			value.ScaleType = types.Enum.ScaleType.Slice
			value.SliceCenter = types.Rect.new(slice.x0, slice.y0, slice.x1, slice.y1)
			value.SliceScale = asset.sliceScale or 1
		end
		if asset.resample == "pixelated" or package.identity.rendering == "pixel" then
			value.ResampleMode = types.Enum.ResamplerMode.Pixelated
		end
		table.insert(output, value)
	end
	if slot == "barCap" or slot == "barCenter" then
		local size = if type(recipe.size) == "table" then recipe.size else { w = 16, h = 16 }
		local vertical = direction == "ttb" or direction == "btt"
		local scale = fit or 1
		if scale <= 0 then
			return output
		end
		local box = D2.fromOffset(math.round(size.w * scale), math.round(size.h * scale))
		if slot == "barCenter" then
			image(recipe, "barCenter", box, D2.fromScale(0.5, 0.5), V2.new(0.5, 0.5))
		else
			local reverse = direction == "rtl" or direction == "btt"
			for _, endpoint in { "start", "end" } do
				local position = if (endpoint == "end") ~= reverse then 1 else 0
				local at = V2.new(if vertical then 0.5 else position, if vertical then position else 0.5)
				image(
					recipe,
					"barCap-" .. endpoint,
					box,
					D2.fromScale(at.X, at.Y),
					at,
					(if endpoint == "start" then recipe.startAsset else recipe.endAsset) or recipe.asset
				)
			end
		end
		return output
	end
	local definitions: { ThemeTypes.SkinLayer } = if recipe.kind == "layered" then recipe.layers or {} else { recipe }
	local emphasisLayer: number?
	if emphasis then
		local _, index, useSelected = support.controlSelectedArtwork(emphasis, neutral, types, paint)
		if useSelected then
			emphasisLayer = index
		end
	end
	for index, layer in definitions do
		local name = slot .. tostring(index)
		local selectedFallback = index == emphasisLayer
		if layer.kind == "corners" then
			local size = if type(layer.size) == "number" then layer.size else 16
			local corners: { [string]: Vector2 } = {
				topLeft = V2.new(0, 0),
				topRight = V2.new(1, 0),
				bottomLeft = V2.new(0, 1),
				bottomRight = V2.new(1, 1),
			}
			for corner, point in corners do
				local cornerAssets: { [string]: ThemeTypes.AssetSource? } = {
					topLeft = layer.topLeft,
					topRight = layer.topRight,
					bottomLeft = layer.bottomLeft,
					bottomRight = layer.bottomRight,
				}
				local asset = cornerAssets[corner]
				if asset or layer.asset then
					image(
						layer,
						name .. corner,
						D2.fromOffset(size, size),
						D2.fromScale(point.X, point.Y),
						point,
						asset,
						selectedFallback and asset == nil
					)
				end
			end
		elseif layer.kind == "edges" then
			local thickness, margin = layer.thickness or 8, layer.margin or 0
			local sides: { "top" | "right" | "bottom" | "left" } = layer.sides or { "top", "right", "bottom", "left" }
			for _, edge in sides do
				local horizontal = edge == "top" or edge == "bottom"
				local endPoint = edge == "bottom" or edge == "right"
				local size = if horizontal
					then D2.new(1, -margin * 2, 0, thickness)
					else D2.new(0, thickness, 1, -margin * 2)
				local position = if horizontal
					then D2.new(0, margin, if endPoint then 1 else 0, 0)
					else D2.new(if endPoint then 1 else 0, 0, 0, margin)
				local anchor = if horizontal
					then V2.new(0, if endPoint then 1 else 0)
					else V2.new(if endPoint then 1 else 0, 0)
				image(layer, name .. edge, size, position, anchor, nil, selectedFallback)
			end
		elseif layer.kind == "plaque" then
			local size = if type(layer.size) == "table" then layer.size else { w = 120, h = 30 }
			local edge = layer.edge or "top"
			local horizontal = edge == "top" or edge == "bottom"
			local endPoint = edge == "bottom" or edge == "right"
			local overhang = layer.overhang or 0
			local reach = (if horizontal then size.h else size.w) / 2 - overhang
			local offset = if endPoint then -reach else reach
			local position = if horizontal
				then D2.new(0.5, 0, if endPoint then 1 else 0, offset)
				else D2.new(if endPoint then 1 else 0, offset, 0.5, 0)
			image(layer, name, D2.fromOffset(size.w, size.h), position, V2.new(0.5, 0.5), nil, selectedFallback)
		else
			image(layer, name, nil, nil, nil, nil, selectedFallback)
		end
	end
	return output
end
