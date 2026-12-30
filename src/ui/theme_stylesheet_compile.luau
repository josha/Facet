--!strict
--!native
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local support = require("./theme_support")
local RuleKit = require("./theme_rule_kit")

local sameProperties, weakEntry = support.sameProperties, support.weakEntry

export type NativeRule = RuleKit.NativeRule
type Tokens = { [string]: Color3? }

local tokenDiffs: { [Tokens]: { [Tokens]: { string } } } = {}
support.weakKeys(tokenDiffs)

local function tokenChanges(before: Tokens, after: Tokens): { string }
	local known = weakEntry(tokenDiffs, before)
	local cached = known[after]
	if cached == nil then
		local changed: { string } = {}
		for token, value in after do
			if before[token] ~= value then
				table.insert(changed, token)
			end
		end
		known[after] = changed
		cached = changed
	end
	return cached
end

local function recordTokenChanges(before: Tokens, after: Tokens, changed: { string })
	weakEntry(tokenDiffs, before)[after] = changed
	weakEntry(tokenDiffs, after)[before] = changed
end

local byIdOf: { [{ NativeRule }]: { [string]: NativeRule } } = {}
support.weakKeys(byIdOf)
local changesOf: { [{ NativeRule }]: { [{ NativeRule }]: { number }? } } = {}
support.weakKeys(changesOf)

local function changesBetween(before: { NativeRule }, after: { NativeRule }): { number }?
	local known = weakEntry(changesOf, before)
	local cached = known[after]
	if cached ~= nil or #before ~= #after then
		return cached
	end
	local changed: { number } = {}
	for index, definition in after do
		local previous = before[index]
		if previous.id ~= definition.id or previous.selector ~= definition.selector then
			return nil
		end
		if previous.priority ~= definition.priority or previous.properties ~= definition.properties then
			table.insert(changed, index)
		end
	end
	known[after] = changed
	weakEntry(changesOf, after)[before] = changed
	return changed
end

local function indexById(list: { NativeRule }): { [string]: NativeRule }
	local byId = byIdOf[list]
	if byId == nil then
		local made: { [string]: NativeRule } = {}
		for _, definition in list do
			made[definition.id] = definition
		end
		byIdOf[list] = made
		byId = made
	end
	return byId
end

local lastCompiled: { [Engine.RobloxTypes]: { NativeRule } } = {}
support.weakKeys(lastCompiled)

local EASING_STYLES: { [string]: string } = {
	Quad = "Quad",
	Cubic = "Cubic",
	Quart = "Quart",
	Quint = "Quint",
	Sine = "Sine",
	Expo = "Exponential",
	Circ = "Circular",
	Back = "Back",
	Elastic = "Elastic",
	Bounce = "Bounce",
}

local function easingStyle(name: string): (string, string)
	if name == "linear" then
		return "Linear", "Out"
	end
	local direction, rest = "Out", name
	if string.sub(name, 1, 5) == "inOut" then
		direction, rest = "InOut", string.sub(name, 6)
	elseif string.sub(name, 1, 3) == "out" then
		direction, rest = "Out", string.sub(name, 4)
	elseif string.sub(name, 1, 2) == "in" then
		direction, rest = "In", string.sub(name, 3)
	end
	return EASING_STYLES[rest] or "Quad", direction
end

type Sized = { rules: { NativeRule }, sizes: { [string]: number }, tokens: { [string]: Color3? } }
local function textSizeToken(size: number): string
	return "FacetTextSize_" .. string.gsub(tostring(size), "%.", "_")
end
local function sized(rules: { NativeRule }): Sized
	local sizes: { [string]: number } = {}
	for _, definition in rules do
		local size = definition.properties.TextSize
		if type(size) == "number" then
			local token = textSizeToken(size)
			sizes[token] = size
			definition.properties.TextSize = "$" .. token
		end
	end
	return { rules = rules, sizes = sizes, tokens = (rules[1] and rules[1].tokens) or {} }
end
export type PaintState = "normal" | "press" | "hover" | "pop" | "instant"
local TOKENS: { [PaintState]: string } = {
	normal = "FacetMotionNormal",
	press = "FacetMotionPress",
	hover = "FacetMotionHover",
	pop = "FacetMotionRegionPop",
	instant = "FacetMotionInstant",
}
local stateCache: { [string]: PaintState } = {}
local function stateOf(selector: string): PaintState
	local cached = stateCache[selector]
	if cached then
		return cached
	end
	local state: PaintState = if string.find(selector, ".facet-region-pop#Rest", 1, true)
		then "instant"
		elseif string.find(selector, ".facet-region-pop", 1, true) then "pop"
		elseif string.find(selector, ":Press", 1, true) then "press"
		elseif string.find(selector, ":Hover", 1, true) then "hover"
		else "normal"
	stateCache[selector] = state
	return state
