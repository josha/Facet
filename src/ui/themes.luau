--!strict
--!native
local ComposeTypes = require("../vendor/compose/src/core")
local resolveIcon = require("./theme_icons")
local ThemeTypes = require("./theme_types")
local Engine = require("./engine_types")
local themeDistance = require("./theme_distance")
local support = require("./theme_support")
local ruleKit = require("./theme_rule_kit")
local defineThemes = require("./theme_define")
local quickThemes = require("./theme_quick")
local ruleTools = require("./themes_rules_tools")
local baseRules = require("./themes_rules_base")
local controlRules = require("./themes_rules_controls")
local choiceRules = require("./themes_rules_choices")
local createStyleSheet = require("./theme_stylesheet")
local skin = require("./theme_skin")
export type ThemePackage = ThemeTypes.ThemePackage
export type ReadOnlyThemePackage = ThemeTypes.ReadOnlyThemePackage
export type ThemeDefinition = ThemeTypes.ThemeDefinition
export type ThemeOptions = ThemeTypes.ThemeOptions
export type SkinOptions = ThemeTypes.SkinOptions
export type Themes = ThemeTypes.Themes

type NativeRule = ruleKit.NativeRule

local copy = support.copy
local themes = {}
local SCHEMA = "facet-theme/2"
themes.TYPE_ROLES = table.freeze({ "caption", "label", "body", "heading", "title", "control", "strong", "numeral" })

local function rgb(r: number, g: number, b: number): ThemeTypes.RGB
	return { r = r / 255, g = g / 255, b = b / 255 }
end

