--!strict
--!native
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local support = require("./theme_support")
local Tools = require("./themes_rules_tools")

local contrast = support.contrast
local reads, authorsSelection = Tools.reads, Tools.authorsSelection

local REVERSE_FALLBACKS: { [string]: { string } } = {
	accent = { "selection" },
	onAccent = { "onSelection" },
	contentStrong = { "inverseSurface" },
	surface = { "onInverse" },
	control = { "tableHeader", "tableRow" },
	controlHover = { "tableRowAlternate" },
	warning = { "voice" },
	danger = { "voice" },
}

return function(
	declared: (ThemeTypes.Palette, ThemeTypes.Palette, string) -> (ThemeTypes.RGB | Color3)?,
	paint: Tools.Paint,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	package: ThemeTypes.ReadOnlyThemePackage,
	selected: string?,
	types: Engine.RobloxTypes,
	previousPackage: ThemeTypes.ReadOnlyThemePackage,
	previousSelected: string?,
	previousTokens: { [string]: Color3? }
): ({ [string]: Color3? }?, { string }?)
	local color, tinted = paint.color, paint.tinted
	if not support.sameBesidesPalettes(previousPackage, package) then
		return nil, nil
	end
	if package.rules ~= nil and #package.rules > 0 then
		return nil, nil
	end
	local previousPalette = support.paletteFor(previousPackage, previousSelected)
	local nextPalette = support.paletteFor(package, selected)
	local previousBase = support.neutralBase(neutral, previousPalette.colors)
	local nextBase = support.neutralBase(neutral, nextPalette.colors)
	if previousBase ~= nextBase then
		return nil, nil
	end
	if not support.deeplySame(previousPalette.extra, nextPalette.extra) then
		return nil, nil
	end
	local previousExtra = previousPalette.extra or previousBase.extra
	if previousExtra and (previousExtra.chromeGradient ~= nil or previousExtra.dimDisabledPlates == true) then
		return nil, nil
	end
	if authorsSelection(previousPackage) ~= authorsSelection(package) then
		return nil, nil
	end
	local function rawRole(
		palette: ThemeTypes.Palette,
		base: ThemeTypes.Palette,
		role: string
	): ThemeTypes.RGB | Color3?
		local value = declared(palette, base, role)
		local fallback = support.ROLE_FALLBACKS[role]
		return if value == nil and fallback then declared(palette, base, fallback) else value
	end
	local function sameRawColor(left: (ThemeTypes.RGB | Color3)?, right: (ThemeTypes.RGB | Color3)?): boolean
		if rawequal(left, right) then
			return true
		end
		if type(left) == "table" and type(right) == "table" then
			return left.r == right.r and left.g == right.g and left.b == right.b
		end
		return left == right
	end
	local function resolveRole(palette: ThemeTypes.Palette, base: ThemeTypes.Palette, role: string): Color3?
		local resolved = color(types, rawRole(palette, base, role))
		if resolved == nil and role == "voice" then
			local warning = resolveRole(palette, base, "warning")
			local danger = resolveRole(palette, base, "danger")
			if warning and danger then
				return warning:Lerp(danger, 0.5)
			end
		end
		return resolved
	end
	local dirty: { [string]: boolean } = {}
	local anyDirty = false
	local function markDirty(role: string)
		dirty[role] = true
		anyDirty = true
		local dependents = REVERSE_FALLBACKS[role]
		if dependents ~= nil then
			for _, dependent in dependents do
				dirty[dependent] = true
			end
		end
	end
	local prevColors = previousPalette.colors
	local nextColors = nextPalette.colors
	if prevColors ~= nextColors then
		if prevColors ~= nil then
			for role, prevValue in prevColors do
				local nextValue = if nextColors ~= nil then nextColors[role] else nil
				if not sameRawColor(prevValue, nextValue) then
					markDirty(role)
				end
			end
		end
		if nextColors ~= nil then
			for role, nextValue in nextColors do
				if prevColors == nil or prevColors[role] == nil then
					if nextValue ~= nil then
						markDirty(role)
					end
				end
			end
		end
	end
	if not anyDirty then
		return previousTokens, nil
	end
	local changedRoles: { [string]: Color3? } = {}
	local changedTokens: { string } = {}
	for role in dirty do
		local token = "FacetColor_" .. role
		local oldValue = previousTokens[token]
		if oldValue ~= nil then
			local newValue = resolveRole(nextPalette, nextBase, role)
			if newValue ~= oldValue then
				if newValue == nil then
					return nil, nil
				end
				changedRoles[role] = newValue
				table.insert(changedTokens, token)
			end
		end
	end
	if #changedTokens == 0 then
		return previousTokens, nil
	end
	local function prevColor(role: string): Color3
		local cached = previousTokens["FacetColor_" .. role]
		if cached ~= nil then
			return cached
		end
		return assert(resolveRole(previousPalette, previousBase, role))
	end
	local function nextColor(role: string): Color3
		local changed = changedRoles[role]
		if changed ~= nil then
			return changed
		end
		return prevColor(role)
	end
	local black = paint.black(types)
	local dim = (if previousExtra then previousExtra.disabledContentOpacity else nil) or 0.4
	local decisions: { { roles: { string }, decide: ((string) -> Color3) -> boolean | number } } = {
		{
			roles = { "onSelection", "control", "content" },
			decide = function(colorOf)
				return reads(colorOf("onSelection"), colorOf("control"), colorOf("content"), 3)
			end,
		},
		{
			roles = { "contentSecondary", "control", "content" },
			decide = function(colorOf)
				return reads(colorOf("contentSecondary"), colorOf("control"), colorOf("content"), 4.5)
			end,
		},
		{
			roles = { "control", "surface" },
			decide = function(colorOf)
				return contrast(colorOf("control"), colorOf("surface")) < 1.5
			end,
		},
		{
			roles = { "accent", "surface" },
			decide = function(colorOf)
				return contrast(colorOf("accent"), colorOf("surface")) >= 4.5
			end,
		},
	}
	for _, ground in { "surface", "surfaceStrong" } do
		table.insert(decisions, {
			roles = { "accent", ground },
			decide = function(colorOf)
				local accent = colorOf("accent")
				return contrast(accent, tinted(types, colorOf(ground), accent, 0.2)) < 4.5
			end,
		})
	end
	local grounds: { [string]: string } = { onDanger = "danger", onAccent = "accent" }
	for ink, fill in grounds do
		table.insert(decisions, {
			roles = { ink, fill },
			decide = function(colorOf)
				return contrast(colorOf(ink), black) > contrast(colorOf(fill), black)
			end,
		})
	end
	grounds.onInverse = "inverseSurface"
	for ink, fill in grounds do
		table.insert(decisions, {
			roles = { ink, fill },
			decide = function(colorOf)
				return support.readableTransparency(colorOf(ink), colorOf(fill), dim)
			end,
		})
	end
	for _, decision in decisions do
		for _, role in decision.roles do
			if changedRoles[role] ~= nil and decision.decide(prevColor) ~= decision.decide(nextColor) then
				return nil, nil
			end
		end
	end
	local updated = table.clone(previousTokens)
	for role, value in changedRoles do
		updated["FacetColor_" .. role] = value
	end
	return updated, changedTokens
end