end
type ByTiming = { [string]: { [string]: string } }
local emptyTransitions: { [string]: string } = {}
local EMPTY_TRANSITIONS: { [string]: string } = table.freeze(emptyTransitions)
local emptyTokens: { string } = {}
local EMPTY_TOKENS: { string } = table.freeze(emptyTokens)
local colorTokensCache: { [ThemeTypes.RuleProperties]: { string } } = {}
support.weakKeys(colorTokensCache)
local function colorTokensIn(properties: ThemeTypes.RuleProperties): { string }
	local cached = colorTokensCache[properties]
	if cached ~= nil then
		return cached
	end
	local found: { string }? = nil
	for _, value in properties do
		if type(value) == "string" and string.sub(value, 1, 12) == "$FacetColor_" then
			local token = string.sub(value, 2)
			if found == nil then
				found = { token }
			elseif table.find(found, token) == nil then
				table.insert(found, token)
			end
		end
	end
	local final = found or EMPTY_TOKENS
	colorTokensCache[properties] = final
	return final
end
local transitionTables: { [ThemeTypes.RuleProperties]: ByTiming } = {}
support.weakKeys(transitionTables)
type Known = { [ThemeTypes.RuleProperties]: boolean }
local comparisons: { [ThemeTypes.RuleProperties]: Known } = {}
support.weakKeys(comparisons)
local compiledFor: { [Engine.RobloxTypes]: { [ThemeTypes.ReadOnlyThemePackage]: { [string]: Sized } } } = {}
support.weakKeys(compiledFor)
export type TimingMemo = { [boolean]: { [string]: TweenInfo } }
type MotionCache = { defaults: { [string]: TweenInfo }, packages: { [ThemeTypes.ReadOnlyThemePackage]: TimingMemo } }
local timingsFor: { [Engine.RobloxTypes]: MotionCache } = {}
support.weakKeys(timingsFor)
local CONTENT_CACHE_LIMIT = 16
type ContentCache = { entries: { [string]: Sized }, count: number }
local compiledByContent: { [Engine.RobloxTypes]: ContentCache } = {}
support.weakKeys(compiledByContent)
type LastBuilt = {
	package: ThemeTypes.ReadOnlyThemePackage,
	palette: string?,
	compiled: Sized,
}
local lastBuiltFor: { [Engine.RobloxTypes]: LastBuilt } = {}
support.weakKeys(lastBuiltFor)

export type PaletteUpdater = (
	ThemeTypes.ReadOnlyThemePackage,
	string?,
	Engine.RobloxTypes,
	ThemeTypes.ReadOnlyThemePackage,
	string?,
	{ [string]: Color3? }
) -> ({ [string]: Color3? }?, { string }?)
local function transitionsFor(properties: ThemeTypes.RuleProperties, timing: string): { [string]: string }
	local byTiming = transitionTables[properties]
	if byTiming == nil then
		local fresh: ByTiming = {}
		byTiming = fresh
		transitionTables[properties] = fresh
	end
	local transitions = byTiming[timing]
	if transitions == nil then
		local built: { [string]: string }? = nil
		local scales = timing == "FacetMotionRegionPop" or timing == "FacetMotionInstant"
		for property, value in properties do
			if
				typeof(value) == "Color3"
				or (type(value) == "string" and string.sub(value, 1, 12) == "$FacetColor_")
				or string.find(property, "Transparency$")
				or (scales and property == "Scale")
			then
				if built == nil then
					built = {}
				end
				assert(built)[property] = "$" .. timing
			end
		end
		local final = built or EMPTY_TRANSITIONS
		byTiming[timing] = final
		transitions = final
	end
	return transitions
end

local function sameRuleProperties(left: ThemeTypes.RuleProperties, right: ThemeTypes.RuleProperties): boolean
	local known = weakEntry(comparisons, left)
	local same = known[right]
	if same == nil then
		same = sameProperties(left, right)
		known[right] = same
	end
	return same
end

export type Compiler = {
	rules: (ThemeTypes.ReadOnlyThemePackage, string?) -> Sized,
	timing: (ThemeTypes.ReadOnlyThemePackage, PaintState, (TweenInfo | false)?, boolean) -> TweenInfo,
	timings: { [ThemeTypes.ReadOnlyThemePackage]: TimingMemo },
}