local neutral: ThemeTypes.ThemePackage = {
	schema = SCHEMA,
	identity = { id = "facet-neutral", displayName = "Facet Neutral", version = "2.0.0", schemaVersion = SCHEMA },
	style = {
		defaultTheme = "Dark",
		themes = {
			{
				name = "Dark",
				colors = {
					surface = rgb(18, 20, 26),
					surfaceStrong = rgb(28, 31, 40),
					content = rgb(236, 239, 245),
					contentStrong = rgb(250, 251, 253),
					accent = rgb(44, 98, 210),
					onAccent = rgb(255, 255, 255),
					danger = rgb(176, 42, 42),
					onDanger = rgb(255, 255, 255),
					success = rgb(29, 122, 66),
					onSuccess = rgb(255, 255, 255),
					warning = rgb(212, 154, 28),
					onWarning = rgb(26, 20, 6),
				},
				extra = {
					control = rgb(41, 45, 58),
					controlHover = rgb(49, 54, 69),
					controlPressed = rgb(34, 37, 48),
					controlSelected = rgb(45, 58, 92),
					contentSecondary = rgb(158, 165, 182),
					hairline = rgb(255, 255, 255),
					hairlineOpacity = 0.92,
					disabledContentOpacity = 0.4,
					scrimOpacity = 0.45,
				},
			},
			{
				name = "Light",
				colors = {
					surface = rgb(242, 244, 248),
					surfaceStrong = rgb(255, 255, 255),
					content = rgb(28, 32, 41),
					contentStrong = rgb(12, 14, 20),
					accent = rgb(34, 82, 186),
					onAccent = rgb(255, 255, 255),
					danger = rgb(185, 28, 28),
					onDanger = rgb(255, 255, 255),
					success = rgb(21, 107, 58),
					onSuccess = rgb(255, 255, 255),
					warning = rgb(224, 166, 32),
					onWarning = rgb(28, 22, 6),
				},
				extra = {
					control = rgb(228, 231, 238),
					controlHover = rgb(219, 223, 233),
					controlPressed = rgb(206, 211, 224),
					controlSelected = rgb(205, 219, 245),
					contentSecondary = rgb(90, 98, 114),
					hairline = rgb(10, 12, 18),
					hairlineOpacity = 0.92,
					disabledContentOpacity = 0.4,
					scrimOpacity = 0.45,
				},
			},
		},
	},
	metrics = {
		typography = {},
		space = { xs = 4, s = 8, m = 16, l = 24, xl = 40, tight = 6, gutter = 8 },
		radii = { control = 8, panel = 12, pill = 999, tab = 999 },
		strokes = { hairline = 1 },
		targetSizes = { minimum = 44, inline = 24, thumb = 70, thumbLarge = 120 },
		controlSizes = {
			compact = { height = 36, paddingX = 8, iconSize = 16 },
			regular = { height = 44, paddingX = 12, iconSize = 20 },
			large = { height = 56, paddingX = 16, iconSize = 24 },
		},
		motion = {
			typewriter = { grapheme = 0.035, pause = 0 },
			fast = 0.12,
			normal = 0.2,
			press = 0.08,
			hover = 0.15,
			reducedFade = 0.15,
			revealFadeShare = 0.5,
			presentFadeIn = 0.6,
			presentFadeOut = 0.5,
			unfoldStart = 0.25,
			restLimit = 0.25,
			frameLimit = 0,
			popover = { enter = 0.15, exit = 0.1 },
			menu = { enter = 0.08, exit = 0.04 },
			dialog = { enter = 0.2, exit = 0.15 },
			reveal = { enter = 0.25, exit = 0.2 },
			sheet = { enter = 0.3, exit = 0.2 },
			toast = { enter = 0.2, exit = 0.2 },
			radial = { enter = 0.2, exit = 0.12, slot = 0.16 },
			durations = {
				cameraTravel = 0.3,
				cameraInertia = 0.22,
				pressLift = 0.1,
				zoom = 0.22,
				zoomPresent = 0.3,
				tabChrome = 0.3,
				travel = 0.3,
				travelFade = 0.16,
				travelStagger = 0.045,
				sequence = 0.3,
				countUp = 0.3,
				shake = 0.3,
				tabFade = 0.2,
				pageTurn = 0.65,
				popoverSheetExit = 0.2,
				rowDeparture = 0.24,
				rowArrival = 0.24,
				cardFade = 0.15,
				regionPop = 0.15,
				fieldReject = 0.24,
				buttonPop = 0.45,
				scrollReveal = 0.25,
				focusPulse = 1,
				busyLoop = 1,
				progressLoop = 1,
				spinnerLoop = 1.4,
				glide = 0.22,
				trailDelay = 0.3,
				trailSettle = 0.35,
			},
			springs = {
				camera = { period = 0.3, damping = 1 },
				snappy = { period = 0.2, damping = 1 },
				quick = { period = 0.18, damping = 1 },
				travel = { period = 0.18, damping = 1 },
				control = { period = 0.25, damping = 1 },
				move = { period = 0.3, damping = 1 },
				sheet = { period = 0.4, damping = 1 },
				flick = { period = 0.3, damping = 0.8 },
			},
			materialize = {
				anchored = 0.9,
				menu = 0.96,
				modal = 0.94,
				branch = 0.3,
				lift = 1.04,
				radialSpread = 0.2,
				popOvershoot = 0.25,
				popDecay = 3,
				shakeCycles = 3,
				zoom = 0.92,
			},
			scales = { travelLift = 1.08 },
			distances = { menuSlide = 32, parallax = 0.3, dim = 0.1, travelArc = 48, shakeAngle = 6, rowArrival = 12 },
			easing = {
				present = "outCubic",
				fade = "outQuad",
				trail = "linear",
				zoom = "outCubic",
				zoomFade = "outCubic",
				zoomScale = "outSine",
				travel = "outCubic",
				sequence = "outCubic",
				countUp = "outCubic",
				shake = "linear",
			},
			styles = { paint = "Quad", scroll = "Quad", page = "Cubic", fling = "Quint", pulse = "Sine" },
			fling = { friction = 3, maxSpeed = 4000, projection = 0.08, bounceSpeed = 800 },
		},
		iconSizes = { small = 16, medium = 20, large = 24 },
		controls = {
			navigationBack = { swipeEdge = 24 },
			button = { captionStroke = 1.5, captionStrokeOpacity = 0.7 },
			tabBottomTrack = { height = 64, sideInset = 16, bottomInset = 12, radius = 20, contentGap = 8 },
			tabRailTrack = { sideInset = 8, topInset = 8, bottomInset = 8, radius = 16 },
			tabMark = { width = 20, height = 4, gap = 4, radius = 2 },
			tabRailSelection = { insetX = 8, insetY = 4, radius = 8 },
			zoom = { stepRatio = 1.25, panSpeed = 480, panStep = 48, doubleTapSeconds = 0.35, doubleTapDistance = 12 },
			progress = {
				trackHeight = 6,
				minTrackWidth = 64,
				circularSize = 32,
				circularThickness = 3,
				spinnerDotSize = 4,
			},
			alert = { maxWidth = 560 },
			popup = { panelWidth = 360 },
			typography = { preferredSizeStep = 2, minimumSize = 16 },
			dialog = { wideWidth = 800 },
			snackbar = { maxWidth = 480 },
			radial = { narrow = 48, regular = 64, wide = 88 },
		},
	},
	chrome = {},
	assets = {},
	icons = {},
	rules = {},
}
local typographySizes: { [string]: number } =
	{ caption = 16, label = 17, body = 18, heading = 22, title = 26, control = 18, strong = 18, numeral = 20 }
