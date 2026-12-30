--!strict
local ThemeTypes = require("./theme_types")
local support = require("./theme_support")

local asRecord, shadowPresets = support.asRecord, support.shadowPresets

local DATA_FORMS = table.freeze({ "udim", "udim2", "vector2", "colorSequence", "numberSequence" })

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

local MOTION_LIMITS: { { key: string, high: number, open: boolean? } } = {
	{ key = "fast", high = 10 },
	{ key = "normal", high = 10 },
	{ key = "press", high = 10 },
	{ key = "hover", high = 10 },
	{ key = "reducedFade", high = 10, open = true },
	{ key = "revealFadeShare", high = 1 },
	{ key = "unfoldStart", high = 1 },
	{ key = "restLimit", high = 1 },
	{ key = "frameLimit", high = 1 },
	{ key = "presentFadeIn", high = 1, open = true },
	{ key = "presentFadeOut", high = 1, open = true },
}

return function(package: ThemeTypes.ThemePackage, easingNames: { read [string]: unknown }, fail: (string, string) -> ())
	local controlSizes = asRecord(package.metrics).controlSizes
	local xsmall = if type(controlSizes) == "table" then asRecord(controlSizes).xsmall else nil
	if xsmall ~= nil then
		for _, field in { "height", "paddingX", "iconSize" } do
			local value = if type(xsmall) == "table" then asRecord(xsmall)[field] else nil
			if type(value) ~= "number" or value < 0 then
				fail(
					"metrics.controlSizes.xsmall." .. field,
					"The xsmall rung needs a height, a paddingX and an iconSize of 0 or more"
				)
			end
		end
	end
	local targets = package.metrics.targetSizes
	local sizes: { [unknown]: unknown } = if type(targets) == "table" then asRecord(targets) else {}
	local minimum = sizes.minimum
	for _, name in { "pointer", "inline" } do
		local value = sizes[name]
		if
			value ~= nil
			and (type(value) ~= "number" or value < 24 or (type(minimum) == "number" and value > minimum))
		then
			fail("metrics.targetSizes." .. name, `targetSizes.{name} must be from 24 to targetSizes.minimum`)
		end
	end
	for _, name in { "thumb", "thumbLarge" } do
		local value = sizes[name]
		if value ~= nil and (type(value) ~= "number" or (type(minimum) == "number" and value < minimum)) then
			fail(
				"metrics.targetSizes." .. name,
				`targetSizes.{name} must be a number of pixels, at least targetSizes.minimum`
			)
		end
	end
	local controlFamilies = asRecord(package.metrics).controls
	local sheetControls = if type(controlFamilies) == "table" then asRecord(controlFamilies).sheet else nil
	if sheetControls ~= nil and type(sheetControls) ~= "table" then
		fail("metrics.controls.sheet", "controls.sheet must be a table")
	elseif type(sheetControls) == "table" then
		for _, name in { "edgeMargin", "shortEdgeMargin" } do
			local value = asRecord(sheetControls)[name]
			if value ~= nil and (type(value) ~= "number" or value ~= value or value < 0 or value == math.huge) then
				fail("metrics.controls.sheet." .. name, `controls.sheet.{name} must be a number of pixels, 0 or more`)
			end
		end
	end
	local function numbersOnly(path: string, values: { [string]: number })
		if type(values) ~= "table" then
			fail(path, `{path} must be a table of numbers`)
			return
		end
		for name, value in values do
			if type(value) ~= "number" then
				fail(
					path .. "." .. tostring(name),
					`{path}.{tostring(name)} must be a number: viewing distance and resolution scale it`
				)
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
	local motion = asRecord(package.metrics).motion
	if type(motion) ~= "table" then
		fail("metrics.motion", "Motion tokens must be a table")
	else
		local function issue(path: string, message: string)
			fail("metrics.motion." .. path, message)
		end
		local function number(path: string, value: unknown, low: number, high: number, open: boolean?)
			if type(value) ~= "number" or value > high or value < low or (open == true and value == low) then
				issue(path, `must be a number from {low} to {high}{if open then ", above " .. low else ""}`)
			end
		end
		local tokens = asRecord(motion)
		local function each(group: string, check: (string, unknown) -> ())
			local entries = tokens[group]
			if entries == nil then
				return
			end
			if type(entries) ~= "table" then
				issue(group, "must be a table")
				return
			end
			for key, value in asRecord(entries) do
				check(group .. "." .. tostring(key), value)
			end
		end
		for _, limit in MOTION_LIMITS do
			if tokens[limit.key] ~= nil then
				number(limit.key, tokens[limit.key], 0, limit.high, limit.open)
			end
		end
		for _, role in { "popover", "menu", "dialog", "reveal", "sheet", "toast", "radial", "durations" } do
			each(role, function(path: string, value: unknown)
				number(path, value, 0, 10)
			end)
		end
		each("springs", function(path: string, value: unknown)
			if typeof(value) ~= "table" then
				issue(path, "must be { period, damping }")
				return
			end
			local spring = asRecord(value)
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
	local rules: { ThemeTypes.Rule } = package.rules or {}
	for index, rule in rules do
		local properties: ThemeTypes.AuthoredRuleProperties = rule.properties or rule.props or {}
		for property, value in properties do
			if typeof(value) == "table" and getmetatable(value) == nil then
				local form = asRecord(value)
				local named = 0
				for _, key in DATA_FORMS do
					if form[key] ~= nil then
						named += 1
					end
				end
				if named == 0 and form.role == nil and form.metric == nil then
					fail(
						`rules.{index}.properties.{property}`,
						"A rule value table must be a role, a metric, udim, udim2, vector2, colorSequence or numberSequence"
					)
				elseif named > 1 then
					fail(`rules.{index}.properties.{property}`, "A rule value table must name one data form")
				end
			end
			if type(value) == "table" then
				local reference = asRecord(value)
				if
					reference.metric ~= nil
					and (reference.role ~= nil or support.numericMetric(package.metrics, reference.metric) == nil)
				then
					fail(
						`rules.{index}.properties.{property}`,
						"A metric reference must name one finite numeric theme metric"
					)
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
		local link = asRecord(value)
		if link.rotation ~= nil and link.rotation ~= 0 and link.rotation ~= 180 then
			fail(path .. ".rotation", "Art rotation must be 0 or 180")
		end
		local tint = link.tint
		if tint ~= nil then
			for _, channel in { "r", "g", "b" } do
				local amount = if type(tint) == "table" then asRecord(tint)[channel] else nil
				if type(amount) ~= "number" or amount < 0 or amount > 1 then
					fail(path .. ".tint", "Art tint needs r, g and b from 0 to 1")
					break
				end
			end
		end
		for key, child in asRecord(value) do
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
				fail(
					"chrome.panelTail",
					"Panel tail needs kind fill, an asset, positive finite size w/h, overhang in (0, size.h], and a nonnegative finite margin"
				)
			end
		end
		local shadow = recipe.shadow
		if type(shadow) == "string" and shadows[shadow] == nil and shadowPresets[shadow] == nil then
			fail("chrome." .. slot .. ".shadow", "Unknown shadow preset " .. shadow)
		end
		checkLinks(recipe, "chrome." .. slot)
	end
	local function checkGlyph(value: unknown, path: string)
		if type(value) ~= "table" or asRecord(value).codepoint == nil then
			return
		end
		local glyph = asRecord(value)
		local point = glyph.codepoint
		if type(point) ~= "number" or point % 1 ~= 0 or point < 0 or point > 0x10FFFF then
			local message = "A glyph codepoint must be an integer from 0 to 0x10FFFF"
			fail(path .. ".codepoint", message)
		end
		if typeof(glyph.font) ~= "Font" and type(glyph.font) ~= "table" then
			fail(path .. ".font", "A glyph needs a Font or a font spec")
		end
	end
	local declared: unknown = package.icons
	local icons: { [unknown]: unknown } = if type(declared) == "table" then asRecord(declared) else {}
	for name, entry in icons do
		if type(entry) == "table" and asRecord(entry).default ~= nil then
			for state, variant in asRecord(entry) do
				checkGlyph(variant, `icons.{name}.{state}`)
			end
		else
			checkGlyph(entry, `icons.{name}`)
		end
	end
end
