--!strict
--!native
local ThemeTypes = require("./theme_types")
local support = require("./theme_support")
local Tools = require("./themes_rules_tools")

local contrast = support.contrast
local reads = Tools.reads

local AVATAR_BACKGROUNDS: { [string]: string } = {
	surface = "content",
	surfaceStrong = "content",
	control = "content",
	contentStrong = "surface",
	accent = "onAccent",
	success = "onSuccess",
	warning = "onWarning",
	danger = "onDanger",
}
table.freeze(AVATAR_BACKGROUNDS)

return function(build: Tools.Build, base: Tools.Base): Tools.Controls
	local package, types, fades, lines, chrome, px =
		build.package, build.types, build.fades, build.lines, build.chrome, build.px
	local pad, inkContents, stateFills = build.pad, build.inkContents, build.stateFills
	local extra, source, c, rule, resolved =
		build.kit.extra, build.kit.source, build.kit.c, build.kit.rule, build.kit.resolved
	local color, solid, white, mixed, tinted =
		build.paint.color, build.paint.solid, build.paint.white, build.paint.mixed, build.paint.tinted
	local washes, textTones = base.washes, base.textTones
	local statusRoles: { [string]: string } = {
		neutral = "contentSecondary",
		info = "accent",
		success = "success",
		warning = "warning",
		error = "danger",
		accent = "accent",
		voice = "voice",
		contrast = "contentStrong",
	}
	local function partnerOf(status: string): string
		return if status == "neutral"
			then "surface"
			elseif status == "error" then "onDanger"
			elseif status == "info" or status == "accent" then "onAccent"
			elseif status == "warning" or status == "voice" then "onWarning"
			elseif status == "contrast" then "surface"
			else "onSuccess"
	end
	for status, role in statusRoles do
		local partner = partnerOf(status)
		rule(".facet-status-" .. status, { BackgroundColor3 = c(role), TextColor3 = c(partner) })
		rule(".facet-status-" .. status .. " > .facet-status-ring", { Color = c(role) })
		rule(".facet-icon-" .. status, { ImageColor3 = c(role), BackgroundTransparency = 1 })
		rule(".facet-status-" .. status .. " > .facet-text", { TextColor3 = c(partner) })
		rule(".facet-status-" .. status .. " > .facet-icon", { ImageColor3 = c(partner) })
	end
	rule(".facet-status-surface", { BackgroundTransparency = 0 })
	rule(".facet-status-surface >> .facet-track", { BackgroundTransparency = fades.dim })
	for status in statusRoles do
		local partner = c(partnerOf(status))
		local surface = ".facet-status-surface.facet-status-" .. status
		rule(`{surface} >> .facet-text, {surface} >> .facet-icon`, { TextColor3 = partner, ImageColor3 = partner })
		rule(`{surface} >> .facet-fill, {surface} >> .facet-track`, { BackgroundColor3 = partner })
	end
	rule(".facet-badge-on-media::UIStroke", { Thickness = lines.thin, Transparency = fades.half })
	for status in statusRoles do
		rule(".facet-badge-on-media.facet-status-" .. status .. "::UIStroke", { Color = c(partnerOf(status)) })
	end
	rule(".facet-status-hollow", { BackgroundTransparency = 1 })
	rule(".facet-badge-utility", { BackgroundTransparency = 1, TextColor3 = c("contentSecondary") })
	rule(".facet-badge-utility > .facet-text", { TextColor3 = c("contentSecondary") })
	rule(".facet-badge-utility > .facet-icon", { ImageColor3 = c("contentSecondary") })
	rule(".facet-badge-status", { BackgroundColor3 = c("control"), TextColor3 = c("content") })
	rule(".facet-badge-status > .facet-text", { TextColor3 = c("content") })
	rule(".facet-badge-status > .facet-icon", { ImageColor3 = c("content") })
	rule(".facet-badge-status::UIPadding", { PaddingLeft = px(20) })
	rule(".facet-cutout", { Color = c("surface") })
	local gradients: { [string]: ThemeTypes.Gradient } = extra.chromeGradient or {}
	for role, gradient in gradients do
		local stops: { ColorSequenceKeypoint }, alpha: { NumberSequenceKeypoint } = {}, {}
		for _, stop in gradient.stops do
			table.insert(stops, types.ColorSequenceKeypoint.new(stop.t, solid(types, stop.r, stop.g, stop.b)))
		end
		local alphaStops: { { t: number, v: number } } = gradient.alpha or {}
		for _, stop in alphaStops do
			table.insert(alpha, types.NumberSequenceKeypoint.new(stop.t, stop.v))
		end
		local washed = washes[role]
		if washed then
			local base = washed.base
			local function share(value: Color3): Color3
				local function part(channel: number, whole: number): number
					return if whole > 0 then math.min(1, channel / whole) else 1
				end
				return solid(types, part(value.R, base.R), part(value.G, base.G), part(value.B, base.B))
			end
			rule(".facet-" .. role .. "::UIGradient", {
				Color = types.ColorSequence.new(share(washed.top), share(washed.fill)),
				Transparency = types.NumberSequence.new(0),
				Rotation = gradient.rotation or 90,
			})
		elseif #stops >= 2 then
			local properties: ThemeTypes.RuleProperties =
				{ Color = types.ColorSequence.new(stops), Rotation = gradient.rotation or 90 }
			if #alpha >= 2 then
				properties.Transparency = types.NumberSequence.new(alpha)
			end
			rule(".facet-" .. role .. "::UIGradient", properties)
		end
		if washed or #stops >= 2 then
			rule(".facet-status-surface.facet-" .. role .. "::UIGradient", {
				Color = types.ColorSequence.new(white(types)),
				Transparency = types.NumberSequence.new(0),
			})
		end
	end

	rule(".facet-shortcut-hint", {
		BackgroundColor3 = c("surfaceStrong"),
		TextColor3 = c("contentStrong"),
		TextSize = package.metrics.typography.caption.size,
	})
	rule(".facet-shortcut-glyph", { ImageColor3 = c("contentStrong") })
	rule(".facet-shortcut-hint::UICorner", { CornerRadius = px(math.min(6, package.metrics.radii.control)) })
	local families: { [string]: { [string]: number } } = package.metrics.controls or {}
	local hintFamily: { [string]: number } = families.shortcutHint or {}
	local capStroke = hintFamily.capStroke or package.metrics.strokes.hairline or 1
	if capStroke > 0 then
		rule(".facet-shortcut-hint::UIStroke", {
			Color = c("hairline"),
			Transparency = extra.hairlineOpacity or 0.92,
			Thickness = capStroke,
			ApplyStrokeMode = types.Enum.ApplyStrokeMode.Border,
		})
	end
	pad(".facet-shortcut-hint::UIPadding", 8, 8)
	pad(".facet-shortcut-hint.facet-shortcut-hint-bare::UIPadding", 0, 0)
	rule(".facet-shortcut-hint.facet-shortcut-hint-bare::UIStroke", { Transparency = 1 })
	rule(".facet-toggle-row", { BackgroundTransparency = 1 })
	rule(".facet-toggle-row:Hover", { BackgroundTransparency = 1 })
	rule(".facet-toggle-row:Press", { BackgroundTransparency = 1 })
	rule(".facet-toggle-row.facet-selected", { TextColor3 = c("content") })
	rule(".facet-toggle-row.facet-selected >> .facet-text", { TextColor3 = c("content") })
	rule(".facet-toggle-row.facet-selected >> .facet-type-caption", { TextColor3 = c("contentSecondary") })
	rule(".facet-toggle-row.facet-selected >> .facet-validation", { TextColor3 = c("danger") })
	for _, tone in textTones do
		rule(".facet-toggle-row.facet-selected >> " .. tone[1], { TextColor3 = c(tone[2]) })
	end
	rule(".facet-toggle-row.facet-selected >> .facet-icon", { ImageColor3 = c("content") })
	rule(".facet-toggle-plain", { BackgroundTransparency = 1 })
	rule(".facet-toggle-indicator", { BackgroundColor3 = c("control"), BackgroundTransparency = 0 })
	rule(".facet-toggle-on", { BackgroundColor3 = c("selection") })
	local knob, offTrack, loudKnob =
		assert(resolved("onSelection")), assert(resolved("control")), assert(resolved("content"))
	local offKnob = if reads(knob, offTrack, loudKnob, 3) then c("onSelection") else c("content")
	rule(".facet-toggle-switch >> .facet-toggle-mark", { BackgroundColor3 = offKnob })
	rule(".facet-toggle-checkbox >> .facet-toggle-mark", { BackgroundColor3 = c("onSelection") })
	rule(".facet-toggle-on >> .facet-toggle-mark", { BackgroundColor3 = c("onSelection") })
	rule(".facet-toggle-check", { ImageColor3 = c("onSelection") })
	rule(
		".facet-toggle-checkbox::UIStroke",
		{ Color = c("contentSecondary"), Thickness = lines.mark, Transparency = fades.faint }
	)
	local trackOutline = if contrast(offTrack, assert(resolved("surface"))) < 1.5
		then c("contentSecondary")
		else c("control")
	rule(".facet-toggle-switch::UIStroke", { Color = trackOutline, Thickness = lines.thin, Transparency = fades.faint })
	rule(".facet-toggle-switch.facet-toggle-on::UIStroke", { Color = c("selection") })
	local dimmed = extra.disabledContentOpacity or 0.4
	rule(".facet-disabled >> .facet-toggle-indicator", { BackgroundTransparency = dimmed })
	rule(".facet-disabled >> .facet-toggle-mark", { BackgroundTransparency = dimmed })
	rule(".facet-disabled >> .facet-toggle-check", { ImageTransparency = dimmed })
	rule(".facet-disabled >> .facet-toggle-checkbox::UIStroke", { Transparency = math.max(0.2, dimmed) })
	rule(".facet-disabled >> .facet-toggle-switch::UIStroke", { Transparency = math.max(0.2, dimmed) })
	rule(".facet-tooltip", { BackgroundColor3 = c("surfaceStrong"), BackgroundTransparency = 0, BorderSizePixel = 0 })
	rule(".facet-tooltip::UICorner", { CornerRadius = px(math.min(6, package.metrics.radii.control)) })
	rule(".facet-tooltip::UIStroke", { Color = c("hairline"), Transparency = fades.soft, Thickness = lines.thin })
	rule(".facet-appearance-utility", { BackgroundTransparency = 1 })
	stateFills(".facet-appearance-utility")
	local function tintInk(opacity: number)
		local accent = assert(resolved("accent"))
		for _, role in { "surface", "surfaceStrong" } do
			local surface = resolved(role)
			if surface and contrast(accent, tinted(types, surface, accent, opacity)) < 4.5 then
				return c("content")
			end
		end
		return c("accent")
	end
	local softInk = tintInk(0.2)
	rule(
		".facet-appearance-soft",
		{ BackgroundColor3 = c("accent"), BackgroundTransparency = fades.wash, TextColor3 = softInk }
	)
	rule(".facet-appearance-soft:Hover", { BackgroundColor3 = c("accent"), BackgroundTransparency = fades.dim })
	rule(".facet-appearance-soft:Press", { BackgroundColor3 = c("accent"), BackgroundTransparency = fades.muted })
	rule(".facet-appearance-soft >> .facet-button-caption", { TextColor3 = softInk })
	rule(".facet-appearance-soft >> .facet-icon", { ImageColor3 = softInk })
	rule(
		".facet-appearance-soft.facet-selected",
		{ BackgroundColor3 = c("accent"), BackgroundTransparency = 0, TextColor3 = c("onAccent") }
	)
	rule(".facet-appearance-soft.facet-selected >> .facet-button-caption", { TextColor3 = c("onAccent") })
	rule(".facet-appearance-soft.facet-selected >> .facet-icon", { ImageColor3 = c("onAccent") })
	local linkInk = if contrast(assert(resolved("accent")), assert(resolved("surface"))) >= 4.5
		then c("accent")
		else c("content")
	rule(".facet-appearance-link", { BackgroundTransparency = 1, TextColor3 = linkInk })
	rule(".facet-appearance-link:Hover", { BackgroundTransparency = 1, TextColor3 = linkInk })
	rule(".facet-appearance-link:Press", { BackgroundTransparency = 1, TextTransparency = fades.light })
	rule(".facet-appearance-link >> .facet-button-caption", { TextColor3 = linkInk })
	rule(".facet-appearance-link >> .facet-icon", { ImageColor3 = linkInk })
	rule(".facet-appearance-link:Press >> .facet-button-caption", { TextTransparency = fades.light })
	rule(".facet-appearance-link:Press >> .facet-text", { TextTransparency = fades.light })
	rule(".facet-appearance-link:Press >> .facet-icon", { ImageTransparency = fades.light })
	pad(".facet-appearance-link::UIPadding", 0, 0)
	pad(".facet-appearance-bare::UIPadding", 0, 0, 0, 0)
	local inverse, onInverse = source("inverseSurface"), source("onInverse")
	rule(
		".facet-appearance-inverse",
		{ BackgroundColor3 = c("inverseSurface"), BackgroundTransparency = 0, TextColor3 = c("onInverse") }
	)
	if inverse and onInverse then
		for _, state in { { suffix = ":Hover", amount = 0.12 }, { suffix = ":Press", amount = 0.2 } } do
			rule(".facet-appearance-inverse" .. state.suffix, {
				BackgroundColor3 = mixed(types, inverse, onInverse, state.amount),
				TextColor3 = c("onInverse"),
			})
		end
	end
	inkContents(".facet-appearance-inverse", c("onInverse"))
	local utilityStroke = package.metrics.strokes.utility
	if type(utilityStroke) == "number" and utilityStroke > 0 then
		rule(".facet-appearance-utility::UIStroke", {
			Color = c("hairline"),
			Transparency = extra.hairlineOpacity,
			Thickness = utilityStroke,
			ApplyStrokeMode = types.Enum.ApplyStrokeMode.Border,
		})
	end
	pad(".facet-button.facet-radial-label::UIPadding", 0, 0, 0, 0)
	rule(".facet-grabber", { BackgroundColor3 = c("contentSecondary"), BackgroundTransparency = fades.half })
	rule(".facet-menu-item", { BackgroundTransparency = 1 })
	stateFills(".facet-menu-item")
	rule(".facet-menu-destructive", { BackgroundTransparency = 1, TextColor3 = c("danger") })
	stateFills(".facet-menu-destructive")
	rule(".facet-menu-destructive >> .facet-button-caption", { TextColor3 = c("danger") })
	rule(".facet-menu-destructive >> .facet-icon", { ImageColor3 = c("danger") })
	rule(".facet-menu::UIStroke", {
		Color = c("hairline"),
		Transparency = fades.light,
		Thickness = lines.thin,
		ApplyStrokeMode = types.Enum.ApplyStrokeMode.Border,
	})
	rule(".facet-menu::UIShadow", {
		BlurRadius = px(14),
		Transparency = fades.shadow,
		Offset = types.UDim2.fromOffset(0, 3),
	})
	rule(".facet-menu-group::UICorner", { CornerRadius = px(package.metrics.radii.panel) })
	rule(
		".facet-menu-hairline",
		{ BackgroundColor3 = c("hairline"), BackgroundTransparency = extra.hairlineOpacity, BorderSizePixel = 0 }
	)
	for _, state in { "", ":Hover", ":Press" } do
		rule(".facet-menu-item.facet-selected" .. state, {
			BackgroundTransparency = 0,
			BackgroundColor3 = c("accent"),
			TextColor3 = c("onAccent"),
		})
	end
	inkContents(".facet-menu-item.facet-selected", c("onAccent"))
	rule(".facet-radial-sector", { Color3 = c("surfaceStrong") })
	rule(".facet-radial-sector.facet-radial-candidate", { Color3 = c("selection") })
	inkContents(".facet-radial-item.facet-radial-candidate", c("onSelection"))
	pad(".facet-radial-item::UIPadding", 0, 0, 0, 0)
	rule(".facet-button.facet-radial-row", { BackgroundTransparency = 0 })
	rule(".facet-page-indicator", { BackgroundTransparency = 1 })
	rule(".facet-page-indicator:Hover", { BackgroundTransparency = 1 })
	rule(".facet-page-indicator:Press", { BackgroundTransparency = 1 })
	rule(".facet-page-indicator.facet-selected", { BackgroundTransparency = 1 })
	rule(".facet-page-dot", { BackgroundColor3 = c("contentSecondary"), BackgroundTransparency = 0 })
	rule(".facet-page-indicator:Hover >> .facet-page-dot", { BackgroundColor3 = c("content") })
	rule(".facet-page-indicator.facet-selected >> .facet-page-dot", {
		BackgroundColor3 = c("accent"),
		BackgroundTransparency = 0,
	})
	rule(".facet-floating::UIStroke", { Color = c("hairline"), Transparency = fades.light, Thickness = lines.thin })
	local tailWash = washes.panel
	rule(".facet-tail", {
		BackgroundColor3 = if tailWash then tailWash.top:Lerp(tailWash.fill, 0.5) else c("surfaceStrong"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
	})
	if tailWash then
		rule(
			".facet-tail-floating.facet-tail-edge-bottom, .facet-tail-panel.facet-tail-edge-bottom",
			{ BackgroundColor3 = tailWash.top }
		)
		rule(
			".facet-tail-floating.facet-tail-edge-top, .facet-tail-panel.facet-tail-edge-top",
			{ BackgroundColor3 = tailWash.fill }
		)
	end
	local outlineInk = assert(color(types, source("hairline")))
	local outlineFill = assert(color(types, source("surfaceStrong")))
	rule(".facet-outlined::UIStroke", { Transparency = 1 })
	rule(".facet-outline", { Color3 = outlineInk:Lerp(outlineFill, 0.3), Thickness = lines.thin })
	rule(".facet-outline-tooltip", { Color3 = outlineInk:Lerp(outlineFill, 0.4) })
	rule(".facet-outline-panel", { Transparency = 1 })
	for status, role in statusRoles do
		rule(`.facet-status-surface.facet-status-{status} >> .facet-tail`, { BackgroundColor3 = c(role) })
	end
	rule(".facet-step-circle::UIStroke", { Color = c("contentSecondary"), Thickness = lines.thin })
	rule(".facet-invalid::UIStroke", { Color = c("danger"), Thickness = lines.thin })
	rule(".facet-date-time-picker", { BackgroundTransparency = 1 })
	rule(".facet-radio-mark::UIStroke", { Color = c("contentSecondary"), Thickness = lines.mark })
	rule(".facet-segmented-stroke", { BackgroundTransparency = 1 })
	rule(".facet-segmented-stroke::UIStroke", { Color = c("hairline"), Thickness = lines.thin })
	rule(".facet-segmented-utility", { BackgroundTransparency = 1 })
	rule(".facet-card-option::UIStroke", { Color = c("hairline"), Thickness = lines.thin })
	rule(".facet-color-picker", { BackgroundTransparency = 1 })
	rule(".facet-color-swatch::UIStroke", { Color = c("hairline"), Transparency = 0, Thickness = lines.thin })
	rule(".facet-color-swatch >> UICorner", { CornerRadius = px(package.metrics.radii.control) })
	pad(".facet-color-cell::UIPadding", 0, 0, 0, 0)
	for _, member in { ".facet-avatar", ".facet-button" } do
		rule(".facet-avatar-stack > " .. member .. "::UIStroke", {
			Color = c("surface"),
			Thickness = lines.heavy,
			ApplyStrokeMode = types.Enum.ApplyStrokeMode.Border,
			BorderStrokePosition = types.Enum.BorderStrokePosition.Outer,
		})
	end
	for role, ink in AVATAR_BACKGROUNDS do
		local selector = ".facet-avatar-background-" .. role
		rule(selector, { BackgroundColor3 = c(role), BackgroundTransparency = 0, TextColor3 = c(ink) })
		rule(selector .. " > .facet-text", { TextColor3 = c(ink) })
		rule(selector .. " > .facet-icon", { ImageColor3 = c(ink) })
	end
	local focus = chrome.focus
	local focusColor = if focus then focus.color else nil
	rule(".facet-focus-ring", {
		BackgroundColor3 = if type(focusColor) == "table"
			then color(types, focusColor)
			elseif type(focusColor) == "string" then c(
				string.lower(string.sub(focusColor, 2, 2)) .. string.sub(focusColor, 3)
			) or c("accent")
			else c("accent"),
	})
	rule(".facet-focus-ring::UICorner", { CornerRadius = px(package.metrics.radii.control) })
	rule(".facet-drop-line", { BackgroundColor3 = c("accent") })
	rule(".facet-drop-accepted", { Color = c("accent") })
	rule(".facet-drop-rejected", { Color = c("danger") })
	rule(".facet-avatar-ring", { Color = c("accent"), Transparency = 0 })
	rule(".facet-avatar-hover", { Color = c("accent") })
	rule(".facet-avatar-ring-gap", { Color = c("surface"), Transparency = 0 })
	rule(".facet-quiet-destructive", { TextColor3 = c("danger") })
	rule(".facet-quiet-destructive:Hover", { TextColor3 = c("danger") })
	rule(".facet-quiet-destructive:Press", { TextColor3 = c("danger") })
	rule(".facet-quiet-destructive >> .facet-button-caption", { TextColor3 = c("danger") })
	rule(".facet-quiet-destructive >> .facet-icon", { ImageColor3 = c("danger") })
	return {
		statusRoles = statusRoles,
		families = families,
		softInk = softInk,
		linkInk = linkInk,
	}
end
