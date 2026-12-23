--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local support = require("./theme_support")
local themeFinish = require("./theme_finish")
local themeMotion = require("./theme_motion")
local DATA_FORMS = table.freeze({ "udim", "udim2", "vector2", "colorSequence", "numberSequence" })
local SIZE_FLOOR = 14

local copy, merge, frozen, shadowPresets = support.copy, support.merge, support.frozen, support.shadowPresets
local easings = (ComposeTypes.easing :: unknown) :: { read [string]: ((number) -> number)? }

export type Definitions = {
	define: (
		ThemeTypes.ThemeDefinition | ThemeTypes.ThemePackage,
		{ read [string]: unknown }?
	) -> (ThemeTypes.ThemePackage?, ThemeTypes.ThemeReport),
	checkCoverage: (ThemeTypes.ThemePackage, { ThemeTypes.CoverageNeed }) -> ThemeTypes.CoverageReport,
}

local EASING_STYLES: { [string]: boolean } = {
	Linear = true,
	Sine = true,
	Back = true,
	Quad = true,
	Quart = true,
	Quint = true,
	Bounce = true,
	Elastic = true,
	Exponential = true,
	Circular = true,
	Cubic = true,
}

local derivedTypeRoles: { [string]: { base: string, weight: string } } = {
	strong = { base = "body", weight = "SemiBold" },
	numeral = { base = "control", weight = "Bold" },
}

local function linear(channel: number): number
	return if channel <= 0.04045 then channel / 12.92 else ((channel + 0.055) / 1.055) ^ 2.4
end

local function luminance(value: ThemeTypes.RGB): number
	return 0.2126 * linear(value.r) + 0.7152 * linear(value.g) + 0.0722 * linear(value.b)
end

local function polarity(colors: { [string]: ThemeTypes.RGB }): string
	return if luminance(colors.surface) < luminance(colors.content) then "dark" else "light"
end

local function isColor(value: unknown): boolean
	if typeof(value) ~= "table" then
		return false
	end
	for _, channel in { "r", "g", "b" } do
		local component = (value :: { [string]: unknown })[channel]
		if type(component) ~= "number" or not (component >= 0 and component <= 1) then
			return false
		end
	end
	return true
end

local function contrastStep(from: ThemeTypes.RGB, to: ThemeTypes.RGB): number
	return (luminance(to) + 0.05) / (luminance(from) + 0.05)
end

local function ratioOf(first: ThemeTypes.RGB, second: ThemeTypes.RGB): number
	local a, b = luminance(first), luminance(second)
	return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

local function mix(from: ThemeTypes.RGB, to: ThemeTypes.RGB, amount: number): ThemeTypes.RGB
	return {
		r = from.r + (to.r - from.r) * amount,
		g = from.g + (to.g - from.g) * amount,
		b = from.b + (to.b - from.b) * amount,
	}
end

local function legible(ink: ThemeTypes.RGB, grounds: { ThemeTypes.RGB }): ThemeTypes.RGB
	local worst = grounds[1]
	for _, ground in grounds do
		if ratioOf(ink, ground) < ratioOf(ink, worst) then
			worst = ground
		end
	end
	local white: ThemeTypes.RGB, black: ThemeTypes.RGB = { r = 1, g = 1, b = 1 }, { r = 0, g = 0, b = 0 }
	local toward, away = white, black
	if luminance(worst) >= 0.1791 then
		toward, away = black, white
	end
	for step = 1, 20 do
		for _, target in { toward, away } do
			local candidate = mix(ink, target, step / 20)
			local passes = true
			for _, ground in grounds do
				passes = passes and ratioOf(candidate, ground) >= 4.5
			end
			if passes then
				return candidate
			end
		end
	end
	return toward
end

local function readable(ink: ThemeTypes.RGB, grounds: { ThemeTypes.RGB }, amount: number, floor: number): ThemeTypes.RGB
	local step = amount
	while step > 0 do
		local candidate = mix(ink, grounds[1], step)
		local passes = true
		for _, ground in grounds do
			passes = passes and ratioOf(candidate, ground) >= floor
		end
		if passes then
			return candidate
		end
		step -= 0.05
	end
	return ink
end

