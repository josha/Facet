--!strict
local ComposeTypes = require("../vendor/compose/src/core")
local Shared = require("./types")
local Theme = require("./theme_types")

local pathKeys: { [string]: { string } } = {}

local near: Theme.Metrics? = nil
local far: Theme.Metrics? = nil
local preferredRanks: { [unknown]: number } = { Medium = 0, Large = 1, Larger = 2, Largest = 3 }

local function rank(item: unknown): number
	local name = if typeof(item) == "EnumItem" then item.Name else item
	return preferredRanks[name] or 0
end

export type Metrics = {
	metricAt: (unknown, string) -> number?,
	setDistance: ((ComposeTypes.Use?) -> boolean) -> (),
}

return function(ctx: Shared.Context, config: Shared.Config, themes: Theme.Themes): Metrics
	local Compose, types = ctx.Compose, ctx.types
	local easings = (Compose.easing :: unknown) :: { read [string]: ((number) -> number)? }
	local environment = config.environment
	local reactive = config.guiService ~= nil
		or config.userInputService ~= nil
		or Compose.isValue(config.theme)
		or type(config.theme) == "function"
	local environmentValues: unknown = environment
	if type(environmentValues) == "table" then
		for _, value in environmentValues do
			reactive = reactive or Compose.isValue(value) or type(value) == "function"
		end
	end
	local function valueAt(value: unknown, path: string): unknown
		local keys = pathKeys[path]
		if keys == nil then
			local split = string.split(path, ".")
			pathKeys[path] = split
			keys = split
		end
		for _, key in assert(keys) do
			if type(value) ~= "table" then
				return nil
			end
			value = (value :: { [string]: unknown })[key]
		end
		return value
	end
	local function metricAt(value: unknown, path: string): number?
		local found = valueAt(value, path)
		return if type(found) == "number" and found == found and math.abs(found) ~= math.huge then found else nil
	end
	local distance: (ComposeTypes.Use?) -> boolean = function()
		return false
	end
	function ctx.neutralMetrics(use: ComposeTypes.Use?): Theme.Metrics
		if distance(use) then
			if far == nil then
				far = themes.forDistance(themes.neutralPackage(), "ten-foot").metrics
			end
			return assert(far)
		end
		if near == nil then
			near = themes.neutralPackage().metrics
		end
		return assert(near)
	end
	local function metric(path: string, use: ComposeTypes.Use?, authored: boolean?): number
		local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
		local value = assert(
			metricAt(if package then package.metrics else nil, path) or metricAt(ctx.neutralMetrics(use), path),
			`Facet numeric metric {path} is missing`
		)
		if authored ~= true and environment and string.match(path, "^typography%.[^.]+%.size$") then
			local chosen = ctx.read(environment.preferredTextSize, use)
			if chosen ~= nil then
				local native = if config.guiService then config.guiService.PreferredTextSize else nil
				return math.max(
					1,
					value + (rank(chosen) - rank(native)) * ctx.metric("controls.typography.preferredSizeStep", use)
				)
			end
		end
		return value
	end
	ctx.runtime:watch(function()
		local owner = assert(Compose.currentOwner())
		local values: { [string]: ComposeTypes.ReadOnlyValue<number> } = {}
		local constants: { [string]: number } = {}
		function ctx.metric(path: string, use: ComposeTypes.Use?, authored: boolean?): number
			local key = if authored then path .. ":authored" else path
			if not reactive then
				local known = constants[key]
				if known == nil then
					known = metric(path, nil, authored)
					constants[key] = known
				end
				return assert(known)
			end
			local value = values[key]
			if use == nil then
				return if value then value:peek() else metric(path, nil, authored)
			end
			if value == nil then
				value = Compose.withOwner(owner, function()
					return Compose.formula(function(read: ComposeTypes.Use): number
						return metric(path, read, authored)
					end)
				end)
				values[key] = value
			end
			return use(value)
		end
	end)
	function ctx.phrase(
		key: string,
		source: string,
		args: { [string]: string | number },
		use: ComposeTypes.Use?
	): string
		local translator = ctx.read<<Translator?>>(config.translator, use)
		if translator then
			local ok, text = pcall(translator.FormatByKey, translator, key, args)
			if ok and type(text) == "string" and text ~= "" then
				return text
			end
		end
		return (
			string.gsub(source, "{(%w+)}", function(name: string): string
				local value = args[name]
				return if value == nil then `\{{name}\}` else tostring(value)
			end)
		)
	end
	local function motionName(path: string, use: ComposeTypes.Use?): string
		local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
		local found = valueAt(if package then package.metrics else nil, path)
		if type(found) ~= "string" then
			found = valueAt(ctx.neutralMetrics(use), path)
		end
		local name = assert(if type(found) == "string" then found else nil, `Facet motion name {path} is missing`)
		return name
	end
	function ctx.motionTiming(role: string, use: ComposeTypes.Use?): { enter: number, exit: number }
		return { enter = ctx.metric(`motion.{role}.enter`, use), exit = ctx.metric(`motion.{role}.exit`, use) }
	end
	function ctx.motionSpring(role: string, use: ComposeTypes.Use?): { period: number, damping: number }
		return {
			period = ctx.metric(`motion.springs.{role}.period`, use),
			damping = ctx.metric(`motion.springs.{role}.damping`, use),
		}
	end
	type Ease = { package: Theme.ReadOnlyThemePackage?, neutral: Theme.Metrics?, ease: (number) -> number }
	local eases: { [string]: Ease } = {}
	function ctx.motionEase(role: string, use: ComposeTypes.Use?): (number) -> number
		local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
		local known = eases[role]
		if
			known
			and known.package == package
			and (known.neutral == nil or known.neutral == ctx.neutralMetrics(use))
		then
			return known.ease
		end
		local path = `motion.easing.{role}`
		local found = valueAt(if package then package.metrics else nil, path)
		local neutral: Theme.Metrics? = nil
		if type(found) ~= "string" then
			neutral = ctx.neutralMetrics(use)
			found = valueAt(neutral, path)
		end
		local name = assert(if type(found) == "string" then found else nil, `Facet motion name {path} is missing`)
		local ease = assert(easings[name], `Facet motion easing {name} is not a Compose easing`)
		eases[role] = { package = package, neutral = neutral, ease = ease }
		return ease
	end
	function ctx.motionStyle(role: string, use: ComposeTypes.Use?): Enum.EasingStyle
		local name = motionName(`motion.styles.{role}`, use)
		local style = assert(types.Enum.EasingStyle:FromName(name), `Facet motion style {name} is not an EasingStyle`)
		return style
	end
	local rungPaths: { [string]: { [string]: string } } = {}
	local function rungPath(rung: string, field: string): string
		local fields = rungPaths[rung]
		if fields == nil then
			fields = {}
			rungPaths[rung] = fields
		end
		local path = fields[field]
		if path == nil then
			path = `controlSizes.{rung}.{field}`
			fields[field] = path
		end
		return path
	end
	function ctx.controlSize(
		source: Shared.Input<Shared.ControlSize?>?,
		field: "height" | "paddingX" | "iconSize",
		use: ComposeTypes.Use?
	): number
		local requested = ctx.read<<Shared.ControlSize?>>(source, use)
		local rung = if requested == nil then "regular" else requested
		assert(
			rung == "xsmall" or rung == "compact" or rung == "regular" or rung == "large",
			"Facet controlSize must be xsmall, compact, regular or large"
		)
		if rung == "xsmall" then
			local package = ctx.read<<Theme.ReadOnlyThemePackage?>>(config.theme, use)
			local authored = metricAt(if package then package.metrics else nil, rungPath("xsmall", field))
			if authored then
				return authored
			end
			local compact = ctx.metric(rungPath("compact", field), use)
			return math.max(0, 2 * compact - ctx.metric(rungPath("regular", field), use))
		end
		return ctx.metric(rungPath(rung, field), use)
	end
	return {
		metricAt = metricAt,
		setDistance = function(reader: (ComposeTypes.Use?) -> boolean)
			distance = reader
		end,
	}
end
