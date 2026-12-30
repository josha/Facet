--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local support = require("./theme_support")
local themeFinish = require("./theme_finish")
local themeMotion = require("./theme_motion")
local SIZE_FLOOR = 14

local copy, merge, frozen, luminance = support.copy, support.merge, support.frozen, support.rgbLuminance
local easings = (ComposeTypes.easing :: unknown) :: { read [string]: ((number) -> number)? }

type MetricChecks = typeof(require("./theme_define_checks"))
type PaletteChecks = typeof(require("./theme_define_palettes"))

local loadedChecks: MetricChecks? = nil
local loadedPalettes: PaletteChecks? = nil

local function metricChecks(): MetricChecks
	if loadedChecks ~= nil then
		return loadedChecks
	end
	local loaded = require("./theme_define_checks")
	loadedChecks = loaded
	return loaded
end

local function paletteChecks(): PaletteChecks
	if loadedPalettes ~= nil then
		return loadedPalettes
	end
	local loaded = require("./theme_define_palettes")
	loadedPalettes = loaded
	return loaded
end

export type Definitions = {
	define: (
		ThemeTypes.ThemeDefinition | ThemeTypes.ThemePackage,
		{ read [string]: unknown }?
	) -> (ThemeTypes.ThemePackage?, ThemeTypes.ThemeReport),
	checkCoverage: (ThemeTypes.ThemePackage, { ThemeTypes.CoverageNeed }) -> ThemeTypes.CoverageReport,
}

local derivedTypeRoles: { [string]: { base: string, weight: string } } = {
	strong = { base = "body", weight = "SemiBold" },
	numeral = { base = "control", weight = "Bold" },
}

local function polarity(colors: { [string]: ThemeTypes.RGB }): string
	return if luminance(colors.surface) < luminance(colors.content) then "dark" else "light"
end

local function contrastStep(from: ThemeTypes.RGB, to: ThemeTypes.RGB): number
	return (luminance(to) + 0.05) / (luminance(from) + 0.05)
end