local function derivePalette(
	authored: { [string]: ThemeTypes.RGB },
	declared: ThemeTypes.PaletteExtra,
	colors: { [string]: ThemeTypes.RGB }
)
	if not isColor(authored.surface) then
		return
	end
	local surface, strong, content = colors.surface, colors.surfaceStrong, colors.content
	if authored.contentStrong == nil and isColor(authored.content) then
		colors.contentStrong = content
		authored.contentStrong = content
	end
	if declared.contentSecondary == nil then
		local grounds = { strong, surface }
		local clear = readable(content, grounds, 0.25, 7)
		declared.contentSecondary = if ratioOf(clear, strong) >= 7 and ratioOf(clear, surface) >= 7
			then clear
			else readable(content, grounds, 0.35, 4.5)
	end
	if declared.control == nil then
		declared.control = mix(strong, content, 0.1)
	end
	if declared.controlSelected == nil then
		local label = declared.onSelected or content
		local selected = mix(strong, colors.accent, 0.35)
		local step = 0.35
		while step > 0 and ratioOf(label, selected) < 4.5 do
			step -= 0.05
			selected = mix(strong, colors.accent, step)
		end
		declared.controlSelected = selected
	end
end

local function shade(value: ThemeTypes.RGB, step: number): ThemeTypes.RGB
	local current = luminance(value)
	local target = math.clamp((current + 0.05) * step - 0.05, 0, 1)
	local levels: { number } = {}
	for index, component in { value.r, value.g, value.b } do
		levels[index] = math.clamp(if current > 0 then linear(component) * target / current else target, 0, 1)
	end
	local reached = 0.2126 * levels[1] + 0.7152 * levels[2] + 0.0722 * levels[3]
	local lift = if reached < target then (target - reached) / (1 - reached) else 0
	local function channel(level: number): number
		local lifted = level + (1 - level) * lift
		return if lifted <= 0.0031308 then lifted * 12.92 else 1.055 * lifted ^ (1 / 2.4) - 0.055
	end
	return { r = channel(levels[1]), g = channel(levels[2]), b = channel(levels[3]) }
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
	local function define(
		inputDefinition: ThemeTypes.ThemeDefinition | ThemeTypes.ThemePackage,
		boundEasings: { read [string]: unknown }?
	): (ThemeTypes.ThemePackage?, ThemeTypes.ThemeReport)
		local easingNames: { read [string]: unknown } = boundEasings or easings
		local definition = inputDefinition :: ThemeTypes.ThemeDefinition
		local errors: { ThemeTypes.ThemeIssue } = {}
		local seen: { [unknown]: boolean } = {}
		local function validate(value: unknown, path: string)
			if type(value) == "number" and (value ~= value or math.abs(value) == math.huge) then
				table.insert(errors, { field = path, message = "Theme numbers must be finite" })
			elseif type(value) == "function" then
				table.insert(errors, { field = path, message = "Theme packages contain data, not callbacks" })
			elseif type(value) == "table" then
				if seen[value] then
					table.insert(errors, { field = path, message = "Theme packages cannot contain cycles" })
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
			return nil,
				{
					ok = false,
					errors = { { field = "package", message = "Expected a package definition" } },
					missing = {},
					contrast = {},
					advice = {},
				}
		end
		if definition.base ~= nil and type(definition.base) ~= "table" then
			table.insert(errors, { field = "base", message = "Theme base must be a package" })
		end
		validate(definition, "package")
		if #errors > 0 then
			return nil, { ok = false, errors = errors, missing = {}, contrast = {}, advice = {} }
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
				table.insert(
					errors,
					{ field = "motion.feel", message = "motion is { feel = ... }. feel is calm, crisp or lively" }
				)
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
			table.insert(errors, { field = "identity.id", message = "A theme package needs an identity" })
		end
		if type(package.style) ~= "table" or type(package.style.themes) ~= "table" or #package.style.themes == 0 then
			table.insert(errors, { field = "style.themes", message = "A theme package needs at least one palette" })
		end
		if #errors > 0 then
			return nil, { ok = false, errors = errors, missing = {}, contrast = {}, advice = {} }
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
				table.insert(
					errors,
					{ field = "metrics.typography." .. role, message = "Type roles require a positive size" }
				)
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
			table.insert(errors, { field = "metrics.space", message = "Spacing steps must be a table of pixel sizes" })
		else
			for step, pixels in space do
				if type(step) ~= "string" or type(pixels) ~= "number" or pixels < 0 then
					table.insert(errors, {
						field = "metrics.space." .. tostring(step),
						message = "Spacing steps require a pixel size of 0 or more",
					})
				end
			end
		end
		local controlSizes = (package.metrics :: { controlSizes: unknown }).controlSizes
		local xsmall = if type(controlSizes) == "table" then (controlSizes :: { [string]: unknown }).xsmall else nil
		if xsmall ~= nil then
			for _, field in { "height", "paddingX", "iconSize" } do
				local value = if type(xsmall) == "table" then (xsmall :: { [string]: unknown })[field] else nil
				if type(value) ~= "number" or value < 0 then
					table.insert(errors, {
						field = "metrics.controlSizes.xsmall." .. field,
						message = "The xsmall rung needs a height, a paddingX and an iconSize of 0 or more",
					})
				end
			end
		end
		local targets = package.metrics.targetSizes
		local sizes: { [string]: unknown } = if type(targets) == "table" then targets :: { [string]: unknown } else {}
		local minimum = sizes.minimum
		for _, name in { "pointer", "inline" } do
			local value = sizes[name]
			if
				value ~= nil
				and (type(value) ~= "number" or value < 24 or (type(minimum) == "number" and value > minimum))
			then
				table.insert(errors, {
					field = "metrics.targetSizes." .. name,
					message = `targetSizes.{name} must be from 24 to targetSizes.minimum`,
				})
			end
		end
		for _, name in { "thumb", "thumbLarge" } do
			local value = sizes[name]
			if value ~= nil and (type(value) ~= "number" or (type(minimum) == "number" and value < minimum)) then
				table.insert(errors, {
					field = "metrics.targetSizes." .. name,
					message = `targetSizes.{name} must be a number of pixels, at least targetSizes.minimum`,
				})
			end
		end
		local controlFamilies = (package.metrics :: { controls: unknown }).controls
		local sheetControls = if type(controlFamilies) == "table"
			then (controlFamilies :: { [string]: unknown }).sheet
			else nil
		if sheetControls ~= nil and type(sheetControls) ~= "table" then
			table.insert(errors, { field = "metrics.controls.sheet", message = "controls.sheet must be a table" })
		elseif type(sheetControls) == "table" then
			for _, name in { "edgeMargin", "shortEdgeMargin" } do
				local value = (sheetControls :: { [string]: unknown })[name]
				if value ~= nil and (type(value) ~= "number" or value ~= value or value < 0 or value == math.huge) then
					table.insert(errors, {
						field = "metrics.controls.sheet." .. name,
						message = `controls.sheet.{name} must be a number of pixels, 0 or more`,
					})
				end
			end
		end
		local function numbersOnly(path: string, values: { [string]: number })
			if type(values) ~= "table" then
				table.insert(errors, { field = path, message = `{path} must be a table of numbers` })
				return
			end
			for name, value in values do
				if type(value) ~= "number" then
					table.insert(errors, {
						field = path .. "." .. tostring(name),
						message = `{path}.{tostring(name)} must be a number: viewing distance and resolution scale it`,
					})
				end
			end
		end
		local metrics = package.metrics
		numbersOnly("metrics.space", metrics.space)
		numbersOnly("metrics.strokes", metrics.strokes)
		numbersOnly("metrics.iconSizes", metrics.iconSizes)
		numbersOnly("metrics.radii", metrics.radii)
		numbersOnly("metrics.targetSizes", metrics.targetSizes)
		if type(metrics.controls) == "table" then
			for family, values in metrics.controls do
				numbersOnly("metrics.controls." .. family, values)
			end
		end
		local motion = (package.metrics :: { motion: unknown }).motion
		if type(motion) ~= "table" then
			table.insert(errors, { field = "metrics.motion", message = "Motion tokens must be a table" })
		else
			local function issue(path: string, message: string)
				table.insert(errors, { field = "metrics.motion." .. path, message = message })
			end
			local function number(path: string, value: unknown, low: number, high: number, open: boolean?)
				if type(value) ~= "number" or value > high or value < low or (open == true and value == low) then
					issue(path, `must be a number from {low} to {high}{if open then ", above " .. low else ""}`)
				end
			end
			local tokens = motion :: { [string]: unknown }
			local function each(group: string, check: (string, unknown) -> ())
				local entries = tokens[group]
				if entries == nil then
					return
				end
				if type(entries) ~= "table" then
					issue(group, "must be a table")
					return
				end
				for key, value in entries :: { [unknown]: unknown } do
					check(group .. "." .. tostring(key), value)
				end
			end
			for _, key in { "fast", "normal", "press", "hover" } do
				if tokens[key] ~= nil then
					number(key, tokens[key], 0, 10)
				end
			end
			if tokens.reducedFade ~= nil then
				number("reducedFade", tokens.reducedFade, 0, 10, true)
			end
			for _, key in { "revealFadeShare", "unfoldStart" } do
				if tokens[key] ~= nil then
					number(key, tokens[key], 0, 1)
				end
			end
			if tokens.restLimit ~= nil then
				number("restLimit", tokens.restLimit, 0, 1)
			end
			if tokens.frameLimit ~= nil then
				number("frameLimit", tokens.frameLimit, 0, 1)
			end
			for _, key in { "presentFadeIn", "presentFadeOut" } do
				if tokens[key] ~= nil then
					number(key, tokens[key], 0, 1, true)
				end
			end
			for _, role in { "popover", "menu", "dialog", "reveal", "sheet", "toast", "radial" } do
				each(role, function(path: string, value: unknown)
					number(path, value, 0, 10)
				end)
			end
			each("durations", function(path: string, value: unknown)
				number(path, value, 0, 10)
			end)
			each("springs", function(path: string, value: unknown)
				if typeof(value) ~= "table" then
					issue(path, "must be { period, damping }")
					return
				end
				local spring = value :: { period: unknown, damping: unknown }
				number(path .. ".period", spring.period, 0, 10, true)
				number(path .. ".damping", spring.damping, 0, 10, true)
			end)
			each("materialize", function(path: string, value: unknown)
				number(path, value, 0, 10, true)
			end)
			each("distances", function(path: string, value: unknown)
				number(path, value, 0, 10000)
			end)
			each("fling", function(path: string, value: unknown)
				number(path, value, 0, 100000, path ~= "fling.projection")
			end)
			each("easing", function(path: string, value: unknown)
				if type(value) ~= "string" or easingNames[value] == nil then
					issue(path, "must name a Compose.easing function")
				end
			end)
			each("styles", function(path: string, value: unknown)
				if type(value) ~= "string" or EASING_STYLES[value] == nil then
					issue(path, "must name an Enum.EasingStyle item")
				end
			end)
		end
		for index, rule in (package.rules or {}) :: { ThemeTypes.Rule } do
			for property, value in (rule.properties or rule.props or {}) :: ThemeTypes.AuthoredRuleProperties do
				if typeof(value) == "table" and getmetatable(value :: {}) == nil then
					local form = (value :: unknown) :: { [string]: unknown }
					local named = 0
					for _, key in DATA_FORMS do
						if form[key] ~= nil then
							named += 1
						end
					end
					if named == 0 and form.role == nil and form.metric == nil then
						table.insert(errors, {
							field = `rules.{index}.properties.{property}`,
							message = "A rule value table must be a role, a metric, udim, udim2, vector2, colorSequence or numberSequence",
						})
					elseif named > 1 then
						table.insert(errors, {
							field = `rules.{index}.properties.{property}`,
							message = "A rule value table must name one data form",
						})
					end
				end
				if type(value) == "table" then
					local reference = (value :: unknown) :: { metric: unknown, role: unknown }
					if
						reference.metric ~= nil
						and (reference.role ~= nil or support.numericMetric(package.metrics, reference.metric) == nil)
					then
						table.insert(errors, {
							field = `rules.{index}.properties.{property}`,
							message = "A metric reference must name one finite numeric theme metric",
						})
					end
				end
			end
		end
		local chrome: { [string]: ThemeTypes.SkinLayer } = package.chrome or {}
		local shadows: { [string]: ThemeTypes.Shadow } = package.style.shadows or {}
		local function checkLinks(value: unknown, path: string)
			if typeof(value) ~= "table" then
				return
			end
			local link = value :: { rotation: unknown, tint: unknown }
			if link.rotation ~= nil and link.rotation ~= 0 and link.rotation ~= 180 then
				table.insert(errors, { field = path .. ".rotation", message = "Art rotation must be 0 or 180" })
			end
			local tint = link.tint :: { [string]: unknown }
			if tint ~= nil then
				for _, channel in { "r", "g", "b" } do
					local amount = if type(tint) == "table" then tint[channel] else nil
					if type(amount) ~= "number" or amount < 0 or amount > 1 then
						table.insert(
							errors,
							{ field = path .. ".tint", message = "Art tint needs r, g and b from 0 to 1" }
						)
						break
					end
				end
			end
			for key, child in value :: { [unknown]: unknown } do
				checkLinks(child, path .. "." .. tostring(key))
			end
		end
		for slot, recipe in chrome do
			if slot == "panelTail" and recipe.kind ~= "native" and recipe.kind ~= "none" then
				local size, depth = recipe.size, recipe.overhang
				if
					recipe.kind ~= "fill"
					or type(size) ~= "table"
					or type(size.w) ~= "number"
					or type(size.h) ~= "number"
					or not (size.w > 0 and size.w < math.huge and size.h > 0 and size.h < math.huge)
					or type(depth) ~= "number"
					or not (depth > 0 and depth <= size.h)
					or recipe.asset == nil
					or (
						recipe.margin ~= nil
						and (type(recipe.margin) ~= "number" or not (recipe.margin >= 0 and recipe.margin < math.huge))
					)
				then
					table.insert(errors, {
						field = "chrome.panelTail",
						message = "Panel tail needs kind fill, an asset, positive finite size w/h, overhang in (0, size.h], and a nonnegative finite margin",
					})
				end
			end
			local shadow = recipe.shadow
			if type(shadow) == "string" and shadows[shadow] == nil and shadowPresets[shadow] == nil then
				table.insert(
					errors,
					{ field = "chrome." .. slot .. ".shadow", message = "Unknown shadow preset " .. shadow }
				)
			end
			checkLinks(recipe, "chrome." .. slot)
		end
		local function checkGlyph(value: unknown, path: string)
			if type(value) ~= "table" or ((value :: unknown) :: { codepoint: unknown }).codepoint == nil then
				return
			end
			local glyph = (value :: unknown) :: { codepoint: unknown, font: unknown }
			local point = glyph.codepoint
			if type(point) ~= "number" or point % 1 ~= 0 or point < 0 or point > 0x10FFFF then
				local message = "A glyph codepoint must be an integer from 0 to 0x10FFFF"
				table.insert(errors, { field = path .. ".codepoint", message = message })
			end
			if typeof(glyph.font) ~= "Font" and type(glyph.font) ~= "table" then
				table.insert(errors, { field = path .. ".font", message = "A glyph needs a Font or a font spec" })
			end
		end
		local declared: unknown = package.icons
		for name, entry in (if type(declared) == "table" then declared else {}) :: { [string]: unknown } do
			if type(entry) == "table" and ((entry :: unknown) :: { default: unknown }).default ~= nil then
				for state, variant in (entry :: unknown) :: { [string]: unknown } do
					checkGlyph(variant, `icons.{name}.{state}`)
				end
			else
				checkGlyph(entry, `icons.{name}`)
			end
		end
		if #errors > 0 then
			return nil, { ok = false, errors = errors, missing = {}, contrast = {}, advice = {} }
		end
		package.schema = schema
		local contrast: { ThemeTypes.ContrastResult } = {}
		local repairs: { ThemeTypes.ThemeIssue } = {}
		local function repaired(name: string, role: string, ground: string)
			table.insert(repairs, {
				field = "style." .. name,
				message = ("%s had a contrast below 4.5:1 on %s. Facet moved it toward white or black until it passed; set a color that passes to keep your own."):format(
					role,
					ground
				),
			})
		end
		for _, palette in package.style.themes do
			if
				type(palette) ~= "table"
				or type(palette.name) ~= "string"
				or (palette.colors ~= nil and type(palette.colors) ~= "table")
			then
				table.insert(
					errors,
					{ field = "style.themes", message = "Palettes require a name and color dictionary" }
				)
				continue
			end
			local base = support.neutralBase(neutral, palette.colors)
			local colors = merge(base.colors, palette.colors)
			local valid = true
			for role, value in colors do
				if not isColor(value) then
					valid = false
					table.insert(errors, {
						field = "colors." .. role,
						message = if role == "extra"
							then "'extra' belongs beside 'colors' in the palette, not inside 'colors'"
							else "Colors require RGB components between zero and one",
					})
				end
			end
			if valid then
				if palette.colors ~= nil then
					local authoredExtra: ThemeTypes.PaletteExtra = palette.extra or {}
					palette.extra = authoredExtra
					derivePalette(palette.colors, authoredExtra, colors)
				end
				local declared, step = palette.extra, steps[polarity(colors)]
				if type(declared) == "table" and step ~= nil and isColor(declared.control) then
					local control = declared.control :: ThemeTypes.RGB
					if declared.controlHover == nil then
						declared.controlHover = shade(control, step.hover)
					end
					if declared.controlPressed == nil then
						declared.controlPressed = shade(control, step.pressed)
					end
				end
				for _, pair in
					{
						{ "content", "surface" },
						{ "contentStrong", "surfaceStrong" },
						{ "onAccent", "accent" },
						{ "onDanger", "danger" },
						{ "onSuccess", "success" },
						{ "onWarning", "warning" },
					}
				do
					local ratio = ratioOf(colors[pair[1]], colors[pair[2]])
					local authored = palette.colors
					if ratio < 4.5 and authored ~= nil then
						local fixed = legible(colors[pair[1]], { colors[pair[2]] })
						colors[pair[1]] = fixed
						authored[pair[1]] = fixed
						ratio = ratioOf(fixed, colors[pair[2]])
						repaired(palette.name, pair[1], pair[2])
					end
					table.insert(contrast, { pair = pair[1] .. "/" .. pair[2], ratio = ratio, ok = ratio >= 4.5 })
					if ratio < 4.5 then
						table.insert(
							errors,
							{ field = "style." .. palette.name, message = pair[1] .. " contrast is below 4.5:1" }
						)
					end
				end
				local extra = merge(base.extra or {}, palette.extra or {}) :: { [string]: ThemeTypes.RGB? }
				local secondary = extra.contentSecondary
				local owned = palette.extra
				if
					type(secondary) == "table"
					and owned ~= nil
					and (ratioOf(secondary, colors.surface) < 4.5 or ratioOf(secondary, colors.surfaceStrong) < 4.5)
				then
					secondary = legible(secondary, { colors.surface, colors.surfaceStrong })
					owned.contentSecondary = secondary
					extra.contentSecondary = secondary
					repaired(palette.name, "contentSecondary", "surface and surfaceStrong")
				end
				if type(secondary) == "table" then
					for _, ground in { "surface", "surfaceStrong" } do
						local ratio = ratioOf(secondary, colors[ground])
						table.insert(
							contrast,
							{ pair = "contentSecondary/" .. ground, ratio = ratio, ok = ratio >= 4.5 }
						)
						if ratio < 4.5 then
							table.insert(errors, {
								field = "style." .. palette.name,
								message = "contentSecondary contrast on " .. ground .. " is below 4.5:1",
							})
						end
					end
				end
				local selectedFill = extra.controlSelected
				local selectedLabel = extra.onSelected or colors.content
				if type(selectedFill) == "table" and type(selectedLabel) == "table" then
					local ratio = ratioOf(selectedLabel, selectedFill)
					if ratio < 4.5 and owned ~= nil then
						local fixed = legible(selectedLabel, { selectedFill })
						owned.onSelected = fixed
						ratio = ratioOf(fixed, selectedFill)
						repaired(palette.name, "onSelected", "controlSelected")
					end
					table.insert(contrast, { pair = "onSelected/controlSelected", ratio = ratio, ok = ratio >= 4.5 })
					if ratio < 4.5 then
						table.insert(
							errors,
							{ field = "style." .. palette.name, message = "onSelected contrast is below 4.5:1" }
						)
					end
				end
			end
		end
		if #errors > 0 then
			return nil, { ok = false, errors = errors, missing = {}, contrast = contrast, advice = {} }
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
