--!strict
--!native
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local support = require("./theme_support")

local merge, paletteFor, font = support.merge, support.paletteFor, support.font

local states: { [string]: string } = {}
local tails: { [string]: string } = {}

local STROKE_ENUMS = { "ApplyStrokeMode", "BorderStrokePosition", "LineJoinMode" }

local function stateOf(selector: string): string
	local known = states[selector]
	if known == nil then
		known = if string.find(selector, ":Press", 1, true)
			then "press"
			elseif string.find(selector, ":Hover", 1, true) then "hover"
			else "normal"
		states[selector] = known
	end
	return known
end

local function fingerprint(properties: ThemeTypes.RuleProperties): string
	local names: { string } = {}
	for name in properties do
		table.insert(names, name)
	end
	table.sort(names)
	return table.concat(names, "|")
end

local function tailOf(selector: string): string
	local known = tails[selector]
	if known == nil then
		known = string.match(selector, ", (.+)$") or selector
		tails[selector] = known
	end
	return known
end

export type NativeRule = {
	id: string,
	selector: string,
	properties: ThemeTypes.RuleProperties,
	priority: number,
	tokens: { [string]: Color3? }?,
}
export type RuleKit = {
	extra: ThemeTypes.PaletteExtra,
	source: (string) -> ThemeTypes.RGB?,
	c: (string) -> string?,
	derived: (string, Color3?) -> string?,
	resolved: (string) -> Color3?,
	f: (ThemeTypes.FontSpec | Font) -> Font,
	rule: (string, ThemeTypes.RuleProperties, boolean?) -> (),
	finish: () -> { NativeRule },
}

