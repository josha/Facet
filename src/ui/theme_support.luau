--!strict
local robloxTypes = require("./roblox_types")
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")

export type Paint = {
	color: (Engine.RobloxTypes, ThemeTypes.RGB | Color3?) -> Color3?,
	white: (Engine.RobloxTypes) -> Color3,
}

local function luminance(value: Color3): number
	local function linear(channel: number): number
		return if channel <= 0.04045 then channel / 12.92 else ((channel + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * linear(value.R) + 0.7152 * linear(value.G) + 0.0722 * linear(value.B)
end

local function contrast(first: Color3, second: Color3): number
	local a, b = luminance(first), luminance(second)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

local function readableTransparency(ink: Color3, background: Color3, requested: number): number
	local maximum = math.clamp(requested, 0, 1)
	if contrast(ink:Lerp(background, maximum), background) >= 4.5 then
		return maximum
	end
	local low, high = 0, maximum
	for _ = 1, 20 do
		local middle = (low + high) / 2
		if contrast(ink:Lerp(background, middle), background) >= 4.5 then
			low = middle
		else
			high = middle
		end
	end
	return low
end

local function copy<T>(value: T): T
	local source: unknown = value
	if type(source) ~= "table" then
		return value
	end
	local out: { [unknown]: unknown } = {}
	for key, child in value :: { [unknown]: unknown } do
		out[key] = copy(child)
	end
	return (out :: unknown) :: T
end

local skinStates = { default = true, hover = true, pressed = true, selected = true, disabled = true }
local function stateMap(value: unknown): boolean
	if type(value) ~= "table" or next(value :: { [unknown]: unknown }) == nil then
		return false
	end
	for key in value :: { [unknown]: unknown } do
		if not skinStates[key :: string] then
			return false
		end
	end
	return true
end

local function merge<T>(base: T, overrides: unknown): T
	local out = (copy(base) :: unknown) :: { [unknown]: unknown }
	for key, value in (overrides or {}) :: { [unknown]: unknown } do
		if key ~= "base" then
			out[key] = if type(value) == "table"
					and type(out[key]) == "table"
					and #(value :: { unknown }) == 0
					and not stateMap(value)
				then merge(out[key], value)
				else copy(value)
		end
	end
	return (out :: unknown) :: T
end

local function read<T>(source: Engine.Input<T>, use: ComposeTypes.Use?): T
	if type(source) == "function" then
		return (source :: (ComposeTypes.Use) -> T)(use or function<U>(value: ComposeTypes.ReadOnlyValue<U>): U
			return value:peek()
		end)
	end
	if type(source) == "table" and type(source.peek) == "function" then
		local readable = source :: ComposeTypes.ReadOnlyValue<T>
		return if use then use(readable) else readable:peek()
	end
	return source :: T
end

local function frozen<T>(value: T): T
	if type(value) ~= "table" or table.isfrozen(value) then
		return value
	end
	for _, child in value :: { [unknown]: unknown } do
		frozen(child)
	end
	return (table.freeze(value) :: unknown) :: T
end

local shadowPresets: { [string]: ThemeTypes.Shadow } = {
	raised = { blurRadius = { offset = 14 }, transparency = 0.35, offset = { y = { offset = 3 } } },
	overlay = { blurRadius = { offset = 24 }, transparency = 0.45, offset = { y = { offset = 8 } } },
}

local function numericMetric(metrics: ThemeTypes.Metrics, path: unknown): number?
	if type(path) ~= "string" or path == "" then
		return nil
	end
	local value: unknown = metrics
	for _, key in string.split(path, ".") do
		if key == "" or type(value) ~= "table" then
			return nil
		end
		value = (value :: { [string]: unknown })[key]
	end
	return if type(value) == "number" and value == value and math.abs(value) < math.huge then value else nil
end

local function paletteFor(package: ThemeTypes.ReadOnlyThemePackage, requested: string?): ThemeTypes.Palette
	local name = requested or package.style.defaultTheme
	for _, palette in package.style.themes do
		if palette.name == name then
			return palette
		end
	end
	return package.style.themes[1]
end

local function typesFor(options: { types: Engine.RobloxTypes? }): Engine.RobloxTypes
	return options.types or robloxTypes()
end

local function font(types: Engine.RobloxTypes, value: ThemeTypes.FontSpec | Font): Font
	if typeof(value) == "Font" then
		return value
	end
	local spec = value :: ThemeTypes.FontSpec
	local family = spec.family or "BuilderSans"
	if not string.find(family, "://", 1, true) then
		family = "rbxasset://fonts/families/" .. family .. ".json"
	end
	return types.Font.new(
		family,
		((types.Enum.FontWeight :: unknown) :: { [string]: Enum.FontWeight })[spec.weight or "Regular"],
		((types.Enum.FontStyle :: unknown) :: { [string]: Enum.FontStyle })[spec.style or "Normal"]
	)
end

local function sameProperties<T>(left: { [string]: T }, right: { [string]: T }): boolean
	for key, value in left do
		if right[key] ~= value then
			return false
		end
	end
	for key in right do
		if left[key] == nil then
			return false
		end
	end
	return true
end

local WEAK_KEYS = table.freeze({ __mode = "k" })

local function weakKeys<K, V>(made: { [K]: V })
	setmetatable(made, WEAK_KEYS)
end

local PALETTES: { [unknown]: unknown } = { style = { themes = true } }

local function deeplySame(left: unknown, right: unknown, ignored: { [unknown]: unknown }?): boolean
	if rawequal(left, right) then
		return true
	end
	if type(left) ~= "table" or type(right) ~= "table" then
		return left == right
	end
	local leftRecord, rightRecord = left :: { [unknown]: unknown }, right :: { [unknown]: unknown }
	local leftCount = 0
	for key, value in leftRecord do
		leftCount += 1
		local skip = if ignored then ignored[key] else nil
		if skip ~= true then
			local other = rightRecord[key]
			if type(value) == "table" then
				if type(other) ~= "table" then
					return false
				end
				if not rawequal(value, other) then
					local nested = if type(skip) == "table" then skip :: { [unknown]: unknown } else nil
					if not deeplySame(value, other, nested) then
						return false
					end
				end
			elseif value ~= other then
				return false
			end
		end
	end
	local rightCount = 0
	for _ in rightRecord do
		rightCount += 1
	end
	if leftCount ~= rightCount then
		return false
	end
	return true
end

local metatableOf = (getmetatable :: unknown) :: (unknown) -> unknown
local function deeplyFrozen(value: unknown, visited: { [unknown]: boolean }): boolean
	if type(value) ~= "table" then
		return true
	end
	if metatableOf(value) ~= nil then
		return false
	end
	local record = value :: { [unknown]: unknown }
	if not table.isfrozen(record) then
		return false
	end
	if visited[record] then
		return true
	end
	visited[record] = true
	for key, child in record do
		if type(key) == "table" and not deeplyFrozen(key, visited) then
			return false
		end
		if type(child) == "table" and not deeplyFrozen(child, visited) then
			return false
		end
	end
	return true
end

local frozenPackages: { [ThemeTypes.ReadOnlyThemePackage]: boolean } = setmetatable({}, { __mode = "k" })
local sameBesidesCache: { [ThemeTypes.ReadOnlyThemePackage]: { [ThemeTypes.ReadOnlyThemePackage]: boolean } } = {}
weakKeys(sameBesidesCache)

local function keyOrder(left: unknown, right: unknown): boolean
	local leftType, rightType = type(left), type(right)
	if leftType ~= rightType then
		return leftType < rightType
	end
	return tostring(left) < tostring(right)
end

local function describe(value: unknown, ignored: { [unknown]: unknown }?, parts: { string })
	if type(value) ~= "table" then
		table.insert(parts, typeof(value))
		table.insert(parts, ":")
		table.insert(parts, tostring(value))
		table.insert(parts, ";")
		return
	end
	local record = value :: { [unknown]: unknown }
	local keys: { unknown } = {}
	for key in record do
		if not (ignored and ignored[key] == true) then
			table.insert(keys, key)
		end
	end
	table.sort(keys, keyOrder)
	table.insert(parts, "{")
	for _, key in keys do
		table.insert(parts, tostring(key))
		table.insert(parts, "=")
		local skip = if ignored then ignored[key] else nil
		describe(record[key], if type(skip) == "table" then skip :: { [unknown]: unknown } else nil, parts)
	end
	table.insert(parts, "}")
end

local function sealed(package: ThemeTypes.ReadOnlyThemePackage): boolean
	local known = frozenPackages[package]
	if known == nil then
		known = deeplyFrozen(package, {})
		frozenPackages[package] = known
	end
	return known
end

local function contentKey(package: ThemeTypes.ReadOnlyThemePackage): string
	local parts: { string } = {}
	describe(package, nil, parts)
	return table.concat(parts)
end

local function sameBesidesPalettes(
	left: ThemeTypes.ReadOnlyThemePackage?,
	right: ThemeTypes.ReadOnlyThemePackage?
): boolean
	if left == right then
		return true
	end
	if left == nil or right == nil then
		return false
	end
	if not sealed(left) or not sealed(right) then
		return deeplySame(left, right, PALETTES)
	end
	local byLeft = sameBesidesCache[left]
	if byLeft ~= nil then
		local cached = byLeft[right]
		if cached ~= nil then
			return cached
		end
	else
		byLeft = {}
		weakKeys(byLeft)
		sameBesidesCache[left] = byLeft
	end
	local same = deeplySame(left, right, PALETTES)
	byLeft[right] = same
	local byRight = sameBesidesCache[right]
	if byRight == nil then
		byRight = {}
		weakKeys(byRight)
		sameBesidesCache[right] = byRight
	end
	byRight[left] = same
	return same
end

local function neutralBase(
	neutral: ThemeTypes.ReadOnlyThemePackage,
	colors: { [string]: ThemeTypes.RGB }?
): ThemeTypes.Palette
	local surface = if colors then colors.surface else nil
	local base = neutral.style.themes[1]
	if type(surface) == "table" then
		local rgb = surface
		local function linear(channel: number): number
			return if channel <= 0.04045 then channel / 12.92 else ((channel + 0.055) / 1.055) ^ 2.4
		end
		if 0.2126 * linear(rgb.r) + 0.7152 * linear(rgb.g) + 0.0722 * linear(rgb.b) > 0.18 then
			for _, entry in neutral.style.themes do
				if entry.name == "Light" then
					base = entry
				end
			end
		end
	end
	return base
end

local function controlSelectedArtwork(
	package: ThemeTypes.ReadOnlyThemePackage,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	types: Engine.RobloxTypes,
	paint: Paint
): ({ asset: string, rotation: number?, tint: ThemeTypes.RGB? }?, number?, boolean)
	local plate = if package.chrome then package.chrome.control else nil
	local layers: { ThemeTypes.SkinLayer } = if plate == nil
		then {}
		elseif plate.kind == "layered" then plate.layers or {}
		else { plate }
	for index, layer in layers do
		local variants: { read selected: ThemeTypes.AssetLink? }? = if type(layer.asset) == "table"
			then layer.asset
			else nil
		local link = if variants then variants.selected else nil
		if link then
			local selected: { asset: string, rotation: number?, tint: ThemeTypes.RGB? } = if type(link) == "string"
				then { asset = link }
				else link
			if package.assets and package.assets[selected.asset] then
				for _, theme in package.style.themes do
					local swatch = merge(neutralBase(neutral, theme.colors).colors, theme.colors)
					local fill, ink = paint.color(types, swatch.accent), paint.color(types, swatch.onAccent)
					if fill and ink and luminance(ink) <= luminance(fill) then
						return selected, index, true
					end
				end
			end
			return selected, index, false
		end
	end
	return nil, nil, false
end

local PLATE = "plate-"

local function chromeLayer(chrome: { [string]: ThemeTypes.SkinLayer }?, slot: string): ThemeTypes.SkinLayer?
	if chrome == nil then
		return nil
	end
	local layer = chrome[slot]
	if layer == nil and string.sub(slot, 1, #PLATE) == PLATE then
		return chrome.panel
	end
	return layer
end

local function plateProblem(package: ThemeTypes.ReadOnlyThemePackage?, wanted: unknown): string?
	if type(wanted) ~= "string" or string.match(wanted, "^%a%w*$") == nil then
		return "plate is the name of a plate in finish.plates of the theme"
	end
	local chrome: { [string]: ThemeTypes.SkinLayer }? = if package then package.chrome or {} else nil
	if chrome == nil or chrome[PLATE .. wanted] ~= nil then
		return nil
	end
	local names: { string } = {}
	for key in chrome do
		if string.sub(key, 1, #PLATE) == PLATE then
			table.insert(names, string.sub(key, #PLATE + 1))
		end
	end
	table.sort(names)
	return if #names > 0
		then `the theme has no plate named {wanted}. It has: {table.concat(names, ", ")}`
		else `the theme has no plate named {wanted}. Name it in finish.plates of the theme`
end

local function plateReach(package: ThemeTypes.ReadOnlyThemePackage?): number
	if package == nil then
		return 0
	end
	local reach = 0
	local chrome: { [string]: ThemeTypes.SkinLayer } = package.chrome or {}
	local slots = { "panel", "control" }
	for slot in chrome do
		if string.sub(slot, 1, #PLATE) == PLATE then
			table.insert(slots, slot)
		end
	end
	for _, slot in slots do
		local recipe = chrome[slot]
		local declared: unknown = if recipe then recipe.shadow else nil
		local shadow: ThemeTypes.Shadow? = if type(declared) == "string"
			then (package.style.shadows or {})[declared] or shadowPresets[declared]
			elseif type(declared) == "table" then declared :: ThemeTypes.Shadow
			else nil
		if shadow and shadow.enabled ~= false then
			local function offsetOf(value: ThemeTypes.ShadowAxis?): number
				return if value and value.offset then value.offset else 0
			end
			local offset, spread = shadow.offset, shadow.spread
			local dx = math.abs(offsetOf(offset and offset.x)) + offsetOf(spread and spread.x)
			local dy = math.abs(offsetOf(offset and offset.y)) + offsetOf(spread and spread.y)
			reach = math.max(reach, offsetOf(shadow.blurRadius) + math.max(dx, dy))
		end
	end
	local rules: { ThemeTypes.Rule } = package.rules or {}
	for _, rule in rules do
		local selector = rule.selector
		local properties = rule.properties or rule.props
		if type(selector) == "string" and string.find(selector, "::UIStroke", 1, true) and properties then
			local thickness = properties.Thickness
			if type(thickness) == "number" then
				reach = math.max(reach, thickness)
			end
		end
	end
	return math.ceil(math.max(0, reach))
end

return {
	neutralBase = neutralBase,
	controlSelectedArtwork = controlSelectedArtwork,
	contrast = contrast,
	readableTransparency = readableTransparency,
	copy = copy,
	merge = merge,
	read = read,
	frozen = frozen,
	shadowPresets = shadowPresets,
	plateReach = plateReach,
	chromeLayer = chromeLayer,
	plateProblem = plateProblem,
	PLATE = PLATE,
	numericMetric = numericMetric,
	paletteFor = paletteFor,
	typesFor = typesFor,
	font = font,
	sameProperties = sameProperties,
	deeplySame = deeplySame,
	deeplyFrozen = deeplyFrozen,
	sameBesidesPalettes = sameBesidesPalettes,
	sealed = sealed,
	contentKey = contentKey,
	weakKeys = weakKeys,
}
