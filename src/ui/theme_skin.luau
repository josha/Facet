--!strict
local dataModel = require("./ambient")
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local decoration = require("./native_decoration")
local support = require("./theme_support")
local assembleLayers = require("./theme_skin_layers")

local read, typesFor, deeplyFrozen = support.read, support.typesFor, support.deeplyFrozen

local function variantAsset(
	value: ThemeTypes.AssetSource?,
	state: ThemeTypes.SkinState,
	selected: boolean
): (string?, { rotation: number?, tint: ThemeTypes.RGB? })
	if type(value) == "string" then
		return value, {}
	end
	if type(value) ~= "table" then
		return nil, {}
	end
	local linked = ((value :: unknown) :: { asset: unknown }).asset
	if linked ~= nil then
		return linked :: string, value :: { asset: string, rotation: number?, tint: ThemeTypes.RGB? }
	end
	local variants = value :: ThemeTypes.AssetVariants
	local chosen = (
		if state == "hover"
			then variants.hover
			elseif state == "pressed" then variants.pressed
			elseif state == "selected" then variants.selected
			elseif state == "disabled" then variants.disabled
			else nil
	)
		or (if selected then variants.selected else nil)
		or variants.default
	if type(chosen) == "table" then
		return chosen.asset, chosen
	end
	return chosen, {}
end

type ImageLayer = assembleLayers.ImageLayer

type MountedImage = {
	node: ImageLabel,
	properties: ImageLayer,
	caption: ComposeTypes.Value<ImageLayer>?,
	visible: boolean,
}

local function grown(types: Engine.RobloxTypes, value: ImageLayer, fit: Vector2): UDim2
	local size = value.Size
	if not value.text or fit.X <= 0 then
		return size
	end
	local inset: ThemeTypes.Insets = value.textInsets or {}
	return types.UDim2.new(
		size.X.Scale,
		math.max(size.X.Offset, math.ceil(fit.X) + (inset.left or 0) + (inset.right or 0)),
		size.Y.Scale,
		math.max(size.Y.Offset, math.ceil(fit.Y) + (inset.top or 0) + (inset.bottom or 0))
	)
end

local function setTag(target: GuiObject, tag: string, wanted: boolean)
	if wanted then
		target:AddTag(tag)
	else
		target:RemoveTag(tag)
	end
end