return function(
	package: ThemeTypes.ReadOnlyThemePackage,
	selected: string?,
	types: Engine.RobloxTypes,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	paint: support.Paint
): RuleKit
	local color = paint.color
	local palette = paletteFor(package, selected)
	local base = support.neutralBase(neutral, palette.colors)
	local colors = merge(base.colors, palette.colors)
	local extra = merge(base.extra :: ThemeTypes.PaletteExtra, palette.extra)
	local tokens: { [string]: Color3? }, typefaces: { [string]: Font? } = {}, {}
	local fallbacks: { [string]: string } = {
		selection = "accent",
		onSelection = "onAccent",
		inverseSurface = "contentStrong",
		onInverse = "surface",
		tableHeader = "control",
		tableRow = "control",
		tableRowAlternate = "controlHover",
	}
	local function source(role: string): ThemeTypes.RGB?
		local value = (colors[role] or extra[role]) :: ThemeTypes.RGB?
		local fallback = fallbacks[role]
		if value == nil and fallback then
			value = (colors[fallback] or extra[fallback]) :: ThemeTypes.RGB?
		end
		return value
	end
	local dataValue: (string, { [string]: unknown }) -> ThemeTypes.StyleValue
	local function c(role: string): string?
		local token = "FacetColor_" .. role
		if tokens[token] == nil then
			local value = color(types, source(role))
			if value == nil and role == "voice" then
				value = (color(types, source("warning")) :: Color3):Lerp(color(types, source("danger")) :: Color3, 0.5)
			end
			tokens[token] = value
		end
		return if tokens[token] ~= nil then "$" .. token else nil
	end
	local function numbers(key: string, form: string, value: unknown, count: number): { number }
		assert(type(value) == "table", `Facet theme rule: {key}.{form} must be a list of {count} numbers`)
		local list = value :: { unknown }
		assert(#list == count, `Facet theme rule: {key}.{form} must be a list of {count} numbers`)
		local result: { number } = {}
		for index = 1, count do
			local item = list[index]
			assert(
				type(item) == "number" and item == item and math.abs(item) < math.huge,
				`Facet theme rule: {key}.{form} must be a list of {count} finite numbers`
			)
			result[index] = item
		end
		return result
	end
	local function ruleColor(key: string, value: unknown): Color3
		if type(value) == "string" then
			local digits = string.match(value, "^#?(%x%x%x%x%x%x)$")
			assert(digits ~= nil, `Facet theme rule: {key} hex colors must be #RRGGBB`)
			local function channel(at: number): number
				return (tonumber(string.sub(digits, at, at + 1), 16) :: number) / 255
			end
			return assert(color(types, { r = channel(1), g = channel(3), b = channel(5) }))
		elseif type(value) == "table" then
			local record = value :: { role: unknown, r: unknown, g: unknown, b: unknown }
			if type(record.role) == "string" then
				return assert(
					color(types, source(record.role)),
					`Facet theme rule: {key} names unknown role {record.role}`
				)
			elseif type(record.r) == "number" and type(record.g) == "number" and type(record.b) == "number" then
				return assert(color(types, { r = record.r, g = record.g, b = record.b }))
			end
		end
		error(`Facet theme rule: {key} colors must be a #hex string, a role or r, g and b`, 0)
	end
	local function keypoints(key: string, form: string, value: unknown): { { [string]: unknown } }
		assert(
			type(value) == "table" and #(value :: { unknown }) >= 2,
			`Facet theme rule: {key}.{form} needs at least two keypoints`
		)
		local list = value :: { unknown }
		local previous = -1
		for index, item in list do
			assert(type(item) == "table", `Facet theme rule: {key}.{form} keypoints must be tables`)
			local time = (item :: { time: unknown }).time
			assert(
				type(time) == "number" and time >= 0 and time <= 1 and time > previous,
				`Facet theme rule: {key}.{form} times must rise from 0 to 1`
			)
			assert(index > 1 or time == 0, `Facet theme rule: {key}.{form} must start at time 0`)
			assert(index < #list or time == 1, `Facet theme rule: {key}.{form} must end at time 1`)
			previous = time
		end
		return list :: { { [string]: unknown } }
	end
	dataValue = function(key: string, value: { [string]: unknown }): ThemeTypes.StyleValue
		if value.udim ~= nil then
			local parts = numbers(key, "udim", value.udim, 2)
			return types.UDim.new(parts[1], parts[2])
		elseif value.udim2 ~= nil then
			local parts = numbers(key, "udim2", value.udim2, 4)
			return types.UDim2.new(parts[1], parts[2], parts[3], parts[4])
		elseif value.vector2 ~= nil then
			local parts = numbers(key, "vector2", value.vector2, 2)
			return types.Vector2.new(parts[1], parts[2])
		elseif value.colorSequence ~= nil then
			local points: { ColorSequenceKeypoint } = {}
			for _, item in keypoints(key, "colorSequence", value.colorSequence) do
				table.insert(points, types.ColorSequenceKeypoint.new(item.time :: number, ruleColor(key, item.color)))
			end
			return types.ColorSequence.new(points)
		elseif value.numberSequence ~= nil then
			local points: { NumberSequenceKeypoint } = {}
			for _, item in keypoints(key, "numberSequence", value.numberSequence) do
				local amount = item.value
				assert(
					type(amount) == "number" and amount == amount and math.abs(amount) < math.huge,
					`Facet theme rule: {key}.numberSequence values must be finite numbers`
				)
				table.insert(points, types.NumberSequenceKeypoint.new(item.time :: number, amount))
			end
			return types.NumberSequence.new(points)
		end
		error(
			`Facet theme rule: {key} must be a native value, a role, a metric, udim, udim2, vector2, colorSequence or numberSequence`,
			0
		)
	end
	local function derived(name: string, value: Color3?): string?
		if value == nil then
			return nil
		end
		local token = "FacetColor_" .. name
		tokens[token] = value
		return "$" .. token
	end
	local function f(value: ThemeTypes.FontSpec | Font): Font
		if typeof(value) == "Font" then
			return value
		end
		local spec = value :: ThemeTypes.FontSpec
		local key = (spec.family or "BuilderSans")
			.. ":"
			.. (spec.weight or "Regular")
			.. ":"
			.. (spec.style or "Normal")
		if typefaces[key] == nil then
			typefaces[key] = font(types, value)
		end
		return typefaces[key] :: Font
	end
	local rules: { NativeRule } = {}
	local occurrences: { [string]: number } = {}
	local function add(selector: string, properties: ThemeTypes.RuleProperties)
		local occurrence = (occurrences[selector] or 0) + 1
		occurrences[selector] = occurrence
		table.insert(rules, {
			id = selector .. ":" .. tostring(occurrence),
			selector = selector,
			properties = properties,
			priority = #rules * 10,
		})
	end
	local function rule(selector: string, properties: ThemeTypes.RuleProperties, authored: boolean?)
		if string.sub(selector, -10) == "::UIStroke" then
			properties = table.clone(properties)
			local families = (types.Enum :: unknown) :: { [string]: { [string]: ThemeTypes.StyleValue }? }
			for _, key in STROKE_ENUMS do
				local value, family = properties[key], families[key]
				if type(value) == "string" and family and family[value] ~= nil then
					properties[key] = family[value]
				end
			end
			properties.ApplyStrokeMode = properties.ApplyStrokeMode or types.Enum.ApplyStrokeMode.Border
			if not authored and properties.ApplyStrokeMode == types.Enum.ApplyStrokeMode.Border then
				properties.BorderStrokePosition = properties.BorderStrokePosition
					or types.Enum.BorderStrokePosition.Inner
			end
		end
		local tint, fade = properties.ImageColor3, properties.ImageTransparency
		local strokes: { string } = {}
		if tint ~= nil or type(fade) == "number" then
			for _, part in string.split(selector, ",") do
				local target = string.match(part, "^%s*(.-)%s*$") or part
				if string.match(target, "%.facet%-icon[%w%-]*$") ~= nil then
					table.insert(strokes, target .. " > .facet-icon-stroke")
				end
			end
		end
		if string.sub(selector, -10) == "::UIStroke" then
			add(selector .. ", " .. string.sub(selector, 1, -11) .. " > .facet-fade-stroke", properties)
		elseif string.sub(selector, -11) == "::UIPadding" then
			add(selector .. ", " .. string.sub(selector, 1, -12) .. " > UIPadding", properties)
		elseif tint ~= nil and #strokes > 0 then
			local painted = table.clone(properties)
			painted.Color3 = tint
			add(selector .. ", " .. table.concat(strokes, ", "), painted)
		else
			add(selector, properties)
		end
		if type(fade) == "number" and #strokes > 0 then
			add(table.concat(strokes, ", "), { Visible = fade < 1 })
		end
	end
	add(".facet-fade-stroke", { Enabled = false, Transparency = 1 })
	local function finish(): { NativeRule }
		add(".facet-fading::UIStroke", {
			Enabled = false,
			ApplyStrokeMode = types.Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = types.Enum.BorderStrokePosition.Inner,
		})
		add(".facet-fading > .facet-fade-stroke", { Enabled = true })
		local lined = false
		for _, definition in (package.rules or {}) :: { ThemeTypes.Rule } do
			lined = lined
				or string.find(definition.selector, ".facet-panel::UIStroke", 1, true) ~= nil
				or string.find(definition.selector, ".facet-button::UIStroke", 1, true) ~= nil
			local properties: ThemeTypes.RuleProperties = {}
			for key, value in (definition.properties or definition.props or {}) :: ThemeTypes.AuthoredRuleProperties do
				if type(value) == "table" and type((value :: { role: string }).role) == "string" then
					properties[key] = c((value :: { role: string }).role)
				elseif type(value) == "table" and ((value :: unknown) :: { metric: unknown }).metric ~= nil then
					local path = ((value :: unknown) :: { metric: unknown }).metric
					properties[key] = assert(
						support.numericMetric(package.metrics, path),
						`Facet theme rule: invalid numeric metric {tostring(path)}`
					)
				elseif typeof(value) == "table" and getmetatable(value :: {}) == nil then
					properties[key] = dataValue(key, value :: { [string]: unknown })
				else
					properties[key] = value :: ThemeTypes.StyleValue?
				end
			end
			rule(definition.selector, properties, true)
			if table.find(string.split(definition.selector, ", "), ".facet-panel::UIStroke") ~= nil then
				rule(".facet-outline-panel", {
					Color3 = properties.Color,
					Thickness = properties.Thickness,
					Transparency = properties.Transparency or 0,
				}, true)
			end
		end
		if lined then
			rule(
				".facet-card-text > .facet-card-body::UIStroke, .facet-card-text >> .facet-card-inflow::UIStroke",
				{ Transparency = 1 },
				true
			)
		end
		local present: { [string]: boolean } = {}
		local presence: { NativeRule } = {}
		for _, definition in rules do
			local selector = tailOf(definition.selector)
			if
				string.sub(selector, -21) == " > .facet-fade-stroke"
				and selector ~= ".facet-fading > .facet-fade-stroke"
				and not present[selector]
			then
				present[selector] = true
				table.insert(presence, {
					id = selector .. ":presence",
					selector = selector,
					properties = { Transparency = 0 },
					priority = #presence,
				})
			end
		end
		local ordered = { rules[1] }
		table.move(presence, 1, #presence, 2, ordered)
		table.move(rules, 2, #rules, #ordered + 1, ordered)
		local compact: { NativeRule } = {}
		local compactStates: { string } = {}
		local compactPrints: { string } = {}
		for _, definition in ordered do
			local merged = false
			local definitionState = stateOf(definition.selector)
			local signature = fingerprint(definition.properties)
			for index = #compact, 1, -1 do
				local previous = compact[index]
				if
					compactStates[index] == definitionState
					and compactPrints[index] == signature
					and support.sameProperties(previous.properties, definition.properties)
				then
					previous.selector ..= ", " .. definition.selector
					merged = true
					break
				end
				local conflict = false
				for property in definition.properties do
					if previous.properties[property] ~= nil then
						conflict = true
						break
					end
				end
				if conflict then
					break
				end
			end
			if not merged then
				table.insert(compact, definition)
				table.insert(compactStates, definitionState)
				table.insert(compactPrints, signature)
			end
		end
		for index, definition in compact do
			definition.priority = (index - 1) * 10
		end
		compact[1].tokens = tokens
		return compact
	end
	return {
		extra = extra,
		source = source,
		c = c,
		derived = derived,
		resolved = function(role: string): Color3?
			local token = c(role)
			return if token then tokens[string.sub(token, 2)] else nil
		end,
		f = f,
		rule = rule,
		finish = finish,
	}
end
