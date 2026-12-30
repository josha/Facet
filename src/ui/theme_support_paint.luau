--!strict
--!native
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")

export type Paint = {
	color: (Engine.RobloxTypes, ThemeTypes.RGB | Color3?) -> Color3?,
	white: (Engine.RobloxTypes) -> Color3,
}

local ROLE_FALLBACKS: { [string]: string } = {
	selection = "accent",
	onSelection = "onAccent",
	inverseSurface = "contentStrong",
	onInverse = "surface",
	tableHeader = "control",
	tableRow = "control",
	tableRowAlternate = "controlHover",
}
table.freeze(ROLE_FALLBACKS)

local function linear(channel: number): number
	return if channel <= 0.04045 then channel / 12.92 else ((channel + 0.055) / 1.055) ^ 2.4
end

local function luminance(value: Color3): number
	return 0.2126 * linear(value.R) + 0.7152 * linear(value.G) + 0.0722 * linear(value.B)
end

local function rgbLuminance(value: ThemeTypes.RGB): number
	return 0.2126 * linear(value.r) + 0.7152 * linear(value.g) + 0.0722 * linear(value.b)
end

local function rgbContrast(first: ThemeTypes.RGB, second: ThemeTypes.RGB): number
	local a, b = rgbLuminance(first), rgbLuminance(second)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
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

local shadowPresets: { [string]: ThemeTypes.Shadow } = {
	raised = { blurRadius = { offset = 14 }, transparency = 0.35, offset = { y = { offset = 3 } } },
	overlay = { blurRadius = { offset = 24 }, transparency = 0.45, offset = { y = { offset = 8 } } },
}

local function shadowFor(
	package: ThemeTypes.ReadOnlyThemePackage,
	declared: string | ThemeTypes.Shadow?
): ThemeTypes.Shadow?
	return if type(declared) == "string"
		then (package.style.shadows or {})[declared] or shadowPresets[declared]
		else declared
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
		local shadow = shadowFor(package, if recipe then recipe.shadow else nil)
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
	ROLE_FALLBACKS = ROLE_FALLBACKS,
	linear = linear,
	luminance = luminance,
	rgbLuminance = rgbLuminance,
	rgbContrast = rgbContrast,
	contrast = contrast,
	readableTransparency = readableTransparency,
	shadowPresets = shadowPresets,
	shadowFor = shadowFor,
	paletteFor = paletteFor,
	PLATE = PLATE,
	chromeLayer = chromeLayer,
	plateProblem = plateProblem,
	plateReach = plateReach,
}
