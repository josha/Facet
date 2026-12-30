--!strict
--!native
local firstFrame = require("./first_frame")
local ComposeTypes = require("../vendor/compose/src/core")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local motionLevels = require("./motion")
local support = require("./theme_support")
local Compile = require("./theme_stylesheet_compile")
local Inputs = require("./theme_stylesheet_inputs")

local read, typesFor, sameProperties = support.read, support.typesFor, support.sameProperties

type NativeRule = Compile.NativeRule
type Tokens = { [string]: Color3? }

local TOKENS, stateOf, transitionsFor = Compile.TOKENS, Compile.stateOf, Compile.transitionsFor
local tokenChanges, changesBetween, indexById = Compile.tokenChanges, Compile.changesBetween, Compile.indexById
local colorTokensIn, sameRuleProperties = Compile.colorTokensIn, Compile.sameRuleProperties
local TEXT_RANKS: { [unknown]: number } = { Medium = 0, Large = 1, Larger = 2, Largest = 3 }

return function(
	neutral: ThemeTypes.ReadOnlyThemePackage,
	rulesFor: (ThemeTypes.ReadOnlyThemePackage, string?, Engine.RobloxTypes) -> { NativeRule },
	forDistance: (ThemeTypes.ReadOnlyThemePackage, string?) -> ThemeTypes.ReadOnlyThemePackage,
	Compose: typeof(ComposeTypes),
	runtime: ComposeTypes.Runtime,
	packageOrReadable: Engine.Input<ThemeTypes.ReadOnlyThemePackage>?,
	options: ThemeTypes.ThemeOptions?,
	paletteOnlyTokens: Compile.PaletteUpdater?
): StyleSheet
	local settings: ThemeTypes.ThemeOptions = options or {}
	local types = typesFor(settings)
	local Host = (runtime.constructors :: unknown) :: Engine.Host
	assert(
		((settings :: unknown) :: { [string]: unknown }).reducedMotion == nil,
		'Facet createStyleSheet: the reducedMotion option is gone; set motionLevel = "normal", "limited" or "none"'
	)
	local function snaps(use: ComposeTypes.Use): boolean
		local sources: { unknown } = if settings.motionLevel ~= nil
			then { settings.motionLevel }
			else motionLevels.published(runtime)
		for _, source in sources do
			local chosen = read(source :: Engine.Input<("normal" | "limited" | "none")?>, use)
			if chosen ~= nil and motionLevels.resolve(chosen, false) == "none" then
				return true
			end
		end
		return false
	end
	local preferredTextSize = ((runtime :: unknown) :: { [string]: unknown }).FacetTextPreference
	local inputs = Inputs.preferences(Compose, settings, types, preferredTextSize ~= nil)
	local nativeTextSize, preferredTransparency = inputs.nativeTextSize, inputs.transparency
	local hover, distant = inputs.hover, inputs.distant
	local function textRank(value: unknown): number
		local name = if typeof(value) == "EnumItem" then value.Name else value
		return TEXT_RANKS[name] or 0
	end
	local hoverless: { [{ NativeRule }]: { NativeRule } } = setmetatable({}, { __mode = "ks" })
	local function withoutHover(rules: { NativeRule }): { NativeRule }
		local cached = hoverless[rules]
		if cached then
			return cached
		end
		local kept: { NativeRule } = {}
		for _, definition in rules do
			if not string.find(definition.selector, ":Hover", 1, true) then
				table.insert(kept, definition)
			end
		end
		hoverless[rules] = kept
		return kept
	end
	local function preferenceFor(use: ComposeTypes.Use): number
		local value = read(preferredTransparency, use)
		return if type(value) == "number" and value == value then math.clamp(value, 0, 1) else 1
	end
	local compiler = Compile.open(types, neutral, rulesFor, paletteOnlyTokens)
	local compiledRules, timingFor, sharedTimings = compiler.rules, compiler.timing, compiler.timings
	local demand = Inputs.demand(Compose, runtime, settings)
	local demandDriven, arrivals, wanted = demand.driven, demand.arrivals, demand.wanted
	local definitions: { [string]: NativeRule } = {}
	local scaled: { [NativeRule]: { preference: number, properties: ThemeTypes.RuleProperties } } = setmetatable(
		{},
		{ __mode = "ks" }
	)
	local function withPreference(definition: NativeRule, preference: number): NativeRule
		local translucent = definition.properties.BackgroundTransparency
		if
			preference >= 1
			or (definition.selector ~= ".facet-scrim" and definition.selector ~= ".facet-scrim.facet-radial-scrim")
			or type(translucent) ~= "number"
			or translucent <= 0
			or translucent >= 1
		then
			return definition
		end
		local cached = scaled[definition]
		if cached == nil or cached.preference ~= preference then
			local properties = table.clone(definition.properties)
			properties.BackgroundTransparency = translucent * preference
			cached = { preference = preference, properties = properties }
			scaled[definition] = cached
		end
		return {
			id = definition.id,
			selector = definition.selector,
			priority = definition.priority,
			properties = cached.properties,
		}
	end
	local currentIds: { string } = {}
	type MountedRule = {
		node: StyleRule,
		priority: number,
		properties: ThemeTypes.RuleProperties?,
		transitions: { [string]: string }?,
		sizeToken: string?,
		colorTokens: { string }?,
	}
	local mounted: { [string]: MountedRule } = {}
	local written: { [string]: TweenInfo } = {}
	local writtenTokens: { [string]: Color3? }? = nil
	local writtenColors: { [string]: Color3? } = {}
	local mountedColorCounts: { [string]: number } = {}
	local currentColorTokens: { [string]: Color3? } = {}
	local writtenSizes: { [string]: number } = {}
	local mountedSizeCounts: { [string]: number } = {}
	local currentSizes: { [string]: number } = {}
	local currentTextOffset = 0
	local timingMemo: { [ThemeTypes.ReadOnlyThemePackage]: Compile.TimingMemo } = {}
	support.weakKeys(timingMemo)
	local applied: { NativeRule }? = nil
	local appliedArrivals = 0
	local initialIds: { [string]: boolean }? = nil
	local warmed: { [ThemeTypes.ReadOnlyThemePackage]: boolean } = setmetatable({}, { __mode = "ks" })
	local sheet = Host.StyleSheet(settings.name or "FacetTheme")({})
	local createNode = runtime.host.render.createNode
	do
		local probe = createNode("StyleRule") :: StyleRule
		probe.Name = "FacetFirstFrame"
		probe.Selector = "." .. firstFrame.TAG
		probe:SetProperties({ BackgroundTransparency = firstFrame.STYLED })
		probe.Parent = sheet
	end
	if demand.tracked then
		Inputs.trackSubtree(Compose, runtime, sheet)
	end
	local function ensureColorToken(token: string)
		local value = currentColorTokens[token]
		if value ~= nil and writtenColors[token] ~= value then
			writtenColors[token] = value
			sheet:SetAttribute(token, value)
		end
	end
	local function ensureSizeToken(token: string)
		local base = currentSizes[token]
		if base ~= nil then
			local value = math.max(1, base + currentTextOffset)
			if writtenSizes[token] ~= value then
				writtenSizes[token] = value
				sheet:SetAttribute(token, value)
			end
		end
	end
	local function trackSizeToken(record: MountedRule, properties: ThemeTypes.RuleProperties?)
		if not demandDriven then
			return
		end
		local nextToken: string? = nil
		if properties ~= nil then
			local value = properties.TextSize
			if type(value) == "string" and string.sub(value, 1, 15) == "$FacetTextSize_" then
				nextToken = string.sub(value, 2)
			end
		end
		local previousToken = record.sizeToken
		if previousToken ~= nextToken then
			if previousToken ~= nil then
				local left = (mountedSizeCounts[previousToken] or 1) - 1
				mountedSizeCounts[previousToken] = if left > 0 then left else nil
			end
			record.sizeToken = nextToken
			if nextToken ~= nil then
				mountedSizeCounts[nextToken] = (mountedSizeCounts[nextToken] or 0) + 1
				ensureSizeToken(nextToken)
			end
		end
		local nextColors: { string }? = if properties ~= nil then colorTokensIn(properties) else nil
		local previousColors = record.colorTokens
		if previousColors ~= nextColors then
			if previousColors ~= nil then
				for _, token in previousColors do
					local left = (mountedColorCounts[token] or 1) - 1
					mountedColorCounts[token] = if left > 0 then left else nil
				end
			end
			record.colorTokens = nextColors
			if nextColors ~= nil then
				for _, token in nextColors do
					mountedColorCounts[token] = (mountedColorCounts[token] or 0) + 1
					ensureColorToken(token)
				end
			end
		end
	end
	local function apply(record: MountedRule, definition: NativeRule)
		if record.priority ~= definition.priority then
			record.node.Priority = definition.priority
			record.priority = definition.priority
		end
		local properties = definition.properties
		if
			record.properties and (record.properties == properties or sameRuleProperties(record.properties, properties))
		then
			return
		end
		trackSizeToken(record, properties)
		local transitions = transitionsFor(properties, TOKENS[stateOf(definition.selector)])
		local previous = record.transitions
		if
			previous ~= transitions
			and (previous ~= nil or next(transitions) ~= nil)
			and (previous == nil or not sameProperties(previous, transitions))
		then
			record.node:SetPropertyTransitions(transitions)
			record.transitions = transitions
		end
		record.node:SetProperties(properties)
		record.properties = properties
	end
	local function place(id: string)
		local initial = definitions[id]
		local node = createNode("StyleRule") :: StyleRule
		node.Name = initial.id
		node.Selector = initial.selector
		if initial.priority ~= 0 then
			node.Priority = initial.priority
		end
		local record: MountedRule = {
			node = node,
			priority = initial.priority,
		}
		mounted[id] = record
		local known = initialIds
		if known ~= nil and not known[id] and task then
			trackSizeToken(record, initial.properties)
			node:SetProperties(initial.properties)
			task.defer(function()
				if mounted[id] == record then
					apply(record, definitions[id] or initial)
				end
			end)
		else
			apply(record, initial)
		end
		node.Parent = sheet
	end
	local function sync(nextIds: { string })
		if next(mounted) ~= nil then
			local keep: { [string]: boolean } = {}
			for _, id in nextIds do
				keep[id] = true
			end
			for id, record in mounted do
				if not keep[id] then
					trackSizeToken(record, nil)
					mounted[id] = nil
					record.node:Destroy()
				end
			end
		end
		for _, id in nextIds do
			if mounted[id] == nil then
				place(id)
			end
		end
	end
	Compose.cleanup(function()
		for id, record in mounted do
			mounted[id] = nil
			record.node:Destroy()
		end
	end)
	local compiledTheme = Compose.formula(function(use: ComposeTypes.Use): {
		package: ThemeTypes.ReadOnlyThemePackage,
		rules: { NativeRule },
		tokens: { [string]: Color3? },
		sizes: { [string]: number },
	}
		local authored = read<<ThemeTypes.ReadOnlyThemePackage?>>(packageOrReadable, use)
		local base = authored or neutral
		local package = if read(distant, use) == true then forDistance(base, "ten-foot") else base
		local compiled = compiledRules(package, read<<string?>>(settings.theme, use))
		local rules = compiled.rules
		local hovering = read(settings.hover, use)
		if hovering == nil then
			hovering = read(hover, use)
		end
		return {
			package = package,
			rules = if hovering == false then withoutHover(rules) else rules,
			tokens = compiled.tokens,
			sizes = compiled.sizes,
		}
	end)
	local appliedSizesOnce = false
	Compose.watch(function(use: ComposeTypes.Use)
		local compiled = use(compiledTheme)
		local package, sizes = compiled.package, compiled.sizes
		local typography = package.metrics.controls.typography or neutral.metrics.controls.typography
		local textChoice = read(preferredTextSize, use)
		local textOffset = if textChoice ~= nil
			then (textRank(textChoice) - textRank(read(nativeTextSize, use))) * typography.preferredSizeStep
			else 0
		if appliedSizesOnce and sizes == currentSizes and textOffset == currentTextOffset then
			return
		end
		appliedSizesOnce = true
		currentSizes = sizes
		currentTextOffset = textOffset
		for token in if demandDriven then mountedSizeCounts else sizes do
			ensureSizeToken(token)
		end
	end)
	Compose.watch(function(use: ComposeTypes.Use)
		local authored = read<<ThemeTypes.ReadOnlyThemePackage?>>(packageOrReadable, use)
		if authored and not warmed[authored] then
			warmed[authored] = true
			local assets = authored.assets
			if assets ~= nil and next(assets) ~= nil then
				Inputs.preload(settings, assets)
			end
		end
		local compiled = use(compiledTheme)
		local package, current, colorTokens = compiled.package, compiled.rules, compiled.tokens
		local explicit = read<<(TweenInfo | false)?>>(settings.transition, use)
		local snapped = snaps(use)
		local cache = if support.sealed(package) then sharedTimings else timingMemo
		local memo = if explicit == nil then cache[package] else nil
		local timings: { [string]: TweenInfo }? = if memo then memo[snapped] else nil
		if timings == nil then
			local made: { [string]: TweenInfo } = {}
			for state, token in TOKENS do
				made[token] = timingFor(package, state, explicit, snapped)
			end
			timings = made
			if explicit == nil then
				local entry: Compile.TimingMemo = memo or {}
				entry[snapped] = made
				cache[package] = entry
			end
		end
		local resolved: { [string]: TweenInfo } = assert(timings)
		for token, timing in resolved do
			if not rawequal(written[token], timing) and written[token] ~= timing then
				written[token] = timing
				sheet:SetAttribute(token, timing)
			end
		end
		currentColorTokens = colorTokens
		local previousTokens = writtenTokens
		if demandDriven then
			if previousTokens == nil then
				for token in mountedColorCounts do
					ensureColorToken(token)
				end
			elseif previousTokens ~= colorTokens then
				for _, token in tokenChanges(previousTokens, colorTokens) do
					if mountedColorCounts[token] ~= nil then
						ensureColorToken(token)
					end
				end
			end
		else
			if previousTokens == nil then
				for token, value in colorTokens do
					sheet:SetAttribute(token, value)
				end
			elseif previousTokens ~= colorTokens then
				for _, token in tokenChanges(previousTokens, colorTokens) do
					sheet:SetAttribute(token, colorTokens[token])
				end
			end
		end
		writtenTokens = colorTokens
		local preference = preferenceFor(use)
		local arrived = use(arrivals)
		local plain = preference >= 1
		if plain and applied == current and arrived == appliedArrivals then
			return
		end
		local changes = if plain
				and applied ~= nil
				and arrived == appliedArrivals
			then changesBetween(applied, current)
			else nil
		if changes then
			for _, index in changes do
				local definition = current[index]
				local record = mounted[definition.id]
				if record then
					apply(record, definition)
				end
			end
			definitions = indexById(current)
			applied = current
			return
		end
		local previousIds = currentIds
		local nextIds: { string } = {}
		definitions = if plain then indexById(current) else {}
		for _, compiledDefinition in current do
			local definition = compiledDefinition
			if not plain then
				definition = withPreference(definition, preference)
				definitions[definition.id] = definition
			end
			if wanted(definition.selector) then
				table.insert(nextIds, definition.id)
				local record = mounted[definition.id]
				if record then
					apply(record, definition)
				end
			end
		end
		local structureChanged = #previousIds ~= #nextIds
		if not structureChanged then
			for index, id in nextIds do
				if previousIds[index] ~= id then
					structureChanged = true
					break
				end
			end
		end
		if demandDriven and initialIds == nil then
			local first: { [string]: boolean } = {}
			for _, id in nextIds do
				first[id] = true
			end
			initialIds = first
		end
		if structureChanged then
			currentIds = nextIds
			sync(nextIds)
		end
		applied = if plain then current else nil
		appliedArrivals = arrived
	end)
	local tokenConnections: { RBXScriptConnection } = {}
	for _, token in TOKENS do
		table.insert(
			tokenConnections,
			sheet:GetAttributeChangedSignal(token):Connect(function()
				local timing: unknown = written[token]
				if timing ~= nil and sheet:GetAttribute(token) ~= timing then
					sheet:SetAttribute(token, timing)
				end
			end)
		)
	end
	Compose.cleanup(function()
		for _, connection in tokenConnections do
			connection:Disconnect()
		end
		table.clear(tokenConnections)
	end)
	return sheet
end
