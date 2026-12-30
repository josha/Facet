--!strict
local Types = require("./types")
local Content = require("./content_types")
local ContentProps = require("./content_props")
local ThemeTypes = require("./theme_types")
local themeSupport = require("./theme_support")

local ACTION_KEYS: { [string]: boolean } = { label = true, icon = true, onActivate = true, enabled = true, busy = true }
local MENU_KEYS: { [string]: boolean } = { items = true, label = true }
local BADGE_KEYS: { [string]: boolean } = { label = true, status = true, icon = true, name = true }
local CORNER_KEYS: { [string]: boolean } = { leading = true, trailing = true }

export type Facts = {
	media: boolean,
	row: boolean,
	ratio: number,
	plate: string?,
	slot: string?,
}

local function nonempty(value: unknown): boolean
	return type(value) == "string" and string.find(value, "%S") ~= nil
end
local function text(value: unknown): boolean
	return type(value) == "string"
end
local function fields(value: unknown, known: { [string]: boolean }, name: string)
	assert(type(value) == "table", `Facet UI.Card: {name} must be a table`)
	for key in value do
		assert(type(key) == "string" and known[key], `Facet UI.Card: {name} has the unknown field '{tostring(key)}'`)
	end
end

local function validate(ctx: Types.Context, spec: ContentProps.CardSpec): Facts
	local read = ctx.read
	assert(
		spec.artwork == nil or type(spec.artwork) == "function",
		"Facet UI.Card: artwork must be a function that returns a GuiObject"
	)
	assert(spec.image == nil or nonempty(read(spec.image)), "Facet UI.Card: image must be a nonempty image string")
	assert(
		spec.glyph == nil or (nonempty(spec.glyph) and string.match(spec.glyph, "^rbx") == nil),
		"Facet UI.Card: glyph must be an icon name or an emoji; give an image asset to image"
	)
	local media = spec.image ~= nil or spec.artwork ~= nil or spec.glyph ~= nil
	assert(
		spec.layout == nil or spec.layout == "stack" or spec.layout == "row",
		"Facet UI.Card: layout must be stack or row"
	)
	local row = spec.layout == "row" and media
	local plate: string? = nil
	if spec.plate ~= nil then
		local problem =
			themeSupport.plateProblem(ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme), spec.plate)
		if problem == nil then
			plate = spec.plate
		elseif not ctx.recover(`Facet UI.Card: {problem}; this Card uses the panel finish`) then
			error(`Facet UI.Card: {problem}`, 0)
		end
	end
	local slot: string? = nil
	if plate then
		local package = ctx.read<<ThemeTypes.ReadOnlyThemePackage?>>(ctx.config.theme)
		local layer = if package then themeSupport.chromeLayer(package.chrome, themeSupport.PLATE .. plate) else nil
		if layer == nil or layer.kind == nil or layer.kind == "native" then
			slot = themeSupport.PLATE .. plate
		end
	end
	assert(nonempty(read(spec.title)), "Facet UI.Card: title is required: a nonempty string")
	assert(spec.caption == nil or text(read(spec.caption)), "Facet UI.Card: caption must be a string")
	local ratio = spec.imageAspectRatio
		or (if spec.glyph and spec.image == nil and spec.artwork == nil then 4 / 3 else 16 / 9)
	assert(
		type(ratio) == "number" and ratio > 0 and ratio < math.huge,
		"Facet UI.Card: imageAspectRatio must be a positive finite number"
	)
	assert(
		spec.imageFraming == nil or spec.imageFraming == "fit" or spec.imageFraming == "crop",
		"Facet UI.Card: imageFraming must be fit or crop"
	)
	assert(
		spec.ringTarget == nil or spec.ringTarget == "card" or spec.ringTarget == "media",
		"Facet UI.Card: ringTarget must be card or media"
	)
	local reveal = spec.reveal or "automatic"
	assert(reveal == "automatic" or reveal == "always", "Facet UI.Card: reveal must be automatic or always")
	assert(
		spec.onActivate == nil or type(spec.onActivate) == "function",
		"Facet UI.Card: onActivate must be a function"
	)
	assert(
		spec.browseTarget == nil or type(spec.browseTarget) == "function",
		"Facet UI.Card: browseTarget must be a function that returns the browse stop"
	)
	local primary = spec.primaryAction
	if primary ~= nil then
		fields(primary, ACTION_KEYS, "primaryAction")
		assert(nonempty(read(primary.label)), "Facet UI.Card: primaryAction.label must be a nonempty string")
		assert(type(primary.onActivate) == "function", "Facet UI.Card: primaryAction.onActivate is required")
	end
	local menu: Content.CardMenu? = spec.menu
	if menu ~= nil then
		fields(menu, MENU_KEYS, "menu")
		assert(menu.items ~= nil, "Facet UI.Card: menu.items is required")
	end
	local badges = spec.badges
	if badges ~= nil then
		fields(badges, CORNER_KEYS, "badges")
		assert(media, "Facet UI.Card: badges need image, artwork or glyph")
		local function checkBadge(corner: string, badge: Content.CardBadge?)
			if badge == nil then
				return
			end
			fields(badge, BADGE_KEYS, `badges.{corner}`)
			assert(
				badge.label ~= nil or (badge.icon ~= nil and nonempty(badge.name)),
				`Facet UI.Card: badges.{corner} needs a label, or an icon and a name`
			)
		end
		checkBadge("leading", badges.leading)
		checkBadge("trailing", badges.trailing)
	end
	return { media = media, row = row, ratio = ratio, plate = plate, slot = slot }
end

return { validate = validate, nonempty = nonempty, text = text }