for role, size in typographySizes do
	neutral.metrics.typography[role] = {
		size = size,
		font = {
			family = "BuilderSans",
			weight = if role == "heading"
					or role == "title"
					or role == "numeral"
				then "Bold"
				elseif role == "strong" then "SemiBold"
				else "Regular",
			style = "Normal",
		},
		lineHeight = 1.2,
	}
end

local function freezeAll(value: unknown)
	if typeof(value) == "table" and not table.isfrozen(value) then
		for key, child in value :: { [unknown]: unknown } do
			freezeAll(key)
			freezeAll(child)
		end
		table.freeze(value)
	end
end
freezeAll(neutral)

local function neutralPackage(): ThemeTypes.ThemePackage
	return copy(neutral)
end

local display = themeDistance.create(neutral)
local definitions = defineThemes(neutral, SCHEMA, themes.TYPE_ROLES)

local function color(types: Engine.RobloxTypes, value: ThemeTypes.RGB | Color3?): Color3?
	if typeof(value) == "table" and value.r ~= nil then
		return types.Color3.new(value.r, value.g, value.b)
	end
	assert(value == nil or typeof(value) == "Color3")
	return value
end
local function mixed(types: Engine.RobloxTypes, from: ThemeTypes.RGB, to: ThemeTypes.RGB, amount: number): Color3
	return types.Color3.new(
		from.r + (to.r - from.r) * amount,
		from.g + (to.g - from.g) * amount,
		from.b + (to.b - from.b) * amount
	)
end

local function tinted(types: Engine.RobloxTypes, from: Color3, to: Color3, amount: number): Color3
	return types.Color3.new(
		from.R + (to.R - from.R) * amount,
		from.G + (to.G - from.G) * amount,
		from.B + (to.B - from.B) * amount
	)
end
local paint: ruleTools.Paint = {
	color = color,
	white = function(types: Engine.RobloxTypes): Color3
		return types.Color3.new(1, 1, 1)
	end,
	black = function(types: Engine.RobloxTypes): Color3
		return types.Color3.new(0, 0, 0)
	end,
	solid = function(types: Engine.RobloxTypes, r: number, g: number, b: number): Color3
		return types.Color3.new(r, g, b)
	end,
	mixed = mixed,
	tinted = tinted,
}

local FADES = table.freeze({
	faint = 0.2,
	light = 0.3,
	shadow = 0.35,
	soft = 0.4,
	half = 0.5,
	muted = 0.6,
	chosenPress = 0.62,
	dim = 0.7,
	chosenHover = 0.72,
	track = 0.75,
	wash = 0.8,
	chosen = 0.82,
})
local LINES = table.freeze({ thin = 1, mark = 1.5, heavy = 2 })

