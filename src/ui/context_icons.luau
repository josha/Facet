--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")
local standardIcons = require("./icons")
local iconStrokes = require("./icon_strokes")
local support = require("./theme_support")
local NATIVE_KEYS = table.freeze({ "ref" })
local STYLED: ComposeTypes.ObserveOptions = { styled = true }

type Glyph = { read text: string?, read codepoint: number?, read font: (Font | Theme.FontSpec)? }
type Drawn = string | Glyph

return function(ctx: Shared.Context, config: Shared.Config, themes: Theme.Themes, live: (unknown) -> boolean)
	local Compose, runtime, types, Host = ctx.Compose, ctx.runtime, ctx.types, ctx.Host
	local Enum = types.Enum
	local function registry(use: ComposeTypes.Use?): Theme.IconRegistry
		local package: Theme.IconRegistry = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use) or {}
		local overrides = ctx.read<<{ [string]: Theme.IconEntry }?>>(config.icons, use)
		if overrides then
			package = { icons = overrides, assets = package.assets }
		end
		return package
	end
	function ctx.iconShows(name: string): boolean
		if name == "" then
			return false
		end
		return string.match(name, "^rbx") ~= nil
			or themes.resolveIcon(registry(), name, "default") ~= nil
			or standardIcons.textGlyph(name)
	end
	function ctx.iconVaries(name: Shared.Input<Theme.ResolvedIcon?>?): boolean
		if name == nil then
			return false
		end
		if live(name) or live(config.theme) or live(config.icons) then
			return true
		end
		local requested = ctx.read<<Theme.ResolvedIcon?>>(name)
		if type(requested) ~= "string" or requested == "" or string.match(requested, "^rbx") then
			return false
		end
		local package = registry()
		local resting = themes.resolveIcon(package, requested, "default")
		return themes.resolveIcon(package, requested, "hover") ~= resting
			or themes.resolveIcon(package, requested, "pressed") ~= resting
			or themes.resolveIcon(package, requested, "selected") ~= resting
			or themes.resolveIcon(package, requested, "disabled") ~= resting
	end
	local function glyphText(glyph: Glyph): string
		local text = glyph.text
		if text ~= nil then
			return text
		end
		local point = glyph.codepoint
		assert(
			type(point) == "number" and point % 1 == 0 and point >= 0 and point <= 0x10FFFF,
			`Facet icon glyph codepoint {tostring(point)} must be an integer from 0 to 0x10FFFF`
		)
		return utf8.char(point)
	end
	local function glyphFace(glyph: Glyph): Font
		if glyph.text ~= nil then
			return support.font(types, {})
		end
		local font = glyph.font
		assert(font ~= nil, "Facet icon glyph requires a font")
		return support.font(types, font)
	end
	local function glyphLabel(icon: ImageLabel, glyph: (ComposeTypes.Use?) -> Glyph, changing: boolean): TextLabel
		local box = runtime.observe(icon, "Size")
		local measured = ctx.observe.AbsoluteSize(icon)
		local ink = runtime.observe(icon, "ImageColor3", STYLED)
		local fade = runtime.observe(icon, "ImageTransparency", STYLED)
		local native: Shared.TextLabelProps = {
			Name = "Glyph",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = types.UDim2.fromScale(1, 1),
			AutoLocalize = false,
			TextScaled = false,
			TextWrapped = false,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextColor3 = function(use: ComposeTypes.Use): Color3
				local color = use(ink)
				assert(typeof(color) == "Color3")
				return color
			end,
			TextTransparency = function(use: ComposeTypes.Use): number
				local amount = use(fade)
				assert(type(amount) == "number")
				return amount
			end,
			Text = if changing
				then function(use: ComposeTypes.Use): string
					return glyphText(glyph(use))
				end
				else glyphText(glyph()),
			FontFace = if changing
				then function(use: ComposeTypes.Use): Font
					return glyphFace(glyph(use))
				end
				else glyphFace(glyph()),
			TextSize = function(use: ComposeTypes.Use): number
				local size = use(box)
				assert(typeof(size) == "UDim2")
				local authored = math.min(size.X.Offset, size.Y.Offset)
				if authored > 0 then
					return authored
				end
				local area = use(measured)
				return math.max(0, math.round(math.min(area.X, area.Y)))
			end,
		}
		return ctx.styled(Host.TextLabel(native), "icon-glyph")
	end
	local function armGlyph(icon: ImageLabel, resolved: (ComposeTypes.Use?) -> Drawn?)
		local last: Glyph? = nil
		local function current(use: ComposeTypes.Use?): Glyph
			local found = resolved(use)
			if type(found) == "table" then
				last = found
			end
			return assert(last)
		end
		runtime.mountFragment(function()
			return {
				Compose.show(function(use: ComposeTypes.Use): boolean
					return type(resolved(use)) == "table"
				end, function()
					return glyphLabel(icon, current, true)
				end),
			}
		end, icon)
	end
	local strokePoints: { [iconStrokes.Stroke]: { Path2DControlPoint } } = {}
	local function pointsOf(stroke: iconStrokes.Stroke): { Path2DControlPoint }
		local cached = strokePoints[stroke]
		if cached then
			return cached
		end
		local points: { Path2DControlPoint } = {}
		for _, point in stroke.points do
			table.insert(
				points,
				types.Path2DControlPoint.new(
					types.UDim2.fromScale(point[1], point[2]),
					types.UDim2.new(),
					types.UDim2.new()
				)
			)
		end
		strokePoints[stroke] = points
		return points
	end
	local prototypes: { [iconStrokes.Stroke]: Path2D } = {}
	local function strokeThickness(icon: ImageLabel): number
		local size = icon.Size
		return math.max(1, math.min(size.X.Offset, size.Y.Offset) / 12)
	end
	local function strokePath(icon: ImageLabel, stroke: iconStrokes.Stroke, thickness: number): Path2D
		local prototype = prototypes[stroke]
		local path: Path2D
		if prototype and prototype.Parent ~= nil then
			path = prototype:Clone()
		else
			path = ctx.styled(Host.Path2D({ Name = "Stroke", Closed = stroke.closed }), "icon-stroke")
			path:SetControlPoints(pointsOf(stroke))
			prototypes[stroke] = path
		end
		path.Thickness = thickness
		path.Parent = icon
		return path
	end
	local function strokePaths(icon: ImageLabel, strokes: { iconStrokes.Stroke })
		local thickness = strokeThickness(icon)
		for _, stroke in strokes do
			strokePath(icon, stroke, thickness)
		end
	end
	local function strokesFor(requested: Theme.ResolvedIcon?): { iconStrokes.Stroke }?
		if type(requested) ~= "string" or not standardIcons.registered(requested) then
			return nil
		end
		return iconStrokes[requested] or iconStrokes[string.match(requested, "^(.+)%.fill$") or requested]
	end
	local function armStrokes(icon: ImageLabel, unsupplied: (ComposeTypes.Use?) -> Theme.ResolvedIcon?)
		local paths: { Path2D } = {}
		local owner = assert(Compose.currentOwner())
		Compose.watch(function(use: ComposeTypes.Use)
			local strokes = strokesFor(unsupplied(use)) or {}
			local thickness = strokeThickness(icon)
			for index, stroke in strokes do
				local path = paths[index]
				if path then
					path.Closed = stroke.closed
					path:SetControlPoints(pointsOf(stroke))
				else
					paths[index] = Compose.withOwner(owner, function(): Path2D
						return strokePath(icon, stroke, thickness)
					end)
				end
			end
			for index = #paths, #strokes + 1, -1 do
				paths[index]:Destroy()
				paths[index] = nil
			end
		end)
		Compose.cleanup(function()
			for _, path in paths do
				path:Destroy()
			end
		end)
	end
	function ctx.icon(
		name: Shared.Input<Theme.ResolvedIcon?>,
		properties: Shared.ImageLabelNativeProps?,
		state: Shared.Input<Theme.SkinState>?
	): ImageLabel
		local function resolve(use: ComposeTypes.Use?, skin: Theme.SkinState?): Drawn?
			local requested = ctx.read<<Theme.ResolvedIcon?>>(name, use)
			if requested == nil or requested == "" then
				return nil
			end
			if type(requested) ~= "string" then
				return requested
			end
			if string.match(requested, "^rbx") then
				return requested
			end
			local icon = themes.resolveIcon(registry(use), requested, skin)
			if icon == nil and standardIcons.registered(requested) then
				return nil
			end
			if icon == nil and standardIcons.textGlyph(requested) then
				return { text = requested }
			end
			assert(
				icon ~= nil,
				`Facet icon '{requested}' is not a theme icon name, an rbx asset, an emoji or a short symbol; see Icons.names`
			)
			return icon
		end
		local function resolved(use: ComposeTypes.Use?): Drawn?
			return resolve(use, ctx.read<<Theme.SkinState?>>(state, use))
		end
		local changing = live(name) or live(config.theme) or live(config.icons) or live(state)
		local owner = if changing then Compose.currentOwner() else nil
		local icon: ImageLabel? = nil
		local armed = false
		local stroked = false
		local function unsupplied(use: ComposeTypes.Use?): Theme.ResolvedIcon?
			return if resolved(use) == nil then ctx.read<<Theme.ResolvedIcon?>>(name, use) else nil
		end
		local function image(use: ComposeTypes.Use?): string
			local found = resolved(use)
			if type(found) == "string" then
				return found
			end
			if
				found == nil
				and not stroked
				and icon
				and owner
				and strokesFor(ctx.read<<Theme.ResolvedIcon?>>(name, use))
			then
				stroked = true
				local node = icon
				Compose.withOwner(owner, function()
					armStrokes(node, unsupplied)
				end)
			end
			if found ~= nil and not armed and icon and owner then
				armed = true
				local node = icon
				Compose.withOwner(owner, function()
					armGlyph(node, resolved)
				end)
			end
			return ""
		end
		local initial = if changing then nil else resolved()
		local native: Shared.ImageLabelProps = {
			Image = if changing then image else (if type(initial) == "string" then initial else ""),
			BackgroundTransparency = 1,
		}
		local function iconSize(use: ComposeTypes.Use?): UDim2
			local size = ctx.controlSize(config.controlSize, "iconSize", use)
			return types.UDim2.fromOffset(size, size)
		end
		local function resample(use: ComposeTypes.Use?): Enum.ResamplerMode
			local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
			return if package and package.identity.rendering == "pixel"
				then Enum.ResamplerMode.Pixelated
				else Enum.ResamplerMode.Default
		end
		local themeLive = live(config.theme)
		native.Size = if themeLive or live(config.controlSize) then iconSize else iconSize()
		if themeLive then
			native.ResampleMode = resample
		elseif resample() ~= Enum.ResamplerMode.Default then
			native.ResampleMode = resample()
		end
		local made = ctx.styled(Host.ImageLabel(ctx.props(properties or {}, NATIVE_KEYS, native)), "Icon")
		icon = made
		if type(initial) == "table" then
			local glyph = initial
			runtime.mount(function()
				return glyphLabel(made, function()
					return glyph
				end, false)
			end, made)
		elseif changing and type(resolved()) == "table" then
			armed = true
			armGlyph(made, resolved)
		elseif changing and resolved() == nil and strokesFor(ctx.read<<Theme.ResolvedIcon?>>(name)) then
			stroked = true
			armStrokes(made, unsupplied)
		elseif not changing and initial == nil then
			local strokes = strokesFor(ctx.read<<Theme.ResolvedIcon?>>(name))
			if strokes then
				strokePaths(made, strokes)
			end
		end
		return made
	end
end