local function open(
	types: Engine.RobloxTypes,
	neutral: ThemeTypes.ReadOnlyThemePackage,
	rulesFor: (ThemeTypes.ReadOnlyThemePackage, string?, Engine.RobloxTypes) -> { NativeRule },
	paletteOnlyTokens: PaletteUpdater?
): Compiler
	local motionCache = timingsFor[types]
	if motionCache == nil then
		local fresh: MotionCache = { defaults = {}, packages = setmetatable({}, { __mode = "ks" }) }
		motionCache = fresh
		timingsFor[types] = motionCache
	end
	local defaultTimings = motionCache.defaults
	local function timingFor(
		package: ThemeTypes.ReadOnlyThemePackage,
		role: PaintState,
		explicit: (TweenInfo | false)?,
		snapped: boolean
	): TweenInfo
		local motion = package.metrics.motion
		local normal = if motion and motion.normal then motion.normal else neutral.metrics.motion.normal
		local seconds
		local style = (motion and motion.styles and motion.styles.paint) or assert(neutral.metrics.motion.styles).paint
		local direction = "Out"
		if role == "instant" or snapped or explicit == false then
			seconds = 0
		elseif role == "pop" then
			local durations: { [string]: number } = (motion and motion.durations) or {}
			seconds = durations.regionPop or assert(neutral.metrics.motion.durations).regionPop
			local easing: { [string]: string } = (motion and motion.easing) or {}
			style, direction = easingStyle(easing.present or assert(neutral.metrics.motion.easing).present)
		elseif explicit ~= nil then
			return explicit
		elseif role == "normal" then
			seconds = normal
		else
			local authored = if motion then (if role == "press" then motion.press else motion.hover) else nil
			local fallback = if role == "press" then neutral.metrics.motion.press else neutral.metrics.motion.hover
			seconds = math.min(assert(authored or fallback), normal)
		end
		local key = `{seconds}|{style}|{direction}`
		local cached: TweenInfo? = defaultTimings[key]
		if cached then
			return cached
		end
		local timing = types.TweenInfo.new(
			seconds,
			assert(types.Enum.EasingStyle:FromName(style)),
			assert(types.Enum.EasingDirection:FromName(direction))
		)
		defaultTimings[key] = timing
		return timing
	end
	local function tryPaletteFastPath(package: ThemeTypes.ReadOnlyThemePackage, palette: string?): Sized?
		if paletteOnlyTokens == nil then
			return nil
		end
		local last = lastBuiltFor[types]
		if last == nil then
			return nil
		end
		local updated, changed =
			paletteOnlyTokens(package, palette, types, last.package, last.palette, last.compiled.tokens)
		if updated == nil then
			return nil
		end
		if changed ~= nil and updated ~= last.compiled.tokens then
			recordTokenChanges(last.compiled.tokens, updated, changed)
		end
		local cachedTimings = motionCache.packages[last.package]
		if cachedTimings ~= nil and motionCache.packages[package] == nil and support.sealed(package) then
			motionCache.packages[package] = cachedTimings
		end
		return { rules = last.compiled.rules, sizes = last.compiled.sizes, tokens = updated }
	end
	local function compiledRules(package: ThemeTypes.ReadOnlyThemePackage, palette: string?): Sized
		local key = palette or ""
		local packages = compiledFor[types]
		local known = if packages then packages[package] else nil
		local cached = if known then known[key] else nil
		if cached then
			return cached
		end
		local function remember(compiled: Sized)
			local byPackage = weakEntry(compiledFor, types)
			local byPalette = byPackage[package]
			if byPalette == nil then
				byPalette = {}
				byPackage[package] = byPalette
			end
			byPalette[key] = compiled
		end
		local reused = tryPaletteFastPath(package, palette)
		if reused ~= nil then
			if support.sealed(package) then
				remember(reused)
			end
			return reused
		end
		if not support.sealed(package) then
			local cache = compiledByContent[types]
			if cache == nil then
				local fresh: ContentCache = { entries = {}, count = 0 }
				cache = fresh
				compiledByContent[types] = fresh
			end
			local content = support.contentKey(package) .. "|" .. key
			local known = cache.entries[content]
			if known then
				return known
			end
			if cache.count >= CONTENT_CACHE_LIMIT then
				table.clear(cache.entries)
				cache.count = 0
			end
			local compiled = sized(rulesFor(package, palette, types))
			cache.entries[content] = compiled
			cache.count += 1
			return compiled
		end
		local compiled = sized(rulesFor(package, palette, types))
		local result = compiled.rules
		local previous = lastCompiled[types]
		remember(compiled)
		if previous ~= nil then
			local byId = indexById(previous)
			for index, definition in result do
				local prior = byId[definition.id]
				if prior and sameProperties(prior.properties, definition.properties) then
					definition.properties = prior.properties
					if
						index > 1
						and prior.selector == definition.selector
						and prior.priority == definition.priority
					then
						result[index] = prior
					end
				end
			end
			changesBetween(previous, result)
			local before, after = previous[1] and previous[1].tokens, compiled.tokens
			if before and after then
				tokenChanges(before, after)
				tokenChanges(after, before)
			end
		end
		indexById(result)
		lastCompiled[types] = result
		lastBuiltFor[types] = { package = package, palette = palette, compiled = compiled }
		return compiled
	end
	return { rules = compiledRules, timing = timingFor, timings = motionCache.packages }
end

return {
	TOKENS = TOKENS,
	open = open,
	stateOf = stateOf,
	tokenChanges = tokenChanges,
	changesBetween = changesBetween,
	indexById = indexById,
	colorTokensIn = colorTokensIn,
	transitionsFor = transitionsFor,
	sameRuleProperties = sameRuleProperties,
}
