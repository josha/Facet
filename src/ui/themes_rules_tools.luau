--!strict
--!native
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local support = require("./theme_support")
local ruleKit = require("./theme_rule_kit")

local contrast = support.contrast

export type Fades = {
	read faint: number,
	read light: number,
	read shadow: number,
	read soft: number,
	read half: number,
	read muted: number,
	read chosenPress: number,
	read dim: number,
	read chosenHover: number,
	read track: number,
	read wash: number,
	read chosen: number,
}
export type Lines = { read thin: number, read mark: number, read heavy: number }
export type Paint = {
	color: (Engine.RobloxTypes, ThemeTypes.RGB | Color3?) -> Color3?,
	white: (Engine.RobloxTypes) -> Color3,
	black: (Engine.RobloxTypes) -> Color3,
	solid: (Engine.RobloxTypes, number, number, number) -> Color3,
	mixed: (Engine.RobloxTypes, ThemeTypes.RGB, ThemeTypes.RGB, number) -> Color3,
	tinted: (Engine.RobloxTypes, Color3, Color3, number) -> Color3,
}
export type Chrome = { read [string]: ThemeTypes.SkinLayer? }
export type Build = {
	kit: ruleKit.RuleKit,
	package: ThemeTypes.ReadOnlyThemePackage,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	types: Engine.RobloxTypes,
	paint: Paint,
	typeRoles: { string },
	fades: Fades,
	lines: Lines,
	chrome: Chrome,
	px: (number) -> UDim,
	pad: (string, number, number, number?, number?) -> (),
	inkContents: (string, string?) -> (),
	stateFills: (string) -> (),
	carved: (string) -> ThemeTypes.Insets,
}
export type Base = {
	washes: { [string]: { top: Color3, fill: Color3, base: Color3 } },
	textTones: { { string } },
	onSelected: string?,
	rowGap: number,
	buttonLeft: number,
	buttonRight: number,
}
export type Controls = {
	statusRoles: { [string]: string },
	families: { [string]: { [string]: number } },
	softInk: string?,
	linkInk: string?,
}

local function reads(ink: Color3, plate: Color3, alternative: Color3, minimum: number): boolean
	return contrast(ink, plate) >= minimum or contrast(ink, plate) >= contrast(alternative, plate)
end

local function authorsSelection(package: ThemeTypes.ReadOnlyThemePackage): boolean
	for _, palette in package.style.themes do
		if type(palette.extra) == "table" and palette.extra.selection ~= nil then
			return true
		end
	end
	return false
end

local function open(
	package: ThemeTypes.ReadOnlyThemePackage,
	selected: string?,
	types: Engine.RobloxTypes,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	paint: Paint,
	typeRoles: { string },
	fades: Fades,
	lines: Lines
): Build
	local kit = ruleKit(package, selected, types, neutral, paint)
	local c, rule = kit.c, kit.rule
	local function px(offset: number): UDim
		return types.UDim.new(0, offset)
	end
	local function pad(selector: string, left: number, right: number, top: number?, bottom: number?)
		rule(selector, {
			PaddingLeft = px(left),
			PaddingRight = px(right),
			PaddingTop = if top then px(top) else nil,
			PaddingBottom = if bottom then px(bottom) else nil,
		})
	end
	local function inkContents(selector: string, ink: string?)
		rule(selector .. " >> .facet-button-caption", { TextColor3 = ink })
		rule(selector .. " >> .facet-text", { TextColor3 = ink })
		rule(selector .. " >> .facet-icon", { ImageColor3 = ink })
	end
	local function stateFills(selector: string)
		rule(selector .. ":Hover", { BackgroundTransparency = 0, BackgroundColor3 = c("controlHover") })
		rule(selector .. ":Press", { BackgroundTransparency = 0, BackgroundColor3 = c("controlPressed") })
	end
	local chrome: Chrome = package.chrome or {}
	local function carved(slot: string): ThemeTypes.Insets
		local recipe = chrome[slot]
		return if recipe then recipe.contentInsets or {} else {}
	end
	return {
		kit = kit,
		package = package,
		neutral = neutral,
		types = types,
		paint = paint,
		typeRoles = typeRoles,
		fades = fades,
		lines = lines,
		chrome = chrome,
		px = px,
		pad = pad,
		inkContents = inkContents,
		stateFills = stateFills,
		carved = carved,
	}
end

return {
	open = open,
	reads = reads,
	authorsSelection = authorsSelection,
}
