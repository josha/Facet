--!strict
local ThemeTypes = require("./theme_types")
local support = require("./theme_support")

local asRecord, merge = support.asRecord, support.merge
local linear, luminance, ratioOf = support.linear, support.rgbLuminance, support.rgbContrast

local function isColor(value: unknown): boolean
	if typeof(value) ~= "table" then
		return false
	end
	for _, channel in { "r", "g", "b" } do
		local component = asRecord(value)[channel]
		if type(component) ~= "number" or not (component >= 0 and component <= 1) then
			return false
		end
	end
	return true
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

return function(
	package: ThemeTypes.ThemePackage,
	neutral: ThemeTypes.ThemePackage,
	stepFor: ({ [string]: ThemeTypes.RGB }) -> { hover: number, pressed: number }?,
	fail: (string, string) -> ()
): ({ ThemeTypes.ContrastResult }, { ThemeTypes.ThemeIssue })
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
			fail("style.themes", "Palettes require a name and color dictionary")
			continue
		end
		local base = support.neutralBase(neutral, palette.colors)
		local colors = merge(base.colors, palette.colors)
		local valid = true
		for role, value in colors do
			if not isColor(value) then
				valid = false
				fail(
					"colors." .. role,
					if role == "extra"
						then "'extra' belongs beside 'colors' in the palette, not inside 'colors'"
						else "Colors require RGB components between zero and one"
				)
			end
		end
		local function judge(pair: string, ratio: number, message: string)
			table.insert(contrast, { pair = pair, ratio = ratio, ok = ratio >= 4.5 })
			if ratio < 4.5 then
				fail("style." .. palette.name, message)
			end
		end
		if valid then
			if palette.colors ~= nil then
				local authoredExtra: ThemeTypes.PaletteExtra = palette.extra or {}
				palette.extra = authoredExtra
				derivePalette(palette.colors, authoredExtra, colors)
			end
			local declared, step = palette.extra, stepFor(colors)
			if type(declared) == "table" and step ~= nil and declared.control ~= nil and isColor(declared.control) then
				local control = declared.control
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
				judge(pair[1] .. "/" .. pair[2], ratio, pair[1] .. " contrast is below 4.5:1")
			end
			local baseExtra: ThemeTypes.PaletteExtra = base.extra or {}
			local extra = merge(baseExtra, palette.extra or {})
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
					judge(
						"contentSecondary/" .. ground,
						ratioOf(secondary, colors[ground]),
						"contentSecondary contrast on " .. ground .. " is below 4.5:1"
					)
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
				judge("onSelected/controlSelected", ratio, "onSelected contrast is below 4.5:1")
			end
		end
	end
	return contrast, repairs
end