local function rulesFor(
	package: ThemeTypes.ReadOnlyThemePackage,
	selected: string?,
	types: Engine.RobloxTypes
): { NativeRule }
	local build = ruleTools.open(package, selected, types, neutral, paint, themes.TYPE_ROLES, FADES, LINES)
	local base = baseRules(build)
	choiceRules(build, base, controlRules(build, base))
	return build.kit.finish()
end

type PaletteTokens = typeof(require("./themes_palette"))
local loadedPalette: PaletteTokens? = nil

local function paletteTokens(): PaletteTokens
	if loadedPalette ~= nil then
		return loadedPalette
	end
	local loaded = require("./themes_palette")
	loadedPalette = loaded
	return loaded
end

local function declaredRole(
	palette: ThemeTypes.Palette,
	base: ThemeTypes.Palette,
	name: string
): (ThemeTypes.RGB | Color3)?
	local paletteColors, paletteExtra = palette.colors, palette.extra
	local baseColors, baseExtra = base.colors, base.extra
	return (
		(if paletteColors then paletteColors[name] else nil)
		or (if baseColors then baseColors[name] else nil)
		or (if paletteExtra then paletteExtra[name] else nil)
		or (if baseExtra then baseExtra[name] else nil)
	) :: (ThemeTypes.RGB | Color3)?
end

local function paletteOnlyTokens(
	package: ThemeTypes.ReadOnlyThemePackage,
	selected: string?,
	types: Engine.RobloxTypes,
	previousPackage: ThemeTypes.ReadOnlyThemePackage,
	previousSelected: string?,
	previousTokens: { [string]: Color3? }
): ({ [string]: Color3? }?, { string }?)
	return paletteTokens()(
		declaredRole,
		paint,
		neutral,
		package,
		selected,
		types,
		previousPackage,
		previousSelected,
		previousTokens
	)
end

local bound: { [typeof(ComposeTypes)]: ThemeTypes.Themes } = {}
setmetatable(bound, { __mode = "ks" })

return function(Compose: typeof(ComposeTypes)): ThemeTypes.Themes
	local cached = bound[Compose]
	if cached then
		return cached
	end
	local function define(
		definition: ThemeTypes.ThemeDefinition | ThemeTypes.ThemePackage
	): (ThemeTypes.ThemePackage?, ThemeTypes.ThemeReport)
		return definitions.define(definition, (Compose.easing :: unknown) :: { read [string]: unknown })
	end
	local surface: ThemeTypes.Themes = {
		SCHEMA = SCHEMA,
		TYPE_ROLES = themes.TYPE_ROLES,
		REQUIRED_TYPE_ROLES = themes.TYPE_ROLES,
		neutralPackage = neutralPackage,
		forDistance = display.forDistance,
		forResolution = display.forResolution,
		define = define,
		quick = quickThemes(neutral, define),
		checkCoverage = definitions.checkCoverage,
		resolveIcon = resolveIcon,
		createStyleSheet = function(
			runtime: ComposeTypes.Runtime,
			packageOrReadable: Engine.Input<ThemeTypes.ReadOnlyThemePackage>?,
			options: ThemeTypes.ThemeOptions?
		): StyleSheet
			return createStyleSheet(
				neutral,
				rulesFor,
				display.forDistance,
				Compose,
				runtime,
				packageOrReadable,
				options,
				paletteOnlyTokens
			)
		end,
		skin = function(
			runtime: ComposeTypes.Runtime,
			packageOrReadable: Engine.Input<ThemeTypes.ReadOnlyThemePackage>?,
			slot: string,
			options: ThemeTypes.SkinOptions?
		): Frame
			return skin(neutral, paint, Compose, runtime, packageOrReadable, slot, options)
		end,
	}
	bound[Compose] = surface
	return surface
end
