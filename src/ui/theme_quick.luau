--!strict
local ThemeTypes = require("./theme_types")

local function toRgb(value: ThemeTypes.QuickColor): ThemeTypes.RGB
	if typeof(value) == "Color3" then
		return { r = value.R, g = value.G, b = value.B }
	end
	if type(value) == "string" then
		local hex = string.gsub(value, "^#", "")
		local r = tonumber(string.sub(hex, 1, 2), 16)
		local g = tonumber(string.sub(hex, 3, 4), 16)
		local b = tonumber(string.sub(hex, 5, 6), 16)
		assert(r ~= nil and g ~= nil and b ~= nil and #hex == 6, `Facet.themes.quick: invalid hex color '{value}'`)
		return { r = r / 255, g = g / 255, b = b / 255 }
	end
	return { r = value.r, g = value.g, b = value.b }
end

local function linear(channel: number): number
	return if channel <= 0.04045 then channel / 12.92 else ((channel + 0.055) / 1.055) ^ 2.4
end

local function luminance(value: ThemeTypes.RGB): number
	return 0.2126 * linear(value.r) + 0.7152 * linear(value.g) + 0.0722 * linear(value.b)
end

local function contrastRatio(a: ThemeTypes.RGB, b: ThemeTypes.RGB): number
	local la, lb = luminance(a), luminance(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

local function mix(from: ThemeTypes.RGB, to: ThemeTypes.RGB, amount: number): ThemeTypes.RGB
	return {
		r = math.clamp(from.r + (to.r - from.r) * amount, 0, 1),
		g = math.clamp(from.g + (to.g - from.g) * amount, 0, 1),
		b = math.clamp(from.b + (to.b - from.b) * amount, 0, 1),
	}
end

local WHITE: ThemeTypes.RGB = { r = 1, g = 1, b = 1 }
local INK_DARK: ThemeTypes.RGB = { r = 0.06, g = 0.07, b = 0.1 }
local INK_LIGHT: ThemeTypes.RGB = { r = 0.94, g = 0.96, b = 0.98 }

local function onColor(ground: ThemeTypes.RGB): ThemeTypes.RGB
	return if contrastRatio(WHITE, ground) >= contrastRatio(INK_DARK, ground) then WHITE else INK_DARK
end

local function toFont(value: (string | Font | ThemeTypes.FontSpec)?, weight: string): (Font | ThemeTypes.FontSpec)?
	if value == nil then
		return nil
	end
	if type(value) == "string" then
		return { family = value, weight = weight }
	end
	if type(value) == "table" then
		return { family = value.family, weight = value.weight or weight, style = value.style }
	end
	return value
end

local ROLE_DEFAULTS: { { role: string, size: number, weight: string, display: boolean } } = {
	{ role = "caption", size = 14, weight = "Regular", display = false },
	{ role = "label", size = 15, weight = "Medium", display = false },
	{ role = "body", size = 16, weight = "Regular", display = false },
	{ role = "control", size = 16, weight = "SemiBold", display = false },
	{ role = "strong", size = 16, weight = "SemiBold", display = false },
	{ role = "heading", size = 20, weight = "Bold", display = true },
	{ role = "title", size = 26, weight = "Bold", display = true },
	{ role = "numeral", size = 22, weight = "Bold", display = true },
}

return function(
	neutral: ThemeTypes.ThemePackage,
	define: (
		ThemeTypes.ThemeDefinition | ThemeTypes.ThemePackage
	) -> (ThemeTypes.ThemePackage?, ThemeTypes.ThemeReport)
): (spec: ThemeTypes.QuickThemeSpec) -> ThemeTypes.ThemePackage
	return function(spec: ThemeTypes.QuickThemeSpec): ThemeTypes.ThemePackage
		assert(
			type(spec) == "table" and type(spec.id) == "string" and spec.id ~= "",
			"Facet.themes.quick: id is required"
		)
		local rawMode = spec.mode
		local mode: "Dark" | "Light" = if rawMode == "Light" or rawMode == "light" then "Light" else "Dark"
		local basePalette = neutral.style.themes[1]
		for _, candidate in neutral.style.themes do
			if candidate.name == mode then
				basePalette = candidate
				break
			end
		end
		local colors: { [string]: ThemeTypes.RGB } = table.clone(basePalette.colors)
		if spec.surface ~= nil then
			colors.surface = toRgb(spec.surface)
		end
		local dark = luminance(colors.surface) < 0.25
		if spec.surfaceStrong ~= nil then
			colors.surfaceStrong = toRgb(spec.surfaceStrong)
		elseif spec.surface ~= nil then
			colors.surfaceStrong = if dark then mix(colors.surface, WHITE, 0.08) else mix(colors.surface, WHITE, 0.5)
		end
		if spec.content ~= nil then
			colors.content = toRgb(spec.content)
		elseif spec.surface ~= nil then
			colors.content = if dark then INK_LIGHT else INK_DARK
		end
		if spec.contentStrong ~= nil then
			colors.contentStrong = toRgb(spec.contentStrong)
		elseif spec.content ~= nil or spec.surface ~= nil then
			colors.contentStrong = if dark then WHITE else INK_DARK
		end
		local pairsList: { { key: string, onKey: string, value: ThemeTypes.QuickColor?, onValue: ThemeTypes.QuickColor? } } =
			{
				{ key = "accent", onKey = "onAccent", value = spec.accent, onValue = spec.onAccent },
				{ key = "danger", onKey = "onDanger", value = spec.danger, onValue = spec.onDanger },
				{ key = "success", onKey = "onSuccess", value = spec.success, onValue = spec.onSuccess },
				{ key = "warning", onKey = "onWarning", value = spec.warning, onValue = spec.onWarning },
			}
		for _, entry in pairsList do
			if entry.value ~= nil then
				local ground = toRgb(entry.value)
				colors[entry.key] = ground
				colors[entry.onKey] = if entry.onValue ~= nil then toRgb(entry.onValue) else onColor(ground)
			elseif entry.onValue ~= nil then
				colors[entry.onKey] = toRgb(entry.onValue)
			end
		end
		local extra: ThemeTypes.PaletteExtra = {
			scrimOpacity = if spec.scrimOpacity ~= nil then spec.scrimOpacity else 0.56,
			disabledContentOpacity = 0.28,
		}
		local typography: { [string]: ThemeTypes.TypographyPatch }? = nil
		local bodyFont: (string | Font | ThemeTypes.FontSpec)? = spec.font
		local headingFont: (string | Font | ThemeTypes.FontSpec)? = spec.displayFont
		if bodyFont ~= nil or headingFont ~= nil then
			local roles: { [string]: ThemeTypes.TypographyPatch } = {}
			for _, entry in ROLE_DEFAULTS do
				local resolvedFont = if entry.display and headingFont ~= nil
					then toFont(headingFont, entry.weight)
					else toFont(bodyFont, entry.weight)
				if resolvedFont ~= nil then
					roles[entry.role] = { size = entry.size, font = resolvedFont }
				end
			end
			typography = roles
		end
		local radii: { [string]: number }? = nil
		local rawRadii = spec.radii
		if type(rawRadii) == "number" then
			local base = math.max(0, rawRadii)
			radii = {
				control = base,
				panel = math.max(base, math.round(base * 1.4)),
				tab = base,
				pill = 999,
			}
		elseif rawRadii ~= nil then
			local copy: { [string]: number } = {}
			if rawRadii.control ~= nil then
				copy.control = rawRadii.control
			end
			if rawRadii.panel ~= nil then
				copy.panel = rawRadii.panel
			end
			if rawRadii.pill ~= nil then
				copy.pill = rawRadii.pill
			end
			if rawRadii.tab ~= nil then
				copy.tab = rawRadii.tab
			end
			radii = copy
		end
		local metrics: ThemeTypes.MetricsPatch? = nil
		if typography ~= nil or radii ~= nil then
			local patch: ThemeTypes.MetricsPatch = {
				typography = typography,
				radii = radii,
			}
			metrics = patch
		end
		local rawFinish = spec.finish
		local finish: ThemeTypes.Finish? = if type(rawFinish) == "string" then { look = rawFinish } else rawFinish
		local definition: ThemeTypes.ThemeDefinition = {
			identity = {
				id = spec.id,
				displayName = spec.displayName or spec.id,
			},
			style = {
				defaultTheme = mode,
				themes = {
					{
						name = mode,
						colors = colors,
						extra = if next(extra) ~= nil then extra else nil,
					},
				},
			},
			metrics = metrics,
			finish = finish,
		}
		local package, report = define(definition)
		if package == nil then
			local messages: { string } = {}
			for _, err in report.errors do
				table.insert(messages, `{err.field}: {err.message}`)
			end
			error("Facet.themes.quick: " .. table.concat(messages, "; "), 0)
		end
		return package
	end
end