local function checkCoverage(
	package: ThemeTypes.ThemePackage,
	needs: { ThemeTypes.CoverageNeed }
): ThemeTypes.CoverageReport
	local missing: { { name: string, message: string, fix: string } }, covered: { string } = {}, {}
	for _, need in needs do
		local section: unknown = package
		for key in string.gmatch(need.section or "metrics", "[^.]+") do
			section = if type(section) == "table" then (section :: { [string]: unknown })[key] else nil
		end
		local present = true
		if need.kind == "color" then
			for _, palette in package.style.themes do
				if (palette.colors or {})[need.name] == nil and (palette.extra or {})[need.name] == nil then
					present = false
				end
			end
		else
			local value = if type(section) == "table" then (section :: { [string]: unknown })[need.name] else nil
			present = value ~= nil and (need.kind ~= "number" or type(value) == "number")
			for _, field in (need.fields or {}) :: { string } do
				if type(value) ~= "table" or type((value :: { [string]: unknown })[field]) ~= "number" then
					present = false
				end
			end
		end
		if present then
			table.insert(covered, need.name)
		else
			table.insert(missing, {
				name = need.name,
				message = "Theme has no " .. need.name,
				fix = "Declare " .. (need.section or "metrics") .. "." .. need.name,
			})
		end
	end
	return { ok = #missing == 0, missing = missing, covered = covered }
end

type ScaleAdvice = { role: string, minimum: number?, maximum: number?, message: string }

local TYPE_SCALE_ADVICE: { ScaleAdvice } = {
	{
		role = "numeral",
		minimum = 1.6,
		message = "numeral is %g px, %.2f times body (%g px), so deciding values read as body text. Give numeral 1.6 times body or more",
	},
	{
		role = "title",
		minimum = 1.6,
		message = "title is %g px, %.2f times body (%g px), so a screen has no clear lead. Give title 1.6 times body or more",
	},
	{
		role = "heading",
		minimum = 1.2,
		message = "heading is %g px, %.2f times body (%g px), so groups do not separate. Give heading 1.2 times body or more",
	},
	{
		role = "caption",
		maximum = 0.95,
		message = "caption is %g px, %.2f times body (%g px), so labels compete with values. Make caption smaller than body",
	},
}

return function(neutral: ThemeTypes.ThemePackage, schema: string, typeRoles: { string }): Definitions
	local steps: { [string]: { hover: number, pressed: number } } = {}
	for _, palette in neutral.style.themes do
		local extra: ThemeTypes.PaletteExtra = palette.extra or {}
		local control, hover, pressed = extra.control, extra.controlHover, extra.controlPressed
		local key = polarity(palette.colors)
		if control and hover and pressed and steps[key] == nil then
			steps[key] = { hover = contrastStep(control, hover), pressed = contrastStep(control, pressed) }
		end
	end
	local function stepFor(colors: { [string]: ThemeTypes.RGB }): { hover: number, pressed: number }?
		return steps[polarity(colors)]
	end
	local function define(
		inputDefinition: ThemeTypes.ThemeDefinition | ThemeTypes.ThemePackage,
		boundEasings: { read [string]: unknown }?
	): (ThemeTypes.ThemePackage?, ThemeTypes.ThemeReport)
		local easingNames: { read [string]: unknown } = boundEasings or easings
		local definition = inputDefinition :: ThemeTypes.ThemeDefinition
		local errors: { ThemeTypes.ThemeIssue } = {}
		local function fail(field: string, message: string)
			table.insert(errors, { field = field, message = message })
		end
		local function rejected(contrast: { ThemeTypes.ContrastResult }?): (nil, ThemeTypes.ThemeReport)
			return nil, { ok = false, errors = errors, missing = {}, contrast = contrast or {}, advice = {} }
		end
		local seen: { [unknown]: boolean } = {}
		local function validate(value: unknown, path: string)
			if type(value) == "number" and (value ~= value or math.abs(value) == math.huge) then
				fail(path, "Theme numbers must be finite")
			elseif type(value) == "function" then
				fail(path, "Theme packages contain data, not callbacks")
			elseif type(value) == "table" then
				if seen[value] then
					fail(path, "Theme packages cannot contain cycles")
					return
				end
				seen[value] = true
				for key, child in value :: { [unknown]: unknown } do
					validate(child, path .. "." .. tostring(key))
				end
				seen[value] = nil
			end
		end
		if type(definition) ~= "table" then
			fail("package", "Expected a package definition")
			return rejected()
		end
		if definition.base ~= nil and type(definition.base) ~= "table" then
			fail("base", "Theme base must be a package")
		end
		validate(definition, "package")
		if #errors > 0 then
			return rejected()
		end
		local base = definition.base or neutral
		if type(base.style) == "table" and type(base.style.themes) == "table" and #base.style.themes > 1 then
			base = table.clone(base)
			base.style = table.clone(base.style)
			base.style.themes = { base.style.themes[1] }
		end
		local motion = (definition :: { motion: unknown? }).motion
		if motion ~= nil then
			local feel = if type(motion) == "table" then (motion :: { feel: unknown? }).feel else nil
			local patch = if type(feel) == "string" then themeMotion.feels[feel] else nil
			if patch then
				base = merge(base, { metrics = { motion = patch } })
			else
				fail("motion.feel", "motion is { feel = ... }. feel is calm, crisp or lively")
			end
		end
		local package = merge(base, definition);
		(package :: { motion: unknown? }).motion = nil
		local origin = definition.base or neutral
		local sources: { ThemeTypes.Palette } = if type(origin.style) == "table"
				and type(origin.style.themes) == "table"
			then origin.style.themes
			else {}
		if type(package.style) == "table" and type(package.style.themes) == "table" then
			for _, palette in package.style.themes :: { { name: unknown, colors: unknown, extra: unknown } } do
				if type(palette) == "table" and palette.colors == nil then
					local same: ThemeTypes.Palette? = nil
					for _, candidate in sources do
						if type(candidate) == "table" and candidate.name == palette.name then
							same = candidate
						end
					end
					if same then
						palette.colors = copy(same.colors)
						palette.extra = merge(same.extra or {}, palette.extra)
					end
				end
			end
		end
		local givenMetrics = (definition :: { metrics: unknown? }).metrics
		local givenMotion = if type(givenMetrics) == "table" then (givenMetrics :: { motion: unknown? }).motion else nil
		if type(givenMotion) == "table" and type(package.metrics) == "table" then
			local tokens = copy(base.metrics.motion) :: { [string]: unknown }
			for key, value in givenMotion :: { [string]: unknown } do
				tokens[key] = if type(value) == "table" and type(tokens[key]) == "table"
					then merge(tokens[key], value)
					else copy(value)
			end
			(package.metrics :: { motion: unknown }).motion = tokens
		end
		if type(package.identity) ~= "table" or type(package.identity.id) ~= "string" then
			fail("identity.id", "A theme package needs an identity")
		end
		if type(package.style) ~= "table" or type(package.style.themes) ~= "table" or #package.style.themes == 0 then
			fail("style.themes", "A theme package needs at least one palette")
		end
		if #errors > 0 then
			return rejected()
		end
		local finish = (definition :: { finish: unknown? }).finish;
		(package :: { finish: unknown? }).finish = nil
		local finishAdvice: { ThemeTypes.ThemeIssue } = {}
		if finish ~= nil then
			local issues, notes = themeFinish.apply(package, finish, neutral)
			for _, issue in issues do
				table.insert(errors, issue)
			end
			finishAdvice = notes
		end
		local typography = package.metrics.typography :: { [string]: unknown }
		local definedMetrics = (definition :: { metrics: unknown? }).metrics
		local authored: { [string]: unknown } = if type(definedMetrics) == "table"
				and type((definedMetrics :: { typography: unknown? }).typography) == "table"
			then (definedMetrics :: { typography: { [string]: unknown } }).typography
			else {}
		for role, derivation in derivedTypeRoles do
			local source = typography[derivation.base]
			if authored[role] == nil and authored[derivation.base] ~= nil and type(source) == "table" then
				local entry = source :: { size: unknown, lineHeight: unknown, font: unknown }
				if type(entry.font) == "table" then
					local face = entry.font :: ThemeTypes.FontSpec
					typography[role] = {
						size = entry.size,
						lineHeight = entry.lineHeight,
						font = { family = face.family, weight = derivation.weight, style = face.style },
					}
				end
			end
		end
		for _, role in typeRoles do
			local entry = typography[role]
			local size = if type(entry) == "table" then (entry :: { size: unknown }).size else nil
			if entry ~= nil and (type(size) ~= "number" or size <= 0) then
				fail("metrics.typography." .. role, "Type roles require a positive size")
			end
		end
		local minimum = math.max(
			SIZE_FLOOR,
			support.numericMetric(package.metrics, "controls.typography.minimumSize")
				or neutral.metrics.controls.typography.minimumSize
		)
		local sizes: { number } = {}
		for _, entry in package.metrics.typography do
			if type(entry) == "table" and type(entry.size) == "number" and entry.size > 0 then
				if not table.find(sizes, entry.size) then
					table.insert(sizes, entry.size)
				end
			end
		end
		table.sort(sizes)
		local resolved: { [number]: number } = {}
		local previous = minimum - 1
		for _, size in sizes do
			local value = math.max(size, previous + 1)
			resolved[size] = value
			previous = value
		end
		for _, entry in package.metrics.typography do
			if type(entry) == "table" and type(entry.size) == "number" and resolved[entry.size] then
				entry.size = resolved[entry.size]
			end
		end
		local space = package.metrics.space
		if type(space) ~= "table" then
			fail("metrics.space", "Spacing steps must be a table of pixel sizes")
		else
			for step, pixels in space do
				if type(step) ~= "string" or type(pixels) ~= "number" or pixels < 0 then
					fail("metrics.space." .. tostring(step), "Spacing steps require a pixel size of 0 or more")
				end
			end
		end
		metricChecks()(package, easingNames, fail)
		if #errors > 0 then
			return rejected()
		end
		package.schema = schema
		local contrast, repairs = paletteChecks()(package, neutral, stepFor, fail)
		if #errors > 0 then
			return rejected(contrast)
		end
		local advice: { ThemeTypes.ThemeIssue } = finishAdvice
		table.move(repairs, 1, #repairs, #advice + 1, advice)
		if finish == nil then
			table.insert(advice, {
				field = "finish",
				message = 'The theme does not state its edge and depth, so its plates are the base theme\'s. Add finish with a look, such as finish = { look = "raised" }, or with the values of the direction. For flat plates, use finish = { look = "flat" }',
			})
		end
		local resolvedTypography = package.metrics.typography :: { [string]: unknown }
		local function sizeOf(role: string): number?
			local entry = resolvedTypography[role]
			local size = if type(entry) == "table" then (entry :: { size: unknown }).size else nil
			return if type(size) == "number" then size else nil
		end
		local body = sizeOf("body")
		if body ~= nil and body > 0 then
			for _, rule in TYPE_SCALE_ADVICE do
				local size = sizeOf(rule.role)
				if size == nil then
					continue
				end
				local ratio = size / body
				if (rule.minimum ~= nil and ratio < rule.minimum) or (rule.maximum ~= nil and ratio > rule.maximum) then
					table.insert(advice, {
						field = "metrics.typography." .. rule.role,
						message = rule.message:format(size, ratio, body),
					})
				end
			end
		end
		local function familyOf(role: string): string?
			local entry = resolvedTypography[role]
			local font = if type(entry) == "table" then (entry :: { font: unknown }).font else nil
			local family = if type(font) == "table" then (font :: { family: unknown }).family else nil
			return if type(family) == "string" then family else nil
		end
		local bodyFamily = familyOf("body")
		if bodyFamily ~= nil then
			local display: { string } = {}
			for _, role in { "title", "heading", "numeral", "label", "control" } do
				local family = familyOf(role)
				if family ~= nil and family ~= bodyFamily then
					table.insert(display, role)
				end
			end
			if #display == 1 then
				table.insert(advice, {
					field = "metrics.typography." .. display[1],
					message = ("Only %s uses a display family, so the identity stops at one line per screen. Set the same family on heading and numeral, and on label or control for short labels; keep body and caption readable."):format(
						display[1]
					),
				})
			end
		end
		return frozen(package), { ok = true, errors = {}, missing = {}, contrast = contrast, advice = advice }
	end
	return { define = define, checkCoverage = checkCoverage }
end