return function(
	neutral: ThemeTypes.ReadOnlyThemePackage,
	paint: support.Paint,
	Compose: typeof(ComposeTypes),
	runtime: ComposeTypes.Runtime,
	packageOrReadable: Engine.Input<ThemeTypes.ReadOnlyThemePackage>?,
	slot: string,
	options: ThemeTypes.SkinOptions?
): Frame
	local color, white = paint.color, paint.white
	local settings: ThemeTypes.SkinOptions = options or {}
	local function shadowTransparency(base: number, use: ComposeTypes.Use): number
		local fade = math.clamp(read<<number?>>(settings.shadowTransparency, use) or 0, 0, 1)
		return if fade == 0 then base else 1 - (1 - base) * (1 - fade)
	end
	local types, Host = typesFor(settings), (runtime.constructors :: unknown) :: Engine.Host
	local function skinFrame(content: ComposeTypes.Child?): Frame
		return Host.Frame "Skin" {
			Size = settings.Size or types.UDim2.fromScale(1, 1),
			AnchorPoint = settings.AnchorPoint or types.Vector2.new(0, 0),
			Position = settings.Position or types.UDim2.fromScale(0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = settings.ZIndex or 0,
			content,
		}
	end
	local function shaded(fill: Color3, share: number): Color3
		return fill:Lerp(color(types, { r = 0, g = 0, b = 0 }) :: Color3, math.clamp(share, 0, 1))
	end
	local D2, V2 = types.UDim2, types.Vector2
	local function axis(value: ThemeTypes.ShadowAxis?): (number, number)
		local resolved: ThemeTypes.ShadowAxis = value or {}
		return resolved.scale or 0, resolved.offset or 0
	end
	local function pair(value: ThemeTypes.ShadowPair?): UDim2
		local resolved: ThemeTypes.ShadowPair = value or {}
		local x, xo = axis(resolved.x)
		local y, yo = axis(resolved.y)
		return D2.new(x, xo, y, yo)
	end
	if not Compose.isValue(packageOrReadable) and type(packageOrReadable) ~= "function" then
		local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(packageOrReadable) or neutral
		local chrome = package.chrome
		local recipe = support.chromeLayer(chrome, slot)
		if recipe == nil or recipe.kind == "native" or recipe.kind == "none" then
			local root = skinFrame()
			local declaredShadow = recipe and recipe.shadow
			local shadow = support.shadowFor(package, declaredShadow)
			if type(declaredShadow) == "string" then
				assert(shadow ~= nil, "Facet theme unknown shadow preset")
			end
			if shadow then
				local plain = color(types, shadow.color or { r = 0, g = 0, b = 0 }) :: Color3
				local tone: Engine.Input<Color3> = plain
				if shadow.shade ~= nil and settings.fill ~= nil then
					tone = function(use: ComposeTypes.Use): Color3
						return shaded(read<<Color3>>(settings.fill, use), shadow.shade or 0)
					end
				end
				runtime.mount(function()
					return Host.UIShadow "ChromeShadow" {
						Color = tone,
						Transparency = if settings.shadowTransparency == nil
							then shadow.transparency or 0.5
							else function(use: ComposeTypes.Use)
								return shadowTransparency(shadow.transparency or 0.5, use)
							end,
						ZIndex = shadow.zIndex or -1,
						Enabled = shadow.enabled ~= false,
						BlurRadius = types.UDim.new(axis(shadow.blurRadius)),
						Offset = pair(shadow.offset),
						Spread = pair(shadow.spread),
					}
				end, settings.target or root)
			end
			if settings.target ~= nil then
				root.Size = D2.fromOffset(0, 0)
				root.Visible = false
			end
			return root
		end
	end
	type CompiledLayers = {
		package: ThemeTypes.ReadOnlyThemePackage,
		emphasis: ThemeTypes.ReadOnlyThemePackage?,
		state: ThemeTypes.SkinState,
		selected: boolean,
		direction: string?,
		fit: number?,
		layers: { ImageLayer },
	}
	local compiled: { CompiledLayers } = {}
	local overText = settings.target ~= nil and settings.target:IsA("TextBox")
	local function buildLayers(use: ComposeTypes.Use): { ImageLayer }
		local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(packageOrReadable, use) or neutral
		local chrome = package.chrome
		local recipe = support.chromeLayer(chrome, slot)
		if recipe == nil or recipe.kind == "native" or recipe.kind == "none" or overText then
			return {}
		end
		local state = read<<ThemeTypes.SkinState?>>(settings.state, use) or "default"
		local emphasis = if slot == "control"
			then read<<ThemeTypes.ReadOnlyThemePackage?>>(settings.emphasisTheme, use)
			else nil
		local selected = read<<boolean?>>(settings.selected, use) == true
		local direction = if slot == "barCap"
			then read<<"btt" | "ltr" | "rtl" | "ttb"?>>(settings.direction, use) or "ltr"
			else nil
		local fit = read<<number?>>(settings.fit, use)
		for _, cached in compiled do
			if
				cached.package == package
				and cached.emphasis == emphasis
				and cached.state == state
				and cached.selected == selected
				and cached.direction == direction
				and cached.fit == fit
			then
				return cached.layers
			end
		end
		local output = assembleLayers(
			variantAsset,
			types,
			paint,
			neutral,
			package,
			recipe,
			slot,
			state,
			emphasis,
			selected,
			direction,
			fit,
			settings.ZIndex or 0
		)
		if deeplyFrozen(package, {}) then
			local snapshot: CompiledLayers = {
				package = package,
				emphasis = emphasis,
				state = state,
				selected = selected,
				direction = direction,
				fit = fit,
				layers = output,
			}
			table.insert(compiled, 1, snapshot)
			if #compiled > 2 then
				table.remove(compiled)
			end
		end
		return output
	end
	local target = settings.target
	local function labelled(use: ComposeTypes.Use?): boolean
		local label = settings.label
		return label ~= nil and (read<<string?>>(label, use) or "") ~= ""
	end
	local function createImage(initial: ImageLayer): MountedImage
		local shown = not initial.text or labelled()
		local properties: Engine.ImageLabelProps = {
			Name = initial.id,
			Visible = shown,
			Image = initial.Image,
			Size = initial.Size,
			Position = initial.Position,
			AnchorPoint = initial.AnchorPoint,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = settings.ZIndex or 0,
			ScaleType = initial.ScaleType,
			TileSize = initial.TileSize,
			SliceCenter = initial.SliceCenter,
			SliceScale = initial.SliceScale,
			ResampleMode = initial.ResampleMode,
			Rotation = initial.Rotation,
			ImageColor3 = initial.ImageColor3,
		}
		local captionSource: ComposeTypes.Value<ImageLayer>?
		local fit = Compose.cell(V2.new(0, 0))
		if settings.label then
			local current = Compose.cell(initial)
			captionSource = current
			properties[#properties + 1] = Compose.show(function(use: ComposeTypes.Use)
				return use(current).text == true and labelled(use)
			end, function()
				local padding: Engine.UIPaddingNativeProps = {
					PaddingLeft = function(use: ComposeTypes.Use)
						local inset: ThemeTypes.Insets = use(current).textInsets or {}
						return types.UDim.new(0, inset.left or 0)
					end,
					PaddingRight = function(use: ComposeTypes.Use)
						local inset: ThemeTypes.Insets = use(current).textInsets or {}
						return types.UDim.new(0, inset.right or 0)
					end,
					PaddingTop = function(use: ComposeTypes.Use)
						local inset: ThemeTypes.Insets = use(current).textInsets or {}
						return types.UDim.new(0, inset.top or 0)
					end,
					PaddingBottom = function(use: ComposeTypes.Use)
						local inset: ThemeTypes.Insets = use(current).textInsets or {}
						return types.UDim.new(0, inset.bottom or 0)
					end,
				}
				local label = Host.TextLabel "PlaqueCaption" {
					Text = settings.label,
					Size = D2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 1,
					TextXAlignment = types.Enum.TextXAlignment.Center,
					Host.UIPadding(padding),
				}
				label:AddTag("facet-skin-caption-text")
				local bounds =
					runtime.observe(label, "TextBounds", if dataModel() then { frame = true, poll = true } else nil)
				Compose.watch(function(use: ComposeTypes.Use)
					fit:set(use(bounds) :: Vector2)
				end)
				Compose.cleanup(function()
					fit:set(V2.new(0, 0))
				end)
				return label
			end)
		end
		local node = Host.ImageLabel(properties)
		node:AddTag("facet-skin-art")
		node:AddTag(
			"facet-skin-art-" .. (if string.sub(slot, 1, #support.PLATE) == support.PLATE then "panel" else slot)
		)
		if captionSource then
			local current = captionSource
			Compose.watch(function(use: ComposeTypes.Use)
				local size = grown(types, use(current), use(fit))
				if node.Size ~= size then
					node.Size = size
				end
			end)
		end
		return { node = node, properties = initial, caption = captionSource, visible = shown }
	end
	local function applyImage(record: MountedImage, value: ImageLayer?, visible: boolean)
		local node, previous = record.node, record.properties
		if record.visible ~= visible then
			node.Visible = visible
			record.visible = visible
		end
		if value then
			if value.id ~= previous.id then
				node.Name = value.id
			end
			if value.Image ~= previous.Image then
				node.Image = value.Image
			end
			if value.Size ~= previous.Size then
				node.Size = value.Size
			end
			if value.Position ~= previous.Position then
				node.Position = value.Position
			end
			if value.AnchorPoint ~= previous.AnchorPoint then
				node.AnchorPoint = value.AnchorPoint
			end
			if value.ScaleType ~= previous.ScaleType then
				node.ScaleType = value.ScaleType
			end
			if value.TileSize ~= previous.TileSize then
				node.TileSize = value.TileSize
			end
			if value.SliceCenter ~= previous.SliceCenter then
				node.SliceCenter = value.SliceCenter
			end
			if value.SliceScale ~= previous.SliceScale then
				node.SliceScale = value.SliceScale
			end
			if value.ResampleMode ~= previous.ResampleMode then
				node.ResampleMode = value.ResampleMode
			end
			if value.Rotation ~= previous.Rotation then
				node.Rotation = value.Rotation
			end
			if value.ImageColor3 ~= previous.ImageColor3 then
				node.ImageColor3 = value.ImageColor3
			end
			local caption = record.caption
			if caption and value ~= previous then
				caption:set(value)
			end
			record.properties = value
		end
	end
	local activeLayers: { ImageLayer } = {}
	local boundary: GuiObject? = nil
	local slots: ComposeTypes.Value<{ number }> = Compose.cell({})
	local mounted: { [number]: MountedImage } = {}
	local images = Compose.keyed({
		from = slots,
		render = function(current: ComposeTypes.ReadOnlyValue<number>)
			local index = current:peek()
			local record = createImage(activeLayers[index])
			mounted[index] = record
			Compose.cleanup(function()
				mounted[index] = nil
			end)
			return record.node
		end,
	})
	local artTransparency = settings.artTransparency
	local root = skinFrame(if artTransparency
		then Compose.show(function(use: ComposeTypes.Use)
			return #use(slots) > 0
		end, function()
			return Host.CanvasGroup "ArtFade" {
				Size = D2.fromScale(1, 1),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				GroupTransparency = artTransparency,
				images,
			}
		end)
		else images)
	Compose.watch(function(use: ComposeTypes.Use)
		local active = buildLayers(use)
		activeLayers = active
		if boundary and boundary.Visible ~= (#active > 0) then
			boundary.Visible = #active > 0
		end
		local previousSlots = slots:peek()
		local count = math.max(#active, math.min(#previousSlots, 16))
		if count ~= #previousSlots then
			local nextSlots: { number } = {}
			for index = 1, count do
				nextSlots[index] = index
			end
			slots:set(nextSlots)
		end
		local titled = labelled(use)
		for index, record in mounted do
			local layer = active[index]
			applyImage(record, layer, layer ~= nil and (not layer.text or titled))
		end
		local plaque = false
		for _, layer in active do
			if layer.text and titled then
				plaque = true
			end
		end
		if settings.onCaption then
			settings.onCaption(plaque)
		end
		if target then
			setTag(target, "facet-skinned", #active > 0)
			setTag(target, "facet-skin-caption", plaque)
		end
	end)
	local shadow = Compose.formula(function(use: ComposeTypes.Use)
		local package = read<<ThemeTypes.ReadOnlyThemePackage?>>(packageOrReadable, use) or neutral
		local chrome = package.chrome
		local recipe = support.chromeLayer(chrome, slot)
		local value = if recipe then recipe.shadow else nil
		local resolved = support.shadowFor(package, value)
		assert(resolved ~= nil or value == nil, "Facet theme unknown shadow preset")
		return resolved
	end)
	local previousShadow: ThemeTypes.Shadow?
	local retainedShadow = Compose.formula(function(use: ComposeTypes.Use): ThemeTypes.Shadow?
		local current = use(shadow)
		if current then
			previousShadow = current :: ThemeTypes.Shadow
		end
		return previousShadow
	end)
	runtime.mountFragment(function()
		return {
			Compose.show(retainedShadow, function()
				local properties: Engine.UIShadowNativeProps = {
					Name = "ChromeShadow",
					Color = function(use: ComposeTypes.Use)
						local current = use(retainedShadow) :: ThemeTypes.Shadow
						if current.shade ~= nil and settings.fill ~= nil then
							return shaded(read<<Color3>>(settings.fill, use), current.shade)
						end
						return color(types, current.color or { r = 0, g = 0, b = 0 }) :: Color3
					end,
					Transparency = function(use: ComposeTypes.Use)
						return shadowTransparency((use(retainedShadow) :: ThemeTypes.Shadow).transparency or 0.5, use)
					end,
					ZIndex = function(use: ComposeTypes.Use)
						return (use(retainedShadow) :: ThemeTypes.Shadow).zIndex or -1
					end,
					Enabled = function(use: ComposeTypes.Use)
						local current = use(shadow)
						return current ~= nil and (current :: ThemeTypes.Shadow).enabled ~= false
					end,
					BlurRadius = function(use: ComposeTypes.Use)
						return types.UDim.new(axis((use(retainedShadow) :: ThemeTypes.Shadow).blurRadius))
					end,
					Offset = function(use: ComposeTypes.Use)
						return pair((use(retainedShadow) :: ThemeTypes.Shadow).offset)
					end,
					Spread = function(use: ComposeTypes.Use)
						return pair((use(retainedShadow) :: ThemeTypes.Shadow).spread)
					end,
				}
				return Host.UIShadow(properties)
			end),
		}
	end, settings.target or root)
	local decorated = decoration(Compose, runtime, types, settings.target, root)
	local target = settings.target
	if target ~= nil and target.AutomaticSize ~= types.Enum.AutomaticSize.None then
		boundary = decorated
		if #activeLayers == 0 then
			decorated.Visible = false
		end
	end
	return decorated :: Frame
end
